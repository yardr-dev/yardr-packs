# bexio time entries and projects

One bexio account's time entries, projects and tasks, read and written
through bexio's REST API as the user whose login the yard mints from. Four
declared sources, so that reading can be granted without writing, and time
apart from project work:

- `bexio-time`: list, search and read time entries, and read the entry
  statuses, work types (client services), users and projects they name.
- `bexio-time-write`: create an entry as a fixed duration on one date, and
  delete one of the logged-in user's own that is not yet billed.
- `bexio-projects`: list and read projects, their work packages and
  milestones, and tasks, with the states, types, statuses and priorities
  they name.
- `bexio-projects-write`: create and edit projects, work packages,
  milestones and tasks. No call deletes.

Any yard on the machine applies it for its own account: the account is
the mint's input `BEXIO_ACCOUNT`, and no text of the pack names one.
Nothing here is compiled into yardr; apply it with:

Commands below call the pack's directory (the `bexio` directory of the
yardr-packs checkout) `<pack dir>`.

```sh
yardr connector apply <pack dir>
```

from main of this repository. SETUP.md is the operator's steps: the
app at bexio, the login, the scopes, naming the account and the grants.

## The calls

The scopes are the ones in bexio's API reference (docs.bexio.com, read 10
December 2026). `general` is bexio's mark for a call any login reads.

`bexio-time`, all of kind read; the preset `read` grants them all:

| call | bexio request | parameters | scope |
|---|---|---|---|
| `me` | `GET /3.0/users/me` | | general |
| `timesheets` | `GET /2.0/timesheet` | `limit`, `offset`, `order_by` | `monitoring_show` |
| `timesheets_search` | `POST /2.0/timesheet/search` | `user_id`, `project_id`, `client_service_id`, `contact_id`, `status_id` (one at least), `limit`, `offset`, `order_by` | `monitoring_show` |
| `timesheet` | `GET /2.0/timesheet/{id}` | `id` | `monitoring_show` |
| `timesheet_statuses` | `GET /2.0/timesheet_status` | | general |
| `client_services` | `GET /2.0/client_service` | `limit`, `offset` | general |
| `users` | `GET /3.0/users` | `limit`, `offset` | general |
| `projects` | `GET /2.0/pr_project` | `limit`, `offset`, `order_by` | `project_show` |

`bexio-time-write`; the preset `write` grants its two update calls:

| call | bexio request | parameters | scope |
|---|---|---|---|
| `me` | `GET /3.0/users/me` | | general |
| `timesheet_create` | `POST /2.0/timesheet` | `user_id`, `date`, `duration`, `client_service_id`, `text`, `allowable_bill`; `project_id`, `package_id`, `milestone_id`, `contact_id`, `status_id` optional | `monitoring_edit` |
| `timesheet_delete` | `GET /3.0/users/me`, `GET /2.0/timesheet/{id}`, then `DELETE /2.0/timesheet/{id}` | `id` | `monitoring_show`, `monitoring_edit` |

`bexio-projects`, all of kind read; the preset `projects-read` grants them
all:

| call | bexio request | parameters | scope |
|---|---|---|---|
| `me` | `GET /3.0/users/me` | | general |
| `projects` | `GET /2.0/pr_project` | `limit`, `offset`, `order_by` | `project_show` |
| `project` | `GET /2.0/pr_project/{id}` | `id` | `project_show` |
| `project_states` | `GET /2.0/pr_project_state` | | general |
| `project_types` | `GET /2.0/pr_project_type` | | general |
| `packages` | `GET /3.0/projects/{project_id}/packages` | `project_id`, `limit`, `offset` | `project_show` |
| `package` | `GET /3.0/projects/{project_id}/packages/{package_id}` | `project_id`, `package_id` | `project_show` |
| `milestones` | `GET /3.0/projects/{project_id}/milestones` | `project_id`, `limit`, `offset` | `project_show` |
| `milestone` | `GET /3.0/projects/{project_id}/milestones/{milestone_id}` | `project_id`, `milestone_id` | `project_show` |
| `tasks` | `GET /2.0/task` | `limit`, `offset`, `order_by` | `task_show` |
| `tasks_search` | `POST /2.0/task/search` | `user_id`, `contact_id`, `status_id`, `subject` (one at least), `limit`, `offset`, `order_by` | `task_show` |
| `task` | `GET /2.0/task/{id}` | `id` | `task_show` |
| `task_statuses` | `GET /2.0/todo_status` | | `task_show` |
| `task_priorities` | `GET /2.0/todo_priority` | | `task_show` |

`bexio-projects-write`; the preset `projects-write` grants its eight update
calls:

| call | bexio request | parameters | scope |
|---|---|---|---|
| `me` | `GET /3.0/users/me` | | general |
| `project_create` | `POST /2.0/pr_project` | `name`, `contact_id`, `user_id`, `state_id`, `type_id`; `contact_sub_id`, `document_nr`, `start_date`, `end_date`, `comment`, `invoice_type_id`, `invoice_amount`, `budget_type_id`, `budget_amount` optional | `project_edit` |
| `project_edit` | `POST /2.0/pr_project/{id}` | `id` and those of `project_create` | `project_edit` |
| `package_create` | `POST /3.0/projects/{project_id}/packages` | `project_id`, `name`; `estimated_hours`, `comment`, `milestone_id` optional | `project_edit` |
| `package_edit` | `PATCH /3.0/projects/{project_id}/packages/{package_id}` | `project_id`, `package_id`; `name`, `estimated_hours`, `comment`, `milestone_id` (one at least) | `project_edit` |
| `milestone_create` | `POST /3.0/projects/{project_id}/milestones` | `project_id`, `name`; `end_date`, `comment`, `parent_milestone_id` optional | `project_edit` |
| `milestone_edit` | `PATCH /3.0/projects/{project_id}/milestones/{milestone_id}` | `project_id`, `milestone_id`; `name`, `end_date`, `comment`, `parent_milestone_id` (one at least) | `project_edit` |
| `task_create` | `POST /2.0/task` | `subject`, `user_id`; `finish_date`, `info`, `contact_id`, `sub_contact_id`, `project_id`, `status_id`, `priority_id` optional | `task_edit` |
| `task_edit` | `POST /2.0/task/{id}` | `id` and those of `task_create` | `task_edit` (the reference says `task_show`) |

What is behind the tables:

- `me` is each source's check call: `yardr source check <source>` mints a
  token and reads the login's user.
- No call takes a date range. bexio's reference names the search fields
  of a time entry: `id`, `client_service_id`, `contact_id`, `user_id`,
  `pr_project_id` and `status_id`, and no date. An agent lists newest
  first (`order_by=date_desc`) and pages with `offset` until the entries
  are older than the range. `limit` is at most 2000, as bexio holds it;
  bexio's default is 500.
- `timesheets_search` builds its body with `bexio-timesheet-search-body`:
  one `{field, value, criteria: "="}` for each id given (`project_id` is
  bexio's `pr_project_id`), and it refuses a search with none, which
  `timesheets` is for.
- `timesheet_create` builds its body with `bexio-timesheet-create-body`,
  the body builder a hand-made source of one account used: the entry's
  `tracking` is always `{type: duration, date, duration}`, never a
  stopwatch or a range. It refuses a duration of 0:00 or over 16:00, an
  empty text, a `package_id` without `project_id`, and any parameter it
  does not know (yardr refuses those first; the builder holds to it
  when run by itself).
- `timesheet_delete` is guarded by `bexio-timesheet-delete-guard`, its
  build: it reads `me`, the entry and the account's statuses with the
  yard's token and refuses, so nothing is deleted, unless the entry's
  `user_id` is the logged-in user's and its status's `translation_key` is
  `lib.model.monitoring_status.type_open` or `.type_in_work`, as one
  account answered them. Status ids differ by account, so the guard goes
  by the key, and refuses an unknown or missing one. It then
  prints `{}`, which goes out as the DELETE's body. bexio records no
  creator on an entry, so this is as near to "an entry this yard created"
  as the pack can check.
- The eight create and edit calls build their bodies with one builder per
  thing, `bexio-project-body`, `bexio-package-body`, `bexio-milestone-body`
  and `bexio-task-body`, told `create` or `edit` by the declaration. Each
  puts the parameters under bexio's names (`state_id` is `pr_state_id`, a
  task's `project_id` is `pr_project_id`), leaves the ids of the path out
  of the body, and refuses any parameter it does not know. A package's
  milestone goes out as `milestone_id`, as bexio's answer names it: the
  reference's `pr_milestone_id` was ignored without an error.
- `package_edit` and `milestone_edit` are PATCHes and send only what is
  given; an edit with nothing to change is refused. `project_edit` and
  `task_edit` are POSTs for which the reference marks the same fields
  required as for the create, so the calls require them too. It does not
  say what becomes of an optional field left out: most were seen to be
  kept, and SETUP.md names those and the untested ones, which the caller
  reads first and gives if they are to stay.
- The reference offers more fields than the calls take: a package's spent
  hours, which time entries make; a task's reminder, `module_id`,
  `entry_id` and `communication_kind_id`, whose values it does not explain.
- `tasks_search` builds its body with `bexio-task-search-body`: ids match
  exactly, `subject` in part (`like`). bexio's reference names no project
  among a task's search fields.
- In one account an entry whose `status_id` is 3 was answered 403 to an
  edit, and a stopwatch entry sent again was seen to restart at 0:00. Both are in SETUP.md for whoever uses the calls.

## The mint

`bexio-mint` is every source's `mint_command`. It tries bexio's IPv4
addresses first and gives each address 3 seconds to connect, so a machine
with an IPv6 route but no working IPv6 still gets its token. When bexio's
token endpoint answers with an HTTP error it keeps the error body, which
may echo what was submitted, out of its message; it takes any 400 for a
refused login and says to run `bexio-login` again. `yardr connector check
<pack dir>` prints the sha256 of the file in the pack.

The core runs it with `{inputs, scope}` on stdin, where the one input is
`BEXIO_ACCOUNT`, and reads `{token, expires_at}` on stdout. It reads the login
`~/.config/bexio-mint/<account>.json` that `bexio-login <account>` made,
takes a lock beside it, refreshes it at bexio's token endpoint, writes
the refresh token bexio rotates back in one step, and prints the access
token. It prints no client secret and no refresh token.

`bexio-login` is no source's command: a person runs it in a terminal, once
per account, as `<pack dir>/bexio-login <account>`. It asks for the client
ID and secret of the app registered at bexio, signs in through the browser
(OAuth authorization code with PKCE), catches bexio's answer on
`http://127.0.0.1:8765/callback` and writes the login's file, readable by
that OS user alone. It asks for the scopes the pack's calls need and no
more; `BEXIO_EXTRA_SCOPES` adds others. SETUP.md steps 1 and 2 are the
whole of it.

## Files

- `pack.yaml`: the pack, of kind source, its four sources and its presets.
- `bexio-time.yaml`, `bexio-time-write.yaml`, `bexio-projects.yaml`,
  `bexio-projects-write.yaml`: the declarations.
- `bexio-mint`: the mint command.
- `bexio-login`: makes an account's login, run by a person in a terminal.
- `bexio-timesheet-search-body`, `bexio-timesheet-create-body`,
  `bexio-task-search-body`, `bexio-project-body`, `bexio-package-body`,
  `bexio-milestone-body`, `bexio-task-body`: the body builders.
- `bexio-timesheet-delete-guard`: the delete's build, which checks the
  entry before it goes.
- `SETUP.md`: the operator's steps.
- `test`: the pack's tests, which `.yardr/test` runs.
- `testdata/`: what the tests read: `declaration.json`, the builders'
  cases under `build/`, the delete guard's tests under `guard/`, the
  login's under `login/` and the mint's under `mint/`.

## Runtimes

`bexio-mint` and the builders need `python3` (3.8 or later, nothing to
install) on the PATH of the yard's server, and the delete guard needs
`bash`, `curl` and `jq` there. `bexio-login` needs the same `python3`, a
browser on the machine it runs on, and port 8765 of 127.0.0.1 free while it
runs. The test needs `jq`, `python3`, and one of ruby, python3 with PyYAML
or yq, to read the declarations as data; with yardr on PATH (or `YARDR` naming it) it also compares the calls
with what `yardr connector check` reads and tries the grants SETUP.md
teaches in a scratch yard.

## Testing

```sh
<pack dir>/test
```

needs no network and no secret. It compares the declarations, read as
data, with `testdata/declaration.json`, and refuses a DELETE in the two
projects sources; runs each builder on the cases of
`testdata/build/cases.json` and compares the body it prints, or its
refusal, with the case; runs the login's tests
(`testdata/login/test_bexio_login.py`), which hold its default scopes to
the list of SETUP.md step 2 and open no browser; and runs the mint's
(`testdata/mint/test_bexio_mint.py`), which mint against a stand-in token
endpoint on 127.0.0.1. The tests try nothing against a bexio account.

## Left out

Deleting or archiving a project, deleting a work package, milestone or
task, setting up project types and states (done by hand in bexio),
listing contacts, moving an entry to another work package and setting its
status (billing, as one account does it, which stays in that account's own
source), creating work types (done by hand in bexio), editing an entry,
and anything that decides what to enter or create.
