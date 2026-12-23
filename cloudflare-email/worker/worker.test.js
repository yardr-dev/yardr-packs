// The Worker's tests: node --test, no network. fetch is a stand-in that
// captures the request and answers 200; the signature is checked with
// node:crypto, not with the Worker's own crypto.subtle.
import { describe, it, beforeEach, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import { createHmac, webcrypto } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import handler from './worker.js';

// Node 18 exposes WebCrypto behind a flag; Cloudflare Workers expose it globally.
globalThis.crypto ??= webcrypto;

const dir = join(dirname(fileURLToPath(import.meta.url)), 'testdata');
const eml = (name) => readFileSync(join(dir, name));

const env = {
  EMAIL_HOOK_SECRET: 'test-secret',
  YARD_HOOK_URL: 'https://hooks.example.test/cloudflare-email',
};

// A ForwardableEmailMessage stand-in: the fields the Worker reads.
function message(raw, { from = 'sender@example.com', to = 'yardmaster@example.com' } = {}) {
  const bytes = typeof raw === 'string' ? new TextEncoder().encode(raw) : raw;
  return {
    from,
    to,
    headers: new Headers(),
    raw: new ReadableStream({
      start(c) {
        c.enqueue(bytes);
        c.close();
      },
    }),
    rawSize: bytes.byteLength,
    rejected: null,
    setReject(reason) {
      this.rejected = reason;
    },
  };
}

let posted;
let status;

beforeEach(() => {
  posted = null;
  status = 200;
  globalThis.fetch = async (url, opts) => {
    posted = { url, headers: opts.headers, body: Buffer.from(opts.body) };
    return { ok: status >= 200 && status < 300, status };
  };
});

afterEach(() => {
  delete globalThis.fetch;
});

function signatureOf(secret, bytes) {
  return createHmac('sha256', secret).update(bytes).digest('hex');
}

describe('email', () => {
  it('posts the plain message, signed with the exact bytes sent', async () => {
    await assert.rejects(
      handler.email(message(eml('plain.eml')), {
        ...env,
        YARD_HOOK_URL: 'http://hooks.example.test/cloudflare-email',
      }, {}),
      /YARD_HOOK_URL must use HTTPS/,
    );
    assert.equal(posted, null);

    const msg = message(eml('plain.eml'));
    await handler.email(msg, env, {});

    assert.equal(msg.rejected, null);
    assert.equal(posted.url, env.YARD_HOOK_URL);
    assert.equal(posted.headers['Content-Type'], 'application/json');
    assert.equal(posted.headers['X-Email-Delivery'], '<plain-1@example.com>');
    assert.equal(posted.headers['X-Email-Signature'], signatureOf(env.EMAIL_HOOK_SECRET, posted.body));
    assert.deepEqual(JSON.parse(posted.body.toString()), {
      message_id: '<plain-1@example.com>',
      from: { address: 'ada@example.com', name: 'Ada' },
      to: ['yardmaster@example.com'],
      subject: 'Can the shed land on Monday?',
      date: '2026-10-25T09:15:00.000Z',
      in_reply_to: '',
      references: [],
      text: 'Hi,\n\nCan the shed land on Monday?\n\n',
      attachments: [{ name: 'shed.txt', size: 5, type: 'text/plain' }],
    });
  });

  it('strips an html-only message to text', async () => {
    const msg = message(eml('html.eml'));
    await handler.email(msg, env, {});

    const body = JSON.parse(posted.body.toString());
    assert.equal(body.from.address, 'reports@example.com');
    assert.equal(body.from.name, '');
    assert.equal(body.text, 'Shed The roof holds & the door swings free.');
    assert.deepEqual(body.attachments, []);
  });

  it('keeps the reply chain', async () => {
    const msg = message(eml('reply.eml'));
    await handler.email(msg, env, {});

    const body = JSON.parse(posted.body.toString());
    assert.equal(body.message_id, '<reply-3@example.com>');
    assert.equal(body.in_reply_to, '<mid-7@example.com>');
    assert.deepEqual(body.references, ['<root-9@example.com>', '<mid-7@example.com>']);
  });

  it('rejects a message over 1 MiB raw, or without exactly one From address, and posts nothing', async () => {
    const big = message(eml('plain.eml'));
    big.rawSize = 1024 * 1024 + 1;
    await handler.email(big, env, {});

    assert.equal(big.rejected, 'Message over 1 MiB');
    assert.equal(posted, null);

    const doubtful = {
      'two From headers': 'From: ada@example.com\nFrom: eve@example.net\n',
      'two From headers, the other way round': 'From: eve@example.net\nFrom: ada@example.com\n',
      'a second spelt "From :"': 'From: ada@example.com\nFrom : eve@example.net\n',
      'a second spelt FROM:': 'From: ada@example.com\nFROM: eve@example.net\n',
      'two addresses in one header': 'From: ada@example.com, eve@example.net\n',
      'two addresses, no comma': 'From: ada@example.com eve@example.net\n',
      'two addresses in angle brackets, no comma': 'From: <ada@example.com> <eve@example.net>\n',
      'a second address between quotes in comments': 'From: <ada@example.com> (") <eve@example.net> (")\n',
      'a second address behind a comment in a comment': 'From: (a(b)") <eve@example.net> ("c) <ada@example.com>\n',
      'a quoted address before a bare one': 'From: "eve@example.net" ada@example.com\n',
      'an unquoted address as the name': 'From: ada@example.com <eve@example.net>\n',
      'a group of one': 'From: one: ada@example.com;\n',
      'a group of two': 'From: both: ada@example.com, eve@example.net;\n',
      "an address as a group's name": 'From: ada@example.com: eve@example.net;\n',
      'no From': '',
      'an empty From': 'From:\n',
      'a name and no address': 'From: Ada\n',
      'a comment and no address': 'From: (ada@example.com)\n',
      'a quoted name with an @ and no address': 'From: "ada@example.com"\n',
      'a quoted name and comment with @ but no address': 'From: "ada@example.com" (note@elsewhere)\n',
      'an encoded name and no address': 'From: =?utf-8?B?SsO8cmdlbg==?=\n',
      'an encoded name that holds an address': 'From: =?utf-8?B?PGFkYUBleGFtcGxlLmNvbT4uLg?=\n',
    };
    for (const [what, headers] of Object.entries(doubtful)) {
      const msg = message(`${headers}To: yardmaster@example.com\n\nbare\n`);
      await handler.email(msg, env, {});

      assert.equal(msg.rejected, 'Not exactly one From address', what);
      assert.equal(posted, null, what);
    }
  });

  it('posts the one address From names', async () => {
    // Each row: the mail, the name posted, and the address where it is not Ada's.
    const mails = {
      'a plain address': ['From: ada@example.com\n\nbare\n', ''],
      'an address in angle brackets': ['From: <ada@example.com>\n\nbare\n', ''],
      'a name and an address': ['From: Ada <ada@example.com>\n\nbare\n', 'Ada'],
      'a quoted name': ['From: "Ada @ Home, Inc: x" <ada@example.com>\n\nbare\n', 'Ada @ Home, Inc: x'],
      'a quoted name that holds an @': ['From: "eve@example.net" <ada@example.com>\n\nbare\n', 'eve@example.net'],
      'the address as its own name': ['From: "ada@example.com" <ada@example.com>\n\nbare\n', ''],
      'an encoded name': ['From: =?utf-8?B?SsO8cmdlbg==?= <j@example.com>\n\nbare\n', 'Jürgen', 'j@example.com'],
      'a comment after the address': ['From: ada@example.com (Ada Example)\n\nbare\n', 'Ada Example'],
      'a comment in the name': ['From: Ada (home) <ada@example.com>\n\nbare\n', 'Ada'],
      'a parenthesis in a name, a quote in a comment': ['From: "Ada :(" <ada@example.com> (5\'9")\n\nbare\n', 'Ada :('],
      'a folded name': ['From: Ada Example\n <ada@example.com>\n\nbare\n', 'Ada Example'],
      'a body line that starts From:': ['From: ada@example.com\n\nFrom: eve@example.net\n', ''],
    };
    for (const [what, [raw, name, address = 'ada@example.com']] of Object.entries(mails)) {
      posted = null;
      const msg = message(raw);
      await handler.email(msg, env, {});

      assert.equal(msg.rejected, null, what);
      assert.deepEqual(JSON.parse(posted.body.toString()).from, { address, name }, what);
    }
  });

  it('throws on a non-2xx answer, so the MTA retries', async () => {
    status = 503;
    const msg = message(eml('plain.eml'));
    await assert.rejects(handler.email(msg, env, {}), /yard hook answered 503/);
    assert.notEqual(posted, null);
  });

  it('cuts the text at 64 KB', async () => {
    const long = 'x'.repeat(70 * 1024);
    const msg = message(
      'From: a@example.com\nTo: yardmaster@example.com\nSubject: long\nMessage-ID: <long@example.com>\nContent-Type: text/plain\n\n' + long + '\n',
    );
    await handler.email(msg, env, {});

    const body = JSON.parse(posted.body.toString());
    assert.equal(body.text.length, 64 * 1024);
  });

  it('falls back to the envelope where To is missing', async () => {
    const msg = message('From: ada@example.com\nSubject: no recipient\n\nbare\n', {
      to: 'envelope-to@example.com',
    });
    await handler.email(msg, env, {});

    const body = JSON.parse(posted.body.toString());
    assert.deepEqual(body.to, ['envelope-to@example.com']);
  });
});
