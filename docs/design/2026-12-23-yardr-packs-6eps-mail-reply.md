# Design: the yard answers mail from its own address

Proposed; nothing here is built. Facts were checked on 23 December 2026. yardr is read at `8e0e40cccaaa`.

The connector hears mail and cannot answer it: the declaration has no `thread:` block, so `yardr reply` refuses a mail with "came from cloudflare-email, which yardr cannot answer in". This design has the yard answer from the address the mail came to, through Cloudflare.

## The short version

The Worker that receives the mail also sends the reply. `yardr reply` runs a command of this connector, which signs the text and posts it to the Worker. The Worker builds the mail and sends it through Cloudflare's send binding, locked to the yard's one sender address.

Two things outside this connector stand in the way:

- yardr hands a reply command the thread's root id, the text and a key. A mail reply needs the recipient, the subject, the Message-ID and the References, so yardr has to pass on the delivery being answered.
- yardr's `cloudflare` connector cannot upload a Worker with a send binding.

Writing to anyone who is not a verified destination address of the account needs the Workers Paid plan, from $5 a month.

## Picks for mckean

**1. How a reply leaves.**

- (a, recommended) The Worker sends it on a signed request from the yard. Cost: the Worker gets a public HTTPS address and a second secret, and yardr's `cloudflare` connector needs a new upload call and a call that turns the address on.
- (b) The yard calls Cloudflare's send API itself. No change to the Worker. Cost: a token with Email Sending: Edit can send any mail from any sending domain of the account to anyone, and it sits in the yardmaster's environment. The rules on sender, footer and recipient then live only in a script the agent can go around.

**2. A card before a reply to someone outside.** Mapped senders, the people the yard knows as users, never get one.

- (a, recommended) Yes, and yardr holds the reply until you approve it. Cost: one tap for each outside reply, and one more yardr bead. It stops mistakes and a misled agent that uses the normal command. It does not stop an agent that takes the reply secret and calls the Worker itself.
- (b) Yes, by the yardmaster's standing instruction only. No yardr work; nothing enforces it.
- (c) No card.

**3. The Cloudflare plan.**

- (a, recommended) Workers Paid. Without it the yard can write only to verified destination addresses, and someone you let in once is not one. It costs at least $5 a month, with 3,000 outbound mails included and $0.35 per 1,000 after that. I did not check whether the account is on it already.
- (b) Stay on Free and add each correspondent as a destination address. Each of them has to click Cloudflare's verification mail first.

**4. The reply secret.**

- (a, recommended) Its own secret. You type it on two secret cards, and once into the Cloudflare dashboard on your phone for the Worker's copy. That last step is not a card until bead 7.
- (b) Reuse the hook secret. Every step is a card, but the key that proves a mail came from the Worker would sit in the yardmaster's environment, so the agent could forge incoming mail, yours included, and reply tickets too.

**5. Mail without a DMARC pass.**

- (a, recommended) Reject it in the Worker before it reaches the yard, whether or not its From address is mapped. Cost: a sender whose domain has no DMARC pass cannot be heard or answered.
- (b) Let it reach the yard and only refuse an outside sender's reply. Cost: a forged From matching a mapped sender can be treated as that person and influence the yardmaster without a card.

## What was checked

### 1. Sending through Cloudflare

Cloudflare's pages, each with the date it was last modified.

- Email Sending works from a Worker (a `send_email` binding), a REST API or SMTP. It entered public beta on 16 April 2026, and I found no notice that it has left beta. The Free plan got sending to verified destinations on 24 November 2026. [Changelog](https://developers.cloudflare.com/email-service/platform/changelog/) (15 Oct 2026).
- Writing to any address that is not a verified destination needs Workers Paid: 3,000 mails a month are included, then $0.35 per 1,000, and the plan is at least $5 a month. Sends to verified destinations are free on both plans. [Pricing](https://developers.cloudflare.com/email-service/platform/pricing/) (24 Nov 2026), [Workers pricing](https://developers.cloudflare.com/workers/platform/pricing/) (21 Dec 2026).
- Limits: a new account starts with a daily quota that grows with its record (no number is published), 50 recipients a mail, 998 characters of subject, 25 MiB a mail. [Limits](https://developers.cloudflare.com/email-service/platform/limits/) (15 Dec 2026).
- Transactional mail only. [FAQ](https://developers.cloudflare.com/email-service/reference/faq/) (15 Oct 2026). Addresses that bounce hard or complain are suppressed. [Suppressions](https://developers.cloudflare.com/email-service/concepts/suppressions/) (25 Sep 2026).
- A Worker may set `In-Reply-To`, `References` and `Auto-Submitted`, each value up to 2,048 bytes. Cloudflare sets `Message-ID` itself. [Headers](https://developers.cloudflare.com/email-service/reference/headers/) (11 Nov 2026).
- A binding can be limited to one sender (`allowed_sender_addresses`), and deploying a Worker with it needs no email permission on the token. [Send bindings](https://developers.cloudflare.com/email-service/configuration/send-bindings/) (17 Dec 2026).
- DNS: onboarding a sending domain adds MX and SPF records on `cf-bounce.<domain>`, a DKIM record on `cf-bounce._domainkey.<domain>`, and `v=DMARC1; p=reject;` on `_dmarc.<domain>` if there is no DMARC record. [Domains](https://developers.cloudflare.com/email-service/configuration/domains/) (7 Dec 2026). A subdomain is onboarded by itself. [Subdomains](https://developers.cloudflare.com/email-service/configuration/subdomains/) (2 Dec 2026).
- A sending domain can keep a preview of each sent mail for about seven days. It is on by default for domains onboarded since 2 July 2026 and can be turned off. [Changelog](https://developers.cloudflare.com/email-service/platform/changelog/), entry of 17 July 2026.
- On receiving, Cloudflare checks SPF, DKIM and DMARC before the Worker runs and prepends `Authentication-Results: mx.cloudflare.net; ...`. Read only the first such field, from the raw message. [Email handler](https://developers.cloudflare.com/email-service/api/route-emails/email-handler/) (7 Dec 2026). Cloudflare says Email Routing honors a sender's published DMARC policy and rejects messages that fail authentication under that policy; a non-pass result is not necessarily rejected under every sender policy. [Postmaster](https://developers.cloudflare.com/email-service/reference/postmaster/) (7 Dec 2026). This connector's README, checked on 25 October, says the Worker gets no usable verdict; the page now says otherwise.
- `message.reply()` works only while the mail is being received, so it cannot answer later (same Email handler page).

### 2. The address and its DNS

Looked up with `dig @1.1.1.1` on 23 December 2026.

| Name | Records |
|---|---|
| `crew.yardr.dev` MX | `route1`, `route2`, `route3.mx.cloudflare.net` |
| `crew.yardr.dev` TXT | `v=spf1 include:_spf.mx.cloudflare.net ~all` |
| `_dmarc.crew.yardr.dev` | `v=DMARC1; p=reject;` |
| `cf-bounce.crew.yardr.dev` | the same three MX, and SPF |
| `cf-bounce._domainkey.crew.yardr.dev` | a DKIM key |
| `yardr.dev` MX | `mail.protonmail.ch`, `mailsec.protonmail.ch` |

The yard's mail arrives at `yardmaster@crew.yardr.dev`. The connector's files say `yardmaster@yardr.dev`, which is wrong: mail for `yardr.dev` goes to Proton and never reaches the Worker. `crew.yardr.dev` already has the sending records, so DNS needs nothing. I did not read the zone's routing rules or its sending status, which need the account's token.

### 3. What the API token would need

Only with pick 1b: the account permission Email Sending: Edit ([Get started](https://developers.cloudflare.com/email-service/get-started/send-emails/), 30 Nov 2026). The `cloudflare` source's `read` preset does not carry it, and the connector has no send call.

With pick 1a the `cloudflare` source's token needs nothing new. Uploading the Worker and turning on its `workers.dev` address take Workers Scripts Write, which the setup already asks for as Workers Scripts Edit. For the address, the current call is [Edit Worker](https://docs.cf-api-docs.workers.dev/api/workers/methods/edit/) (`subdomain.enabled`), linked from the [API reference](https://developers.cloudflare.com/api/workers/); the older per-script subdomain call is marked deprecated.

## The design

```text
yardr reply <seq> "text"
  -> cloudflare-email/thread reply      in the crew member's session, with its secret
  -> POST https://<worker address>/reply   signed
  -> the Worker builds the mail
  -> env.EMAIL.send() -> the sender
```

### What yardr has to pass on

`thread.reply` gets `{thread, parent, body, key}` today (`internal/hooks/reply.go`). For a mail, `thread` is the first id of the References chain (the mail's own id only when it starts the thread), `parent` is empty, and nothing else comes. The command cannot find the recipient or the subject, nor the Message-ID of a mail later in a thread.

Bead 1 adds the answered delivery's `message`, `actor` and `fields` to the input of `thread.reply` and `thread.posted`. `fields` includes `speaker`, which only yardr sets. A command that ignores unknown keys, such as `infomaniak-chat/thread`, carries on as before. An older yardr sends none of it, and this connector's command then refuses and says so.

I ruled out three ways around the change. Passing the data through `parent` means calling every mail a comment, which breaks `--where type=message`. Putting it in the thread id breaks threading. Keeping it in the Worker under the thread id lets whoever writes a `References` header choose where a reply goes.

### What the yard keeps from a mail

The Worker sends `message_id`, `from`, `to`, `subject`, `date`, `in_reply_to`, `references`, `text` and `attachments` today. `normalize` keeps `sender`, `to` and `subject` as fields. It uses `in_reply_to` and `references` to pick the thread id and keeps neither.

The Worker adds `dmarc`, `auto` (the mail's `Auto-Submitted`) and `ticket`. `normalize` sets `message` to the Message-ID and keeps these fields too, each listed in `hook.keys`:

- `from`: the address as written, where the reply goes (`sender` stays lowercased, for matching)
- `in_reply_to`, `references`
- `dmarc`, `auto`, `ticket`

Mail that arrived before the change has none of this and cannot be answered this way. The sender has to write again.

### The declaration and its command

```yaml
credential:
  env: CLOUDFLARE_EMAIL_REPLY_SECRET
base: https://yardr-email.example.workers.dev
base_template: https://{host}
check: check
calls:
  check:
    kind: read
    about: Ask the Worker whether it holds the same reply secret
    run: [cloudflare-email/thread, check]
    answer: { select: [ok] }
thread:
  reply:  [cloudflare-email/thread, reply]
  posted: [cloudflare-email/thread, posted]
  read:   [cloudflare-email/thread, read]
```

`yardr connector check` accepts this shape (tried on a scratch copy with a stand-in command). Without at least one call it refuses `credential` and `base`. `thread` needs all three commands for yardr to count the source as one it can reply in.

- `reply` refuses, with exit 3, when there is no Message-ID, when `dmarc` is not `pass`, when the mail it answers says it was sent automatically, and when the reply has files attached. The Worker also rejects mail without `dmarc: pass` before posting it to the yard, so a spoofed address cannot be mistaken for a mapped sender. Otherwise the command signs, posts and prints `{"id": ...}` with the id Cloudflare assigned.
- `posted` prints `{}`. Neither side keeps sent mail, so a retry after a lost answer can send twice.
- `read` prints `{"messages": []}`. The yard's record already holds what arrived.

The request carries `X-Email-Timestamp` and `X-Email-Signature`, the hex HMAC-SHA256 under the reply secret of a version label, the path, the timestamp and the body. It is the hook's scheme turned round. The Worker refuses a timestamp more than five minutes off. The command sends its own `User-Agent`, because `workers.dev` addresses run Cloudflare's browser check ([workers.dev](https://developers.cloudflare.com/workers/configuration/routing/workers-dev/), 6 Nov 2026). Cloudflare also advises against `workers.dev` for business-critical Workers; a custom domain can replace it later through `host=`.

### Who may be written to

The yard answers only a mail it kept, from a sender mapped to a user or let in. `yardr reply <seq>` takes the recipient from the stored delivery, so the crew member types no address. `Reply-To` is ignored. The yard never sends a first mail: the connector declares no `notify` and no way to open a thread.

The reply secret alone would let its holder post to the Worker without yardr. So the Worker also signs a reply ticket for each mail it receives: an HMAC under the hook secret of the Message-ID and the From address. A reply must carry the ticket, and the Worker recomputes it from the recipient and Message-ID it is asked to use. The Worker stores nothing, and whoever holds only the reply secret can write back to people who wrote and to nobody else. A process on the yard's machine that reads the hook secret file could forge a ticket, so this is a hurdle and not a wall.

"Let in, once" covers the mails that card delivered and nothing later. It is not a standing permission for the thread: the sender's next mail raises a new mapping card, as it does today. Each reply to those mails goes on its own card (pick 2a), so you decide how many there are.

### The card for an outside reply

With pick 2a, `yardr reply` to a delivery whose speaker is `outside` does not send. yardr writes a card to the operator showing the recipient, subject, original message and proposed reply body. The original message is context; approval sends exactly the proposed reply body. yardr's server never holds a crew member's credential, so the send has to happen in the crew member's session; bead 5 decides how the approval gets back there.

### What the mail looks like

- From `yardmaster@crew.yardr.dev` with the display name "yardmaster (AI assistant)", to the sender's From address
- Subject `Re:` and theirs, never `Re: Re:`
- `In-Reply-To` their Message-ID; `References` theirs (or their `In-Reply-To`) and then their Message-ID, cut to 2,048 bytes by keeping the first id and as many of the last as fit
- `Auto-Submitted: auto-replied`
- Plain text, up to 64 KiB, then `-- ` and `Written by an AI assistant.`
- No HTML and no attachments

The Worker writes the sender, subject prefix, headers and footer itself; the yard cannot change them. Cloudflare assigns the Message-ID. The first id in `References` stays, so the sender's answer lands in the same thread.

### What changes on receiving

- Reject a mail with more than one From header. Today the Worker takes the last one, and which one Cloudflare's checks read is not documented (yardr-packs-5n0r).
- Read the DMARC verdict from the first `Authentication-Results` field, only if it names `mx.cloudflare.net`.
- With pick 5a, reject a mail whose DMARC verdict is not `pass`, before the hook sees it. This applies to mapped and outside senders.

## Setup: cards, no terminal

This follows yardr's rule that no person of a yard needs a terminal (yardr `docs/design/2026-12-20-yardr-06wz-no-shell.md`). Today's `cloudflare-email/SETUP.md`, step by step.

| Step | Today | Instead |
|---|---|---|
| 1. Apply the connector | `yardr connector apply` in a terminal | a card: `connector apply <connector dir>`, a directory of the yard's checkout |
| 2. Hook secret and hook | `umask`, `openssl`, `chmod`, `hook add --secret-file` in a terminal | make a long random value in the phone's password manager; give it on a secret card (`--secret-hook cloudflare-email --source cloudflare-email`), then approve a card `hook add cloudflare-email --source cloudflare-email --unknown unknown`. The yard keeps the file as `<yard home>/hooks/cloudflare-email.secret` |
| 3. Who hears | `yardr subscribe yardmaster cloudflare-email --scope all --where type=message` in a terminal | a general run card carrying that command, answered on the paired phone. The typed subscription card only carries subscriptions to yardr's own events |
| 4. Cloudflare token | connector setup and token secret card, the latter answered "at a terminal" | a `connector setup cloudflare --crew yardmaster --preset read --account new` card, then its token secret card answered on the paired phone. Calls from away from the yard's machine have to be sealed (yardr `docs/users.md`) |
| 5. Upload the Worker | card, "never through a device" | the same upload card. A paired phone can approve a strong card (yardr `docs/users.md`, "Strong cards") |
| 6. The Worker's secrets | a `printf` into a file for the hook address, then two cards | the upload sets the address as a plain variable (bead 2); `EMAIL_HOOK_SECRET` stays a card that reads step 2's file |
| 7. Routing rule | a card already | the same, for `yardmaster@crew.yardr.dev` |
| 8. Terminal path | all of it | dropped |
| 9. First mail | the mapping card, or `yardr user identity` | the mapping card |
| 10. Ending | dashboard, and `yardr hook rm` in a terminal | dashboard, and the existing `hook rm cloudflare-email` card, approved on the paired phone |

A Worker that is set up already keeps its two secrets. The plain variable is for a new one.

Sending adds these steps:

1. Move the account to Workers Paid (pick 3): Cloudflare dashboard.
2. Turn off email preview for `crew.yardr.dev` if you do not want Cloudflare keeping sent text: dashboard.
3. Upload the Worker with its send binding and make sure its `workers.dev` address is on: cards (bead 2).
4. Give the yard the Worker's address, before any secret, because yardr holds back a credential given for another host: card `source set cloudflare-email host=yardr-email.<account subdomain>.workers.dev`. The dashboard shows the account subdomain under Workers & Pages.
5. The reply secret (pick 4a): secret cards `--secret cloudflare-email` and `--secret cloudflare-email --for-crew yardmaster`; the same value as `REPLY_SECRET` in the dashboard (Workers & Pages, `yardr-email`, Settings, Variables and Secrets). Then a card `source check cloudflare-email` shows that the yard's copy and the Worker's agree; the yardmaster's is first tried by its first reply. The yardmaster picks the secret up at its next start.

## Not verified

Nothing was deployed or sent. I did not check:

- whether the account is on Workers Paid
- the zone's routing rules, or whether sending is switched on for `crew.yardr.dev`
- how Cloudflare's checks treat two From headers
- whether a re-upload through today's `worker_upload` drops the Worker's secrets; Cloudflare's docs say it would (yardr-zzd7)

## Beads

Beads with the same order number do not wait for each other. The last column is difficulty and size.

| # | Order | Depot | Title | d/size |
|---|---|---|---|---|
| 1 | 1 | yardr | Hand `thread.reply` and `thread.posted` the delivery being answered | d2 small |
| 2 | 1 | yardr | `cloudflare` connector: upload a Worker with its bindings, a plain variable, a compatibility date and its secrets kept (takes in yardr-zzd7), and turn on its `workers.dev` address | d2 small |
| 3 | 2 | yardr-packs | `cloudflare-email` Worker: send a signed reply; on receive, reject two From headers (yardr-packs-5n0r) and pass on the DMARC verdict, `Auto-Submitted` and a reply ticket | d3 medium |
| 4 | 2 | yardr-packs | `cloudflare-email` declaration, `thread` command and `normalize` fields, with tests | d2 medium |
| 5 | 2 | yardr | Ask the operator before `yardr reply` answers someone outside (pick 2a) | d3 medium |
| 6 | 3 | yardr-packs | `cloudflare-email` `SETUP.md` and README: cards only, `crew.yardr.dev`, replies | d2 small |
| 7 | any | yardr | Put a source's stored secret into a Worker secret by card (pick 4a) | d2 small |

Bead 3 can be written beside 1 and 2 but needs 2 to be deployed. Bead 4 needs the input of bead 1. With pick 2a, bead 5 lands before the yardmaster is given the reply secret.

## Left out

Notify (mail the yard starts), a second address, other crew members' addresses, attachments out, fetching attachments in.
