# Cloudflare Email

Mail to one address through Cloudflare Email Routing and a Worker,
inbound only: mail sent to yardmaster@yardr.dev reaches the yard as a
hook event and the yardmaster's inbox, as the declared source
`cloudflare-email`. The yard never answers from the address. Nothing
here is compiled into yardr; apply it with:

Commands below call the connector's directory (the
`cloudflare-email` directory of the yardr-packs checkout) `<connector dir>`.

```sh
yardr connector apply <connector dir>
```

from main of this repository. SETUP.md is the operator's steps.

## How it hangs together

A message to the address is routed to the Worker (`worker/`), which
parses the MIME with postal-mime and POSTs one JSON object per message
to the yard's hook:

```json
{"message_id": "<…>", "from": {"address": "ada@example.com", "name": "Ada"}, "to": ["yardmaster@yardr.dev"], "subject": "…", "date": "…", "in_reply_to": "", "references": [], "text": "…", "attachments": [{"name": "shed.txt", "size": 5, "type": "text/plain"}]}
```

`text` is the text/plain part, else the html part stripped to text, cut
at 64 KB; attachments are listed, never carried. The Worker signs the
exact bytes it sends with HMAC-SHA256 under the hook's secret, hex with
no prefix in `X-Email-Signature`, and puts the mail's Message-ID in
`X-Email-Delivery`, by which a retry is told. A non-2xx answer throws,
so the sending MTA retries later.

The Worker rejects two kinds of message (`message.setReject`) and never
posts them: one over 1 MiB raw, and one whose From is not plainly one
address. That takes one From header which is, as written, one address
alone or a name and one address in angle brackets, comments aside, and
in which postal-mime reads that same address. So two From headers, two
addresses, a group, no From or a bare name are refused. So is some mail
a person might send: a name with an unquoted `@` or colon
(`Sales: EU <s@example.com>`), an address with a quoted local part
(`"a b"@example.com`) and a comment inside a comment. A reject is for
good: the sending MTA does not retry. The yard hears a mapped sender's
mail as that person's word, so the Worker does not pick one of several
senders, guess at what is meant, or fill in a missing one from the
envelope.

The hook (`cloudflare-email.yaml`) verifies that signature, dedupes
bodies (`bodies: unique`), and `cloudflare-email/normalize` turns each
verified body into
the envelope: `type: message`, `action: received`, the sender's
lowercased address as actor id and `fields.sender`, the References root
(else In-Reply-To, else the Message-ID) as the thread, the subject as
its title, the first 500 characters as the text. Who may be heard is
decided by identity (`hear: {field: sender, by: identity}`), as Slack's
is: an unmapped sender gets the operator a mapping card under the
hook's `--unknown` word.

## Authentication results: what was found

The Worker does not reject on SPF/DKIM/DMARC results, and the bead says
not to where none is reliable. What Cloudflare's docs say (checked
25 Oct 2026):

- The `email()` runtime API's message object carries `from`, `to`,
  `headers`, `raw`, `rawSize` and `canBeForwarded`, and no
  SPF/DKIM/DMARC verdict property
  ([Workers API](https://developers.cloudflare.com/email-service/api/route-emails/email-handler/),
  last updated 15 Oct 2026). The only DMARC verdict in that page is one
  Cloudflare keeps to itself: `message.reply()` throws unless the
  incoming mail has a valid DMARC result.
- Email Routing does validate SPF, DKIM and DMARC at receipt, and when
  it forwards a message it seals the verdict in an
  `ARC-Authentication-Results` header from `mx.cloudflare.net`
  ([Email Routing subdomain support](https://blog.cloudflare.com/email-routing-subdomains/)).
  But that header is documented on the forwarding path, not on the
  Worker path, and trusting one found there would want an ARC chain
  check the Worker does not do. A plain `Authentication-Results` header
  any sender can forge is no signal at all.

So a forged sender is heard as what identity says of the address: map
only addresses whose owners you know, as the mapping card asks.

## Files

- `connector.yaml`, `cloudflare-email.yaml`: the connector and its hook-only declaration.
- `cloudflare-email/normalize`: POSIX sh + jq, the verified body to the envelope.
- `worker/`: the Cloudflare Worker (`worker.js`, `wrangler.toml`,
  `package.json` with postal-mime as the one dependency), its tests
  (`worker.test.js`, `node --test`) and their fixtures
  (`testdata/*.eml`); and the bundle the yard uploads,
  `dist/worker.js`, built from `worker.js` and postal-mime by
  `build.mjs` (`npm run build`) and committed with the connector.
- `testdata/`: three Worker bodies and their envelopes, goldens beside
  them. `test` feeds each body to normalize and compares byte for byte,
  then runs the Worker's tests where node and postal-mime are present.

## Runtimes

- normalize wants POSIX sh and jq, as `packs/webhook`'s does. The gate
  knows no language; this is the connector's word for what its program needs.
- The Worker runs on Cloudflare: the yard uploads `dist/worker.js`
  on a card, or the operator deploys `worker.js` with wrangler
  (SETUP.md). Its tests and its build want node 18 or later
  (Response, fetch and WebCrypto globals) and postal-mime installed
  (`npm install` in `worker/`); the build wants nothing else.

## Testing

```sh
./test
```

in this directory: the normalize goldens, then `node --test` in
`worker/` and a rebuild of `dist/worker.js` compared against the
committed copy (a stale dist fails), where node and postal-mime are
present, else a line saying which is missing, and a pass. The depot's
gate runs `yardr connector check` on this directory first.

## Left out

Replies from the address (a Worker sends only to the zone's verified
addresses; sending wants a sender such as Resend); `notify` by email;
attachments fetched into the blob store (telegram's `thread.file` is
the pattern); a DKIM check in the Worker beyond what Cloudflare
reports. Each is a later bead, on mckean's word.
