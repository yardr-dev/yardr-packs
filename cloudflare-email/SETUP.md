# Setting up Cloudflare Email

The connector wires mail into the yard as the declared source
`cloudflare-email`: mail
sent to one address of yours, `<address>` below, reaches the yard as a
hook event and the yardmaster's inbox, through Cloudflare Email Routing
and a Worker. What the operator writes to the address reaches the
yardmaster's inbox, after the mapping card below says who wrote it.

The yard can also answer such a mail, with a plain mail from its own
address (`yardr reply`). Replies are optional: step 10 sets them up,
and without it the yard only hears. It sends no first mail, and no
notify or attachment fetch is set up here.

The Worker ships ready: `worker/dist/worker.js`, built from
`worker.js` and postal-mime and committed with the connector. The Cloudflare
steps go on cards: a crew member proposes each write and the operator
approves it — no npm, no wrangler, no dashboard. The operator who would
rather type those steps finds that path at step 8, the terminal
alternative.

1. **Apply the connector.** From main of the yardr-packs repository, as an
   operator. The source is named `cloudflare-email`: a connector is named
   after the service it talks to.
   Commands below call the connector's directory (the
   `cloudflare-email` directory of the yardr-packs checkout) `<connector dir>`.
   ```sh
   yardr connector apply <connector dir>
   ```
   The connector is written for pack API 22: an older yardr refuses it
   until it is upgraded (`yardr upgrade`).
2. **The secret and the hook.** The Worker signs each message with this
   secret, and the hook verifies it. The secret lives in a file, mode
   0600, which the hook names. A new file takes its mode from the
   shell's umask, so narrow it first: with the usual 022 the secret is
   readable by others until the chmod. Each command below is one thing
   to type, in a block of its own.
   ```sh
   umask 077
   ```
   ```sh
   openssl rand -hex 32 | tr -d '\n' > ~/.yardr/cloudflare-email.secret
   ```
   ```sh
   chmod 600 ~/.yardr/cloudflare-email.secret
   ```
   ```sh
   yardr hook add cloudflare-email --source cloudflare-email --secret-file ~/.yardr/cloudflare-email.secret --unknown unknown
   ```
   The file holds 64 hex characters, no trailing newline; the same
   value goes to the Worker in step 6, byte for byte — or step 8 on
   the terminal path. `--unknown
   unknown` is the decided word: a sender no user maps is dropped and
   offers the operator a mapping card, until they are mapped or
   ignored. `yardr hook list` shows the hook with STATE `ok`.
3. **Who hears.** The yardmaster hears every mail to the address:
   ```sh
   yardr subscribe yardmaster cloudflare-email --scope all --where type=message
   ```
   `all` is needed, not `mentions`: every mail to the address is
   addressed to the yard, and mail mentions nobody, so `mentions`
   would hear nothing. A subscription may narrow further with `--where
   sender=<address>` or `--where speaker=<user>`; `speaker` is the
   yard user the sender is mapped to.
4. **Set up the cloudflare source.** The yard's Cloudflare steps run
   as calls of the declared source `cloudflare`. Its connector's setup
   notes (`yardr connector show cloudflare`) are the full telling; the
   short of it: make the API token there, then have a crew member ask
   for the setup card and approve it with `yardr bead answer <bead>
   <ask> --approve`. The preset is in the command, `read`: the writes
   below go on their own cards, proposed by a crew member who may not
   make them:
   ```sh
   yardr bead ask <bead> - <<'ASK'
   Q: Set up Cloudflare for the yardmaster?
   C: The yardmaster reads the account; this connector's Worker upload, secrets and Email Routing rule are each proposed and approved on their own cards.
   R: connector setup cloudflare --crew yardmaster --preset read --account new
   ASK
   ```
   The card shows the declaration whole and what the preset grants, and
   says that no account is set. Approving it applies the connector and
   grants the preset; the token is the second card, a secret card. The
   operator answers it in footplate on a paired device, or at a terminal
   with `yardr bead answer <bead> <ask> --secret`, which reads the token
   as it is typed, unseen. Where the device reaches a yard you run
   yourself through the edge, its call must be sealed
   (`yardr docs edge`). The card is asked like this:
   ```sh
   yardr bead ask <bead> "The Cloudflare API token" --secret cloudflare --context "The token made in Cloudflare, as the setup notes of the cloudflare connector say (yardr connector show cloudflare)."
   ```
   Then check the source, and pick the account and the zone from the
   reads:
   ```sh
   yardr source check cloudflare
   ```
   ```sh
   yardr call cloudflare accounts
   ```
   ```sh
   yardr call cloudflare zones
   ```
   The account and the zone are the 32 hex characters the lists show;
   the steps below name them `<account id>` and `<zone id>`.
5. **Upload the Worker, on a card.** Have a crew member propose the
   upload from the connector's dist file, in the checkout the connector was
   applied from:
   ```sh
   yardr bead ask <bead> "Upload the yardr-email Worker?" --run "call cloudflare worker_upload account=<account id> name=yardr-email script=<connector dir>/worker/dist/worker.js" --context "The Worker that hears mail to <address> and posts it, signed, to the yard's hook. The file is this connector's own dist/worker.js."
   ```
   The card shows the request it makes and, for the file, its path,
   SHA-256 digest and size: those bytes are what is sent, and a
   changed file is a new card. It is a strong card — the file is a
   program Cloudflare will run — so approve it in footplate, at a
   terminal, or in the hosted web after a fresh sign-in, as step 5 of
   `yardr connector show cloudflare` says.
6. **The Worker's secrets, each on a card.** Two secrets, two cards of
   the same call. The first is step 2's hook secret, read from that
   file:
   ```sh
   yardr bead ask <bead> "Put the Worker's hook secret?" --run "call cloudflare worker_secret account=<account id> name=yardr-email secret=EMAIL_HOOK_SECRET value=~/.yardr/cloudflare-email.secret" --context "The Worker signs each mail it posts with this secret, and the yard's hook checks it. The value is read from the file and shown nowhere."
   ```
   The second is the hook's public address: the yard's
   `hook_public_url` setting, which its hooks are reached under, with
   `/cloudflare-email` for the hook's name. See the setting first:
   ```sh
   yardr settings get hook_public_url
   ```
   It must print an `https` address. Where it says the setting is not
   set, the yard has no public address yet: connect it to an edge
   (`yardr docs edge`) or set the setting first.
   Then write the hook's address to its own file, mode 0600 with no
   trailing newline. Each command below is one thing to type, in a
   block of its own.
   ```sh
   umask 077
   ```
   ```sh
   printf '%s/cloudflare-email' "$(yardr settings get hook_public_url)" > ~/.yardr/cloudflare-email-url.secret
   ```
   ```sh
   chmod 600 ~/.yardr/cloudflare-email-url.secret
   ```
   ```sh
   yardr bead ask <bead> "Put the Worker's hook address?" --run "call cloudflare worker_secret account=<account id> name=yardr-email secret=YARD_HOOK_URL value=~/.yardr/cloudflare-email-url.secret" --context "Where the Worker posts each mail: the yard's public hook address. The value is read from the file and shown nowhere."
   ```
   Each card shows the secret's name and the file's name alone; the
   value stands in no card, note or record.
7. **The Email Routing rule, on a card.** `<address>` is the address the
   yard hears. It must be on a domain whose mail Cloudflare Email Routing
   receives; a subdomain can be one. For such a domain
   `dig +short MX <domain>` names `route1.mx.cloudflare.net` and its
   siblings. List the zone's rules first; where one for the address
   stands, edit it rather than making a second:
   ```sh
   yardr call cloudflare email_rules zone=<zone id>
   ```
   ```sh
   yardr bead ask <bead> "Send <address> to the Worker?" --run "call cloudflare email_rule zone=<zone id> address=<address> worker=yardr-email" --context "Mail to <address> goes to the yardr-email Worker from then on. No other address or rule of the zone changes."
   ```
   Where a rule for the address stands, its id is the list's above:
   ```sh
   yardr bead ask <bead> "Point <address> at the Worker?" --run "call cloudflare email_rule_edit zone=<zone id> rule=<rule id> address=<address> worker=yardr-email" --context "The rule that stands for <address> sends its mail to the yardr-email Worker instead. No other address or rule of the zone changes."
   ```
   The card shows the address and the Worker it sends to. Everything
   else of the zone is untouched: no other address, rule or record
   changes.
8. **The terminal path, the operator's alternative.** Steps 4–7 need
   no npm, no wrangler and no dashboard. The operator who would rather
   type the Cloudflare steps does their work this way instead, and
   skips the cards. In `worker/` of this connector:
   ```sh
   npm install
   ```
   Then its two secrets, each asked unseen. The first is the same 64
   hex characters as step 2's file:
   ```sh
   wrangler secret put EMAIL_HOOK_SECRET
   ```
   The second is the hook's public address, as in step 6: what
   `yardr settings get hook_public_url` prints, followed by
   `/cloudflare-email`. See the setting, then type that address when
   asked:
   ```sh
   yardr settings get hook_public_url
   ```
   ```sh
   wrangler secret put YARD_HOOK_URL
   ```
   Then deploy:
   ```sh
   wrangler deploy
   ```
   Then the rule, in the Cloudflare dashboard, under Email Routing for
   the zone of the address: route `<address>` to the `yardr-email`
   Worker. Everything else of the zone is untouched: no other address,
   rule or record changes.
9. **The first mail.** From the operator's own address, write to
   `<address>`:
   ```text
   Can the shed land on Monday?
   ```
   The sender is mapped to nobody yet, so the delivery is dropped --
   and the operator is offered a mapping card, one per source and
   sender: who the sender is, and at most the first 80 characters
   beside it. Its picks are the yard's users, each naming the identity
   it writes, someone new, and nobody, who is ignored. Pick the
   operator's own user: the pick writes their `cloudflare-email`
   identity in the
   answering write. By hand it is the operator's instead:
   ```sh
   yardr user identity <user> --source cloudflare-email --id <the sender's address, lowercased>
   ```
   The next mail from that address is their word in the yardmaster's
   inbox:
   ```text
   4211 10-25 11:40  hook (all) cloudflare-email message received by mckean (mckean@example.com) on "Can the shed land on Monday?": Can the shed land on Monday?
   ```
   The ignored senders of the source are listed by `yardr source show
   cloudflare-email` and `yardr source ignore cloudflare-email`, and
   removed by `yardr source ignore cloudflare-email --rm <id>`, which
   hears them again with a fresh card.
10. **Replies, optional.** `yardr reply <seq> <text>` on a heard mail
    sends a plain mail back to its sender, from the yard's own address,
    in the same thread of their mail program. A yard that applied this
    connector before it could reply applies it again (step 1). A mail
    heard before that cannot be answered.

    Before setting replies up, check which Email Routing addresses now
    reach this Worker:
    ```sh
    yardr call cloudflare email_rules zone=<zone id>
    ```
    If more than one address reaches it, ask the operator which one
    should appear as the sender of replies.

    A reply has one limit: Cloudflare takes no key that would tell a
    retry from a new mail, so a retry after a lost answer may send the
    same mail twice.

    First, the domain of `<address>` must be one the account sends from:
    in the Cloudflare dashboard, under Email Service, Email Sending,
    onboard it. That adds records under `cf-bounce.<domain>`, and, where
    the domain has no DMARC record, one with `p=reject`, which holds for
    the mail other services send for the domain too.

    Next, write `<address>` down: every reply goes out from this address,
    whichever way the mail came.
    ```sh
    printf '%s\n' '<address>' > ~/.yardr/cloudflare-email.address
    ```

    Then make an API token in Cloudflare (My Profile, API Tokens, Create
    Custom Token) with the one permission **Email Sending: Edit**, on
    the one account. Know what it is: this token can send as any address
    of the account's sending domains, and the session of the crew member
    who answers holds it.

    Give the yard the account before the token, since yardr holds a
    credential back when the address it was given for changes. The
    account id is step 4's:
    ```sh
    yardr bead ask <bead> "Send replies from this Cloudflare account?" --run "source set cloudflare-email site=<account id>" --context "Replies go to Cloudflare's send API under this account; the token is given afterwards, on its own cards."
    ```
    An operator may type `yardr source set cloudflare-email
    site=<account id>` instead. Then the token, on two secret cards, one
    for the yard and one for the crew member who answers, each answered
    as step 4's token is:
    ```sh
    yardr bead ask <bead> "The Cloudflare token for replies, for the yard" --secret cloudflare-email --context "The token made for replies, with the one permission Email Sending: Edit."
    ```
    ```sh
    yardr bead ask <bead> "The same token, for the yardmaster, who answers" --secret cloudflare-email --for-crew yardmaster --context "The same token as on the yard's card."
    ```
    The yard's copy ties the token to that account, so that replies are
    held back should the address change; a reply is sent with the crew
    member's copy. A running session does not see a new token: it takes
    effect when the yardmaster next starts. This starts a fresh session
    once the running one is idle:
    ```sh
    yardr crew restart yardmaster
    ```
    Last, the recipients. On Cloudflare's Free plan the yard can write
    only to addresses verified as destination addresses of the account.
    List them:
    ```sh
    yardr call cloudflare email_addresses account=<account id>
    ```
    An address is added in the Cloudflare dashboard, under Email Routing,
    Destination addresses, and verified by the link Cloudflare mails to
    it. A reply to any other address sends nothing, and `yardr reply`
    says that the address is not a verified one.
11. **Ending.** Delete the Email Routing rule of step 7 — in the
    dashboard, on either path, since no call deletes a rule — and remove
    the hook:
    ```sh
    yardr hook rm cloudflare-email
    ```
    Events the hook accepted are kept. Where replies were set up, delete
    their token in Cloudflare too, and the file
    `~/.yardr/cloudflare-email.address`.
