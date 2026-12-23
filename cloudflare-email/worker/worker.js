// Mail to the yard's hook: each message sent to yardmaster@yardr.dev is
// parsed with postal-mime and posted to the hook as one JSON object,
// signed with the hook's secret. The Worker reads nothing of the yard:
// it knows only the hook's address and secret, as env YARD_HOOK_URL and
// EMAIL_HOOK_SECRET. The yard cannot reach Cloudflare; this Worker is
// the operator's to deploy (SETUP.md).
//
// A message over 1 MiB raw is rejected, never posted: the yard refuses
// bodies over its own bound, and postage is wasted on one. So is a
// message without exactly one From header, or with one that is not, as
// written, one address alone or a name and one address in angle
// brackets: the yard hears a mapped sender's mail as that person's word,
// so the Worker neither picks one of several, nor guesses at what is
// meant, nor takes the envelope's sender for a missing one.
// Anything else is posted, whatever its authentication results say: the
// email() runtime API (Cloudflare's docs, 15 Oct 2026) exposes no
// SPF/DKIM/DMARC verdict property, and the only documented carrier, the
// ARC-Authentication-Results header Cloudflare adds when it forwards,
// is undocumented on the Worker path and unverifiable without an ARC
// chain check, so the Worker does not reject on it (README.md).
//
// A non-2xx answer throws, so the sending MTA retries later; a reject
// (setReject) answers 5xx, and the message is refused for good.
import PostalMime from 'postal-mime';
import { addressParser } from 'postal-mime';

// Above this many raw bytes the message is rejected, never posted.
const MAX_RAW_BYTES = 1024 * 1024;
// Above this many characters the text is cut.
const MAX_TEXT_CHARS = 64 * 1024;

export default {
  async email(message, env, ctx) {
    if (message.rawSize > MAX_RAW_BYTES) {
      message.setReject('Message over 1 MiB');
      return;
    }
    const raw = new Uint8Array(await new Response(message.raw).arrayBuffer());
    const mail = await PostalMime.parse(raw);
    const sender = soleSender(mail);
    if (!sender) {
      message.setReject('Not exactly one From address');
      return;
    }
    const body = toHookBody(mail, sender, message);
    // The signature covers the exact bytes sent, hex with no prefix.
    const bytes = new TextEncoder().encode(JSON.stringify(body));
    const hookURL = new URL(env.YARD_HOOK_URL);
    if (hookURL.protocol !== 'https:') {
      throw new Error('YARD_HOOK_URL must use HTTPS');
    }
    const res = await fetch(env.YARD_HOOK_URL, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'X-Email-Signature': await hmacHex(env.EMAIL_HOOK_SECRET, bytes),
        'X-Email-Delivery': body.message_id,
      },
      body: bytes,
    });
    if (!res.ok) {
      throw new Error(`yard hook answered ${res.status}`);
    }
  },
};

// A quoted string or a comment, whichever starts first: a quote inside a
// comment opens no string, nor a parenthesis inside a string a comment.
const QUOTED_OR_COMMENT = /"(?:\\.|[^"\\])*"|\((?:\\.|[^()\\])*\)/g;
// A From value with each quoted string emptied to "" and each comment
// blanked: an address alone, or a name and then an address in angle
// brackets. Only the name may hold a "". A lone quote, a parenthesis or a
// backslash still there is one the replacing did not follow, as with a
// comment inside a comment, so neither shape holds one.
const WRITTEN_SENDER =
  /^\s*([^\s<>()@:;,"\\]+@[^\s<>()@:;,"\\]+)\s*$|^(?:""|[^<>()@:;,"\\])*<\s*([^\s<>()@:;,"\\]+@[^\s<>()@:;,"\\]+)\s*>\s*$/;

// The one mailbox the mail names as its sender, or null where it leaves
// any doubt: not exactly one From header, or one that is not, as written,
// plainly the one address postal-mime reads in it. postal-mime alone will
// not do: it picks an address where there are several, and takes one from
// a quoted or encoded name, or a comment.
function soleSender(mail) {
  const headers = mail.headers.filter((h) => h.key === 'from');
  if (headers.length !== 1) {
    return null;
  }
  const { value } = headers[0];
  const written = value
    .replace(QUOTED_OR_COMMENT, (span) => (span.startsWith('"') ? '""' : ' '))
    .match(WRITTEN_SENDER);
  const mailboxes = addressParser(value, { flatten: true });
  if (!written || mailboxes.length !== 1 || mailboxes[0].address !== (written[1] ?? written[2])) {
    return null;
  }
  return mailboxes[0];
}

// The hook's body: what cloudflare-email.yaml's normalize reads. Attachments are
// listed, never carried: names, sizes and types cross; the bytes stay
// in the mail.
function toHookBody(mail, sender, message) {
  const to = addresses(mail.to);
  return {
    message_id: mail.messageId ?? '',
    from: {
      address: sender.address,
      name: sender.name,
    },
    to: to.length > 0 ? to : message.to ? [message.to] : [],
    subject: mail.subject ?? '',
    date: mail.date ?? '',
    in_reply_to: mail.inReplyTo ?? '',
    references: (mail.references ?? '').split(/\s+/).filter((id) => id !== ''),
    text: (mail.text || stripHtml(mail.html || '')).slice(0, MAX_TEXT_CHARS),
    attachments: mail.attachments.map((a) => ({
      name: a.filename ?? '',
      size: contentBytes(a.content),
      type: a.mimeType ?? '',
    })),
  };
}

// An address list, flattened: groups contribute their members.
function addresses(list) {
  const out = [];
  for (const addr of list ?? []) {
    if (addr.group) {
      for (const member of addr.group) {
        if (member.address) {
          out.push(member.address);
        }
      }
    } else if (addr.address) {
      out.push(addr.address);
    }
  }
  return out;
}

function contentBytes(content) {
  if (typeof content === 'string') {
    return new TextEncoder().encode(content).byteLength;
  }
  return content?.byteLength ?? 0;
}

// HTML stripped to text: scripts and styles dropped whole, tags cut to
// spaces, entities decoded where they are the common ones, whitespace
// collapsed. The yard collapses again; this is only so the text reads.
function stripHtml(html) {
  return html
    .replace(/<script[\s\S]*?<\/script\s*>/gi, ' ')
    .replace(/<style[\s\S]*?<\/style\s*>/gi, ' ')
    .replace(/<[^>]*>/g, ' ')
    .replace(/&(#\d+|#[xX][0-9a-fA-F]+|[a-zA-Z][a-zA-Z0-9]+);/g, decodeEntity)
    .replace(/\s+/g, ' ')
    .trim();
}

const ENTITIES = {
  amp: '&',
  lt: '<',
  gt: '>',
  quot: '"',
  apos: "'",
  nbsp: '\u00a0',
};

function decodeEntity(match, ref) {
  if (ref[0] === '#') {
    const code =
      ref[1] === 'x' || ref[1] === 'X'
        ? parseInt(ref.slice(2), 16)
        : parseInt(ref.slice(1), 10);
    if (Number.isSafeInteger(code) && code > 0 && code <= 0x10ffff) {
      return String.fromCodePoint(code);
    }
    return match;
  }
  return ENTITIES[ref] ?? match;
}

async function hmacHex(secret, bytes) {
  const key = await crypto.subtle.importKey(
    'raw',
    new TextEncoder().encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const sig = new Uint8Array(await crypto.subtle.sign('HMAC', key, bytes));
  return [...sig].map((b) => b.toString(16).padStart(2, '0')).join('');
}
