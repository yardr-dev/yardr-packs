# Setting up Infomaniak Calendar

The connector wires Infomaniak Calendar into the yard as the declared source
`infomaniak-calendar`: the calendars listed, a calendar's events listed in a
window and read, and timed events created and edited without inviting anyone.
Each call goes out with a token you make in Infomaniak's manager and type
unseen, so nothing is minted and no new copy of a secret is stored beyond the
one file only you can read. It is the twin of `google-calendar`, with that
connector's call names and arguments where the service has a counterpart; README.md
says where it has none, and what was and was not tried against the live
service (nothing was).

Every crew member granted a call acts as the one Infomaniak user the token was
made for. The token can do more than the connector's five calls, whatever the
yard grants: make it for a user whose calendars the yard may touch.

1. **The token, in Infomaniak's manager.** Log in to the manager, open the
   token list, and create a token:
   - Where: the token link in [Infomaniak's guide to API tokens (FAQ 2582)](https://www.infomaniak.com/en/support/faq/2582)
     resolves to `https://manager.infomaniak.com/v3/ng/profile/user/token/list`.
     I checked the link on 10 November 2026; the manager requires a login, so
     its contents were not inspected. The calendar MCP server's README still
     names `https://manager.infomaniak.com/v3/ng/accounts/token/list`.
   - Name it for the yard, and choose the scopes `workspace:calendar` and
     `user_info`, the pair that MCP server's README asks for.
   - The validity is unlimited unless you set one. A token is switched off after
     a year unused, and is revoked from the same list.
   - The manager asks for your account password, then shows the token once.
     Copy it for step 3 or 4. It goes in no file, note or message.
2. **Apply the connector.** As the operator, in a terminal, from the yardr-packs
   checkout with nothing uncommitted in it. The setup card of step 3 is refused
   for a connector applied from a directory with an uncommitted change (a new file
   counts) or at another commit than the apply was made at, and any commit of
   the repository moves that, so ask for the card before the checkout moves on.
   The apply shows the plan, the digest and the one program the connector runs as
   you, `infomaniak-calendar/build-edit`, which needs `curl` and `jq`, and asks:
   Commands below call the connector's directory (the `infomaniak-calendar`
   directory of the yardr-packs checkout) `<connector dir>`.
   ```sh
   yardr connector apply <connector dir>
   # applied connector infomaniak-calendar to the yard: 1 created, 0 changed, 0 unchanged
   # source infomaniak-calendar is declared: 5 calls under https://api.infomaniak.com (yardr source show infomaniak-calendar)
   ```
3. **The setup card, and the token.** Two cards, each asked by a crew member.
   The first sets the connector up and grants a preset: the card shows the
   declaration and `build-edit` whole, as the apply does, names where the calls
   go, `https://api.infomaniak.com`, says that no account is set, and says what
   the preset grants. The preset is in the command, one of the three step 5
   lists, and the first try's is `read`. The operator approves it at a terminal
   with `yardr bead answer <bead> <ask> --approve`:
   ```sh
   yardr bead ask <bead> - <<'ASK'
   Q: Set up Infomaniak Calendar for the yardmaster?
   C: The yardmaster reads the calendars and their events. It creates and edits nothing yet.
   R: connector setup infomaniak-calendar --crew yardmaster --preset read --account new
   ASK
   ```
   On approval the yard applies the connector and grants the preset. It sets no
   token: `--account new` leaves that to the second card, a secret card, which
   the operator answers at a terminal with `yardr bead answer <bead> <ask>
   --secret`. That reads the token as it is typed, unseen. The yard's server
   writes it to `~/.yardr/sources/infomaniak-calendar.env`, and the answer on
   the bead holds the name given and never the value. Step 7's check tries the
   token, with the source's check call, `calendars`:
   ```sh
   yardr bead ask <bead> "The Infomaniak Calendar token" --secret infomaniak-calendar --context "The token of SETUP.md step 1, made in the Infomaniak manager with the scopes workspace:calendar and user_info."
   ```
   Another preset is the first card asked again with another `--preset`, and
   with `--account keep` in place of `--account new` once the token stands,
   since yardr refuses `new` for a source that holds a token already.
4. **The token, typed by the operator.** The operator asking the first card of
   themselves is refused, since the operator needs no card: they type the
   token unseen. The command asks for the value and shows nothing as it is
   typed or pasted, and the yard's server writes it to
   `~/.yardr/sources/infomaniak-calendar.env`, a file only you can read.
   ```sh
   yardr source key infomaniak-calendar
   # source infomaniak-calendar: INFOMANIAK_CALENDAR_TOKEN is set in ~/.yardr/sources/infomaniak-calendar.env
   ```
   The yard sends the token to the host it was given for and to no other: a
   copy of the declaration that names another base is refused before anything
   is sent, until the token is given again.
5. **The grants.** A connector of kind `source` asks none at import, so what a crew
   member may call is granted afterwards, on the card of step 3 or by hand.
   `yardr connector show infomaniak-calendar` prints the sets the connector suggests, the
   three presets the card takes as its `--preset`: `read`, the three read calls
   (`calendars`, `events` and `event`, and any read call the source is later
   given); `create`, those and `create`; `everything`, those and `edit`.
   `yardr source grant` takes no `--preset` for a connector applied from a directory
   (yardr answers "no embedded connector declares it, so no preset names its
   calls"), so by hand each call is granted by its own name, and the operator
   types them:
   ```sh
   yardr source grant infomaniak-calendar read --crew yardmaster
   ```
   ```sh
   yardr source grant infomaniak-calendar create --crew yardmaster
   ```
   ```sh
   yardr source grant infomaniak-calendar edit --crew yardmaster
   ```
   `read` covers every read call and no update; `create` and `edit` each change
   something in the calendar and are granted by their names alone. A grantee
   who comes later gets one card for the grant:
   ```sh
   yardr bead ask <bead> "Let the reviewers read Infomaniak Calendar" --run "source grant infomaniak-calendar read --group reviewers" --context "The reviewers list and read calendar events to check a bead's work; the card names each call it covers."
   ```
   `yardr source show infomaniak-calendar` lists each call with its kind and
   who may make it.
6. **The limits.** Infomaniak allows 60 requests a minute. The yard holds a
   caller to 60 calls an hour of a source and 10 of them updates, which is
   stricter; an `edit` is two requests to Infomaniak, the read and the write.
   If the crew needs more, the operator raises them:
   ```sh
   yardr source set infomaniak-calendar calls_per_hour=300
   ```
7. **Check it.** The source's check call lists the calendars with the token the
   yard was given, and the check says whether `edit`'s program can be run:
   ```sh
   yardr source check infomaniak-calendar
   # infomaniak-calendar: credential: INFOMANIAK_CALENDAR_TOKEN is set in ~/.yardr/sources/infomaniak-calendar.env
   # infomaniak-calendar: check call calendars (GET /1/calendar/pim/calendar): 200 in 412ms, 214 bytes
   # infomaniak-calendar: data: {"calendars":[{"id":41,"name":"Personal","default":true}]}
   # infomaniak-calendar: command call.edit.build (infomaniak-calendar/build-edit): can be run
   ```
   The listing is where the calendar ids are: every other call that names a
   calendar takes the number `id` shown there, and the calendar marked
   `default` is the account's own. A 401 or a 403 says the service did not
   take the token for the calendar: it was revoked, was made for another
   account, or lacks the scope `workspace:calendar`. (The lines above are the
   shape of an answer, not one the service gave: see README.md.)
8. **Try it.** As the operator, who may make any call: the calendars, a week's
   events, one event read, an event created:
   ```sh
   yardr call infomaniak-calendar calendars
   ```
   ```sh
   yardr call infomaniak-calendar events calendarId=<an id calendars showed> timeMin="2026-11-16 00:00:00" timeMax="2026-11-23 00:00:00"
   ```
   ```sh
   yardr call infomaniak-calendar event eventId=<an id the listing showed>
   ```
   ```sh
   yardr call infomaniak-calendar create calendarId=<an id> summary="Lunch with Ada" start="2026-11-20 12:00:00" end="2026-11-20 13:00:00" timezone=Europe/Zurich location="Cafe Roma"
   ```
   An edit changes only what it names; the event is read first and sent back
   whole, so what it leaves out stays, its attendees and alarms included:
   ```sh
   yardr call infomaniak-calendar edit eventId=<the id create answered with> location="Cafe Novo"
   ```
   A time is a wall clock, `YYYY-MM-DD HH:MM:SS`, with no offset: in the
   account's own timezone for `events`, in `timezone` (an IANA name) for
   `create`, and in the event's own timezone for `edit`. An event created or
   edited invites no one and notifies no one.

What is not there, on purpose: inviting anyone (no attendees, and
`notifyAttendees` is false); moving or deleting an event; all-day events and
recurrence (an edit refuses an event that recurs, and the times of an all-day
one); booking a room; the address book; searching or paging an events list;
the kMeet meeting call; the CalDAV fallback at `sync.infomaniak.com`; and any
call the connector does not list. The yard's source format cannot express what is not
listed, and the connector does not change yardr.
