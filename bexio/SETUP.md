# Setting up bexio time entries and projects

The pack wires one bexio account's time entries (Zeiterfassung), projects
and tasks into the yard as four declared sources:

- `bexio-time` reads: the account's time entries, listed, searched by
  user, project, work type, contact or status, and read one by one; the
  entry statuses, the work types (client services), the users and the
  projects. It changes nothing in bexio.
- `bexio-time-write` writes: it creates one entry as a fixed duration on
  one date, and deletes one of the logged-in user's own that is not yet
  billed.
- `bexio-projects` reads: the projects with their states and types, the
  work packages and milestones of a project, and the tasks with their
  statuses and priorities. It changes nothing in bexio.
- `bexio-projects-write` writes: it creates and edits projects, work
  packages, milestones and tasks. It deletes nothing.

They are four so that reading can be granted without writing, and time
apart from project work. A yard that wants some of them leaves the others
without an account (step 4) and without a grant (step 6).

All act as the bexio user who made the login (step 1), with that user's
rights in bexio: every agent granted a call reads, or writes, what that
user may. The yard does not narrow it per person.

The steps follow bexio's API reference (docs.bexio.com) as of 10 December
2026. The time entry calls are the ones a hand-made source of one account
used on a live account. The edits of projects, work packages, milestones
and tasks were tried on one on 11 December 2026; what was seen is under
"What bexio was seen to do" below.

1. **The login.** The token comes from a login that the pack's
   `bexio-login` makes once per account, by a person at a terminal, in the
   browser, through an app registered at bexio. It stores the login in
   `~/.config/bexio-mint/<account>.json` of the OS user that runs it, which
   must be the one that runs the yard, readable by that user alone.
   `<account>` is a name you choose, such as `example` (letters, digits and
   `. _ @ -`), and the one the yard is told in step 4.

   **A machine that already has a login** for its account, a file under
   `~/.config/bexio-mint`, keeps using it: name the same account in step 4
   and the mint reads the same file. Two yards on one login share its
   refresh token, which bexio replaces at each mint; the mint holds a lock
   beside the file while it does, so two mints at once queue and do not
   spend the same token.

   **A new account** is registered and logged in once:
   1. Sign in at <https://developer.bexio.com> and create an app, under any
      name.
   2. Under its redirect URLs, add exactly
      `http://127.0.0.1:8765/callback`. There the browser hands the login
      back to `bexio-login` on your own machine; nothing is exposed to the
      internet.
   3. Allow the scopes of step 2 and save.
   4. bexio shows the app's client ID and client secret. Keep the page open
      for the next command, and give the two to `bexio-login` alone: they
      go into no chat, no bead and no file of your own.
   5. Log in, in a terminal on the yard's machine:
      ```sh
      <pack dir>/bexio-login <account>
      ```
      It asks for the client ID and the client secret (not shown as you
      type) and opens the browser. Sign in as the bexio user the yard is to
      act as and allow the app. The terminal then says where it saved the
      login.

   The login lasts as long as it is used: bexio ends one that was unused
   for a year. Where the mint's error says to run `bexio-login <account>`,
   it is the command of 5 above. A second account is a second run under
   another name, with its own file.

2. **The scopes.** The login must carry these, and the app at
   developer.bexio.com must allow them:
   - `openid` and `profile`, for the sign-in itself
   - `monitoring_show`, for every time entry call of `bexio-time`
     (`timesheets`, `timesheets_search`, `timesheet`), and for
     `timesheet_delete`, which reads the entry before it deletes it
   - `monitoring_edit`, for `timesheet_create` and `timesheet_delete`
   - `project_show`, for `projects` of `bexio-time`, and for the project,
     work package and milestone calls of `bexio-projects`
   - `project_edit`, for every project, work package and milestone call of
     `bexio-projects-write`
   - `task_show`, for every task call of `bexio-projects` (`tasks`,
     `tasks_search`, `task`, `task_statuses`, `task_priorities`)
   - `task_edit`, for `task_create` and `task_edit` of
     `bexio-projects-write`; bexio's reference marks the edit `task_show`,
     so the login carries both
   - `offline_access`, so that the login outlives the browser session

   `me`, `users`, `client_services`, `timesheet_statuses`,
   `project_states` and `project_types` are marked `general` in bexio's
   reference, a mark its scope table has no row for: any login of the
   account reads them. `bexio-login` asks for the scopes above and no
   others, and at the end of a login it names in a warning each one bexio
   did not grant. The login's file keeps what bexio granted, under `scope`;
   it holds the app's secret too, so read that one field and not the file:
   ```sh
   jq -r .scope ~/.config/bexio-mint/<account>.json
   ```

   **A login made without one of these** does not gain it later: a call
   that needs it is answered 403 until the login is made again. `me` needs
   none of them, so step 5 passes all the same; compare the login's
   `scope` with the list above. To add a scope:
   1. At developer.bexio.com, open the account's app, allow the missing
      scopes and save. Keep the page open for its client ID and secret.
   2. Run `<pack dir>/bexio-login <account>` again, with the same account
      name. It asks for the client ID and secret, opens the browser, and
      replaces the login's file.
   3. Read its last lines: a scope bexio still did not grant is named in a
      warning. The sources need no change; the next call mints from the
      new login.

   **A login that other bexio work uses too** may carry scopes that are not
   above, and a new login has only those it asks for. Read the file's
   `scope` first, and name the others before the command, or that work
   loses them:
   ```sh
   BEXIO_EXTRA_SCOPES="<scope> <scope>" <pack dir>/bexio-login <account>
   ```

   The scopes do not widen the bexio user's own rights: a call that still
   answers 403 with the scope granted is the user's rights in bexio or
   what the account's plan includes, and no new login mends it.

3. **Apply the pack.** As the operator, from main of a checkout of the
   yardr-packs repository:
   ```sh
   yardr connector apply <pack dir>
   ```

4. **Name the account.** Each source the yard is to use is told the account
   whose login it mints from, `BEXIO_ACCOUNT`: the `<account>` of step 1,
   such as `example`. It is a name, not a secret. The command asks for it:
   ```sh
   yardr source key bexio-time BEXIO_ACCOUNT
   ```
   ```sh
   yardr source key bexio-time-write BEXIO_ACCOUNT
   ```
   ```sh
   yardr source key bexio-projects BEXIO_ACCOUNT
   ```
   ```sh
   yardr source key bexio-projects-write BEXIO_ACCOUNT
   ```
   The mint reads the login on the yard's machine and sends it to
   bexio's token endpoint alone; the token it answers is good for a few
   minutes and the yard keeps it in memory alone.

5. **Try it.** The check call of each source is `me`, the bexio user the
   login belongs to, so this mints a token and reads it:
   ```sh
   yardr source check bexio-time
   ```
   ```sh
   yardr source check bexio-time-write
   ```
   ```sh
   yardr source check bexio-projects
   ```
   ```sh
   yardr source check bexio-projects-write
   ```
   A check that stops before it reaches the API is the mint, and its
   error says what to do: no login for the account, or a login bexio
   refused (unused for a year, or the app's access revoked), each runs
   `<pack dir>/bexio-login <account>` again.

6. **The grant.** A pack of kind source asks none at import, so what a
   crew member may call is granted afterwards. The pack's presets, as
   `yardr connector show <pack dir>` prints them:
   1. `read`: every call of `bexio-time`. It changes nothing in bexio.
   2. `write`: `timesheet_create` and `timesheet_delete` of
      `bexio-time-write`.
   3. `projects-read`: every call of `bexio-projects`. It changes nothing
      in bexio.
   4. `projects-write`: the eight create and edit calls of
      `bexio-projects-write`.

   Reading time entries, and projects:
   ```sh
   yardr source grant bexio-time read --crew yardmaster
   ```
   ```sh
   yardr source grant bexio-projects read --crew yardmaster
   ```
   Writing, each update call by its name, since `read` covers none:
   ```sh
   yardr source grant bexio-time-write timesheet_create --crew yardmaster
   ```
   ```sh
   yardr source grant bexio-time-write timesheet_delete --crew yardmaster
   ```
   ```sh
   yardr source grant bexio-projects-write project_create --crew yardmaster
   ```
   ```sh
   yardr source grant bexio-projects-write project_edit --crew yardmaster
   ```
   ```sh
   yardr source grant bexio-projects-write package_create --crew yardmaster
   ```
   ```sh
   yardr source grant bexio-projects-write package_edit --crew yardmaster
   ```
   ```sh
   yardr source grant bexio-projects-write milestone_create --crew yardmaster
   ```
   ```sh
   yardr source grant bexio-projects-write milestone_edit --crew yardmaster
   ```
   ```sh
   yardr source grant bexio-projects-write task_create --crew yardmaster
   ```
   ```sh
   yardr source grant bexio-projects-write task_edit --crew yardmaster
   ```
   A caller makes 10 updates of a source an hour unless the operator sets
   another number, which a project with its packages soon passes:
   ```sh
   yardr source set bexio-projects-write updates_per_hour=60
   ```
   A grantee who comes later gets a card:
   ```sh
   yardr bead ask <bead> "Let the reviewers read bexio time entries" --run "source grant bexio-time read --group reviewers" --context "The preset read gives reviewers every time entry, work type, user and project of the account, read only."
   ```

## What an agent does with it

Who is who, and what an entry is booked on: the account's users, its work
types and its projects, each with the id an entry names.

```sh
yardr call bexio-time users
```
```sh
yardr call bexio-time client_services
```
```sh
yardr call bexio-time projects order_by=name
```

One user's entries, newest first, a hundred at a time, and the next
hundred:

```sh
yardr call bexio-time timesheets_search user_id=<user id> order_by=date_desc limit=100
```
```sh
yardr call bexio-time timesheets_search user_id=<user id> order_by=date_desc limit=100 offset=100
```

bexio's search has no date: for a range, list newest first and page on
until the entries are older than it. `timesheets` lists every user's
entries the same way.

An entry of one hour and a half on one date, after the person it is for
confirmed it:

```sh
yardr call bexio-time-write timesheet_create user_id=<user id> date=2026-12-10 duration=1:30 client_service_id=<work type id> allowable_bill=true text="Offerte überarbeitet" project_id=<project id>
```

A project's ids come from the lists: its state and type, then the packages
and milestones of one project.

```sh
yardr call bexio-projects project_states
```
```sh
yardr call bexio-projects project_types
```
```sh
yardr call bexio-projects packages project_id=<project id>
```
```sh
yardr call bexio-projects milestones project_id=<project id>
```

A milestone, a work package under it, and a task for one user:

```sh
yardr call bexio-projects-write milestone_create project_id=<project id> name="Abnahme" end_date=2027-01-31
```
```sh
yardr call bexio-projects-write package_create project_id=<project id> name="Dokumentation" estimated_hours=8 milestone_id=<milestone id>
```
```sh
yardr call bexio-projects-write task_create subject="Unterlagen versenden" user_id=<user id> project_id=<project id> finish_date=2026-12-31T17:00:00+01:00
```

The pack has no list of contacts: a project's `contact_id` is taken from
another project of the same customer, or from the contact's page in bexio.
User ids come from `users` of `bexio-time`.

What bexio was seen to do, or its reference says, and the calls keep to:

- **Always a duration.** An entry is created as a duration on one date,
  never a stopwatch: a stopwatch runs in bexio, and a stopwatch entry sent
  again was seen to restart at 0:00. `timesheet_create` takes no start,
  end or stopwatch, and refuses a duration of 0:00.
- **A closed entry refuses edits.** In one account an entry whose
  `status_id` is 3 was answered 403 to an edit. Status ids differ by
  account (in another account, 3 is done and 4 invoiced):
  `timesheet_statuses` names the statuses of the account, each with its
  `translation_key`.
- **A delete is for good, and only of one's own open entry.** bexio cannot
  undo it, and records no creator on an entry, so "an entry this yard
  created" cannot be checked. `timesheet_delete` reads the entry first and
  refuses, deleting nothing, unless its `user_id` is the logged-in user's
  and its status, looked up in the account's statuses, is open or in
  progress (`translation_key` `lib.model.monitoring_status.type_open` or
  `lib.model.monitoring_status.type_in_work`). Any other
  status, a status without a key and a status list that cannot be read are
  refused. An entry made for another user, or done or billed, is changed
  by hand in bexio.
- **A milestone is edited by PATCH, and its parent is
  `parent_milestone_id`.** On a live account a POST to the milestone's
  path was answered 404; the PATCH changed the fields it was sent and kept
  the others, as with `comment` alone. `pr_parent_milestone_id` was
  ignored without an error, on the edit and on the create.
- **A work package is edited by PATCH too, and its milestone is
  `milestone_id`.** An edit without `name` and `estimated_hours` kept
  both. `pr_milestone_id`, the reference's name, was ignored without an
  error, on the edit and on the create, and the answer names the field
  `milestone_id`, so the calls send that. That bexio takes it on a write
  is not tried yet: look at `milestone_id` in the answer.
- **A project and a task are edited by POST, with their required fields
  again.** The reference wants a project's name, contact, user, state and
  type, and a task's subject and user, on the edit as on the create:
  read the project or the task first and give them again. It does not say
  that an optional field left out is kept. These were seen to be: a
  project's `start_date`, `end_date`, `comment` and budget, and a task's
  `finish_date`, `info`, `project_id`, `status_id` and `priority_id`. Not
  tested are a project's `contact_sub_id`, `document_nr`,
  `invoice_type_id` and `invoice_amount`, and a task's `contact_id` and
  `sub_contact_id`: give those that are to stay. A task's
  reminder is no parameter of the calls: look in bexio whether it is still
  there after an edit.
- **A create sent twice is made twice.** The pack knows no header by which
  bexio would tell a repeat. After a call that timed out, list first, then
  create again. Nothing here deletes the second one; that is done by hand
  in bexio.
- **No search of tasks by project.** Page through `tasks` and read each
  one's `project_id`.

Left out on purpose: deleting or archiving a project, deleting a work
package, milestone or task, setting up project types and states (done by
hand in bexio), moving an entry to another work package and setting its
status (billing, as one account does it), creating work types (done by
hand in bexio), and anything that decides what to enter or create.
