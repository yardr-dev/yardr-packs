# Cloudflare Email

Mail to one address through Cloudflare Email Routing and a Worker: what
is sent there reaches the yard as a hook event and the yardmaster's
inbox, as the declared source `cloudflare-email`, and `yardr reply`
answers it from the yard's own address. Only the Email Routing rule says
which address is heard (SETUP.md, step 7), and the operator writes down
the one replies go from (step 10). The yard sends no first mail. Nothing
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
{"message_id": "<…>", "from": {"address": "ada@example.com", "name": "Ada"}, "to": ["yardmaster@example.com"], "subject": "…", "date": "…", "in_reply_to": "", "references": [], "text": "…", "attachments": [{"name": "shed.txt", "size": 5, "type": "text/plain"}]}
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
its title, the first 500 characters as the text, and the Message-ID and
the References as `message` and `fields.references`, which a reply
reads. Who may be heard is decided by identity (`hear: {field: sender,
by: identity}`), as Slack's is: an unmapped sender gets the operator a
mapping card under the hook's `--unknown` word.

## Replies

Replies are optional (SETUP.md, step 10). `yardr reply <seq> <text>` runs
`cloudflare-email/thread reply` in the answering crew member's session,
with their token, and it sends one plain mail by Cloudflare's [Email
Sending
API](https://developers.cloudflare.com/email-service/api/send-emails/rest-api/)
(`POST /accounts/{account_id}/email/sending/send`, the account being the
source's `site`):

- to the sender of the answered mail, from the yard's own address, which
  the operator writes to `~/.yardr/cloudflare-email.address` (SETUP.md,
  step 10), whatever the mail's headers name; without one plain address
  there, nothing is sent;
- `Re:` and their subject, never `Re: Re:`;
- `In-Reply-To` their Message-ID, and `References` theirs (where they
  sent none, their `In-Reply-To`) and then that Message-ID, cut to the
  2,048 bytes a [header
  value](https://developers.cloudflare.com/email-service/reference/headers/)
  takes by keeping the first id and as many of the last as fit;
- `Auto-Submitted: auto-replied`.

The token has the one permission Email Sending: Edit, and it can send as
any address of the account's sending domains: what a reply may say and
to whom is the command's rule, not the token's. A reply answers only a
mail the yard kept, from a sender mapped to a user or let in. Cloudflare
takes no idempotency key, so a retry after a lost answer may send the
same mail twice.

## Authentication results: what was found

What Cloudflare's docs say (checked 23 Dec 2026):

- Where Cloudflare is the receiving MX, it checks SPF, DKIM and DMARC
  before the Worker runs, and prepends an `Authentication-Results`
  header with its results
  ([Workers API](https://developers.cloudflare.com/email-service/api/route-emails/email-handler/#authentication-results)).
  Only the first such field counts, read from `message.raw`, and only
  if it names `mx.cloudflare.net`. `message.headers.get()` joins the
  fields and must not be used for this. No ARC check is needed.
- Mail that fails its sender's own DMARC policy is rejected before it
  reaches the Worker
  ([Postmaster](https://developers.cloudflare.com/email-service/reference/postmaster/)).

This Worker does not read the header, and the yard cannot tell a mail that
passed from one whose domain has no policy that would reject it.
So a forged sender is heard as what identity says of the address: map
only addresses whose owners you know, as the mapping card asks.

## Files

- `connector.yaml`, `cloudflare-email.yaml`: the connector and its declaration.
- `cloudflare-email/normalize`: POSIX sh + jq, the verified body to the envelope.
- `cloudflare-email/thread`: bash + jq + curl, what `yardr reply` sends.
- `worker/`: the Cloudflare Worker (`worker.js`, `wrangler.toml`,
  `package.json` with postal-mime as the one dependency), its tests
  (`worker.test.js`, `node --test`) and their fixtures
  (`testdata/*.eml`); and the bundle the yard uploads,
  `dist/worker.js`, built from `worker.js` and postal-mime by
  `build.mjs` (`npm run build`) and committed with the connector.
- `testdata/`: three Worker bodies and their envelopes, goldens beside
  them, and in `bin/` a stand-in curl that makes no request and a jq that
  keeps its arguments. `test` feeds each body to normalize and compares
  byte for byte, runs thread on those envelopes against the stand-in,
  then runs the Worker's tests where node and postal-mime are present.

## Runtimes

- normalize wants POSIX sh and jq, as `packs/webhook`'s does, and thread
  wants bash, jq and curl (7.76 or later, for `--fail-with-body`). The
  gate knows no language; this is the connector's word for what its
  programs need.
- The Worker runs on Cloudflare: the yard uploads `dist/worker.js`
  on a card, or the operator deploys `worker.js` with wrangler
  (SETUP.md). Its tests and its build want node 18 or later
  (Response, fetch and WebCrypto globals) and postal-mime installed
  (`npm install` in `worker/`); the build wants nothing else.

## Testing

```sh
./test
```

in this directory: the normalize goldens and the replies against the
stand-in, with no request made, then `node --test` in
`worker/` and a rebuild of `dist/worker.js` compared against the
committed copy (a stale dist fails), where node and postal-mime are
present, else a line saying which is missing, and a pass. The depot's
gate runs `yardr connector check` on this directory first.

## Left out

A first mail and `notify` by email; a card before a reply; HTML and
attachments in a reply; attachments fetched into the blob store
(telegram's `thread.file` is the pattern); a DKIM or DMARC check in the
Worker beyond what Cloudflare does itself; and a reply to anyone who is
not a verified destination address of the account, which needs
Cloudflare's Workers Paid plan
([pricing](https://developers.cloudflare.com/email-service/platform/pricing/)).
Each is a later bead, on mckean's word.
