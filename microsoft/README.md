# Microsoft

SharePoint and OneDrive documents through Microsoft Graph, read as one
Entra app. As the declared source `microsoft`, an agent lists a tenant's
sites, a site's document libraries, and the folders and files of a
library, reads one item's metadata and its link, downloads one item's
file, and searches documents by words. No call changes anything in
Microsoft 365. The download, `content`, writes a file in the working
directory of whoever calls it, and is granted by its name. Search hits
can include short excerpts from matching documents in Graph's `summary`
field. Nothing here is compiled into yardr; apply it with:

Commands below call the connector's directory (the `microsoft` directory of
the yardr-packs checkout) `<connector dir>`.

```sh
yardr connector apply <connector dir>
```

from main of this repository. SETUP.md is the operator's steps, written
for whoever runs Microsoft 365 for the team.

## One identity for the yard

The yard reads as an Entra app with no person signed in. Whatever the
app may read, every agent granted a call of this source reads, and the
yard does not narrow it per person. SETUP.md says this before its first
step and again at the grant, and sets the narrow permission
(Sites.Selected, granted site by site) beside the broad ones.

## The calls

All of kind read, and `content` is a file call, which the word `read`
does not cover: the one preset, `read`, grants the word and names
`content`. The permissions are the application permissions Microsoft's
pages list for each request, read on 2 November 2026 (24 November 2026
for `content`).

| call | Graph request | parameters | permission |
|---|---|---|---|
| `sites` | `GET /sites?search={query}` | `query` | Sites.Read.All. Microsoft: "doesn't support the Sites.Selected application permission" |
| `drives` | `GET /sites/{site}/drives` | `site` | Files.Read.All or Sites.Read.All, or Sites.Selected on a granted site |
| `root` | `GET /drives/{drive}/root/children` | `drive`, `top` (50) | as `drives` |
| `children` | `GET /drives/{drive}/items/{item}/children` | `drive`, `item`, `top` (50) | as `drives` |
| `item` | `GET /drives/{drive}/items/{item}` | `drive`, `item` | as `drives` |
| `content` | `GET /drives/{drive}/items/{item}/content`, answered by a file | `drive`, `item` | as `drives`; Microsoft marks Files.Read.All least privileged for it |
| `search` | `POST /search/query`, entityTypes `driveItem` | `query`, `region`, `size` (10), `from` (0) | Files.Read.All or Sites.Read.All. Sites.Selected is not listed |

What is behind the table:

- `search` is a POST and a read. yardr refuses only PUT, PATCH and
  DELETE on a read call.
- `root` is a call of its own because Microsoft documents no
  `items/root` alias. A library's top level is the drive's `root`
  relationship, and without the call an agent could list libraries and
  not open one.
- Microsoft requires `region` of a search made with application
  permissions: the tenant's data location code, such as `NAM`. Graph
  gives it as `dataLocationCode` for a Multi-Geo tenant and for no
  other, so the call takes it as a parameter and SETUP.md says where to
  find it. App-only search covers shared content only. The request names
  no `sharePointOneDriveOptions`, because private content needs an
  index Microsoft builds over days.
- Every request that answers with a driveItem's metadata sends `$select`
  with its own fields.
  A driveItem has `@microsoft.graph.downloadUrl`, a link Microsoft calls
  preauthenticated, which needs no sign-in and lives an hour, so it would
  give an agent a file's bytes outside any grant. Microsoft's page on
  downloading a file has an app get the link by selecting it by name, and
  these requests never name it. A call's `select` keeps top-level keys
  only, so for `root` and `children` the `$select` is all that keeps the
  link out, and `item` drops it a second time. The pages read do not say
  what a request with no `$select` returns.
- `content` is a file call (API 8): its answer is the file's bytes
  and no JSON. Graph answers `GET .../content` with `302 Found` to a
  preauthenticated download URL, the link `@microsoft.graph.downloadUrl`
  carries. yardr follows it itself, with no credential on the second
  request and to a public address alone, keeps the bytes under the yard's
  `blob_max_bytes` (8 MiB unless the operator raised it), and `yardr call`
  writes the file in its own working directory and prints its name and
  size. The link is in no answer, note or event, and the request has no
  `$select`, since the route takes none: the test greps that no `$select`
  of the declaration names the link. Graph downloads only an item with a
  `file` property, so a folder's id is refused. `read` covers no file
  call, as it covers no update, so a standing grant of `read` does not
  widen to writing files, and the preset names `content` beside it.
- Graph also converts while it downloads (`?format=pdf`), and the plain
  download is all this connector declares. Microsoft marks Files.ReadWrite.All
  least privileged for the conversion, against Files.Read.All for the
  download, limits it to a source file of 2 MB, and writes its routes
  under `/me/drive` and `/drive`, where an app with no signed-in person
  has no `/me`. A conversion would be a later call of the connector, if a
  tenant's documents ask for it.
- The `Sites.Selected` column rests on Microsoft's overview of the
  Selected permissions, which says the granted resource decides access
  whichever Graph path reaches it. The pages for these requests do not
  name it. Nothing here has run against a tenant.
- There is no paging. A page that has more keeps `@odata.nextLink` and
  follows none; `search` pages with `from` and `size`. A list's answer
  may be 256 KiB, `answer.max` raised from the 64 KB default, since an
  item with these fields is about 650 bytes and Graph's own page of 200
  is about 130 KB.
- The file names no check call, because which call works depends on the
  permission. yardr makes a mint only for a check call, so `yardr source
  check microsoft` reports where the three values are set and sends
  nothing. The first call is the test (SETUP.md, step 9).
- yardr hands an agent the status of a failed call and not Graph's error
  body.

## The mint

`microsoft-mint` turns the tenant, the app's id and the app's secret
into a token by the OAuth client credentials grant, as Microsoft's page
on the flow writes it: a POST of `client_id`, `scope`
(`https://graph.microsoft.com/.default`), `client_secret` and
`grant_type` to `https://login.microsoftonline.com/<tenant>/oauth2/v2.0/token`.
It answers `{token, expires_at}`, and the yard keeps the token in
memory alone.

The secret goes from stdin through jq to curl's stdin. It is in no
argument, no file and no message. A failure says the HTTP status,
Entra's error if it is one short lower-case word, and the number in
`error_codes`, so a wrong secret reads `answered 401 (invalid_client,
AADSTS7000215)` and never repeats Entra's description. The tenant is
held to letters, digits, dots and dashes, since it is a path segment of
the token address.

The yard passes these proxy and CA variables to a command:
`HTTPS_PROXY`, `https_proxy`, `HTTP_PROXY`, `http_proxy`, `NO_PROXY`,
`no_proxy`, `SSL_CERT_FILE` and `SSL_CERT_DIR`. For this HTTPS endpoint,
curl uses `HTTPS_PROXY` or `https_proxy`, and `NO_PROXY` or `no_proxy`
can bypass it; `SSL_CERT_FILE` and `SSL_CERT_DIR` provide CA roots.
curl ignores uppercase `HTTP_PROXY`, and `http_proxy` applies to HTTP
URLs. The script gives curl no option that overrides these variables.
`NODE_EXTRA_CA_CERTS` is a Node variable, and tried the same way it did
nothing to curl. Reading it as `--cacert` would replace the system's
roots where Node adds to them, so a company CA belongs in
`SSL_CERT_FILE`.

## Files

- `connector.yaml`, `microsoft.yaml`: the connector, its one preset and its
  declaration. The declaration's header says what was checked against
  Microsoft's pages and what was not.
- `microsoft-mint`: the mint, POSIX sh with curl and jq.
- `SETUP.md`: the Entra app registration, the permission choice, the
  grants and the first call.
- `test`, `testdata/`: the tests. `calls/` holds a fixture for each
  call (parameters, the request it must make, a recorded Graph answer,
  what the call keeps, and parameters it must refuse; for a file call,
  Graph's redirect and the file that ends it, and that its answer is a
  file); `render.jq`
  builds the request from the declaration; `mint/` holds the mint's
  cases and its golden stdin, curl arguments and form; `bin/` holds the
  stand-in curl and the jq that logs its arguments.

## Runtimes

- The mint wants POSIX sh, curl 7.34 or later and jq 1.6 or later on
  the PATH the yard's server has. Its 39 cases pass with the mint run
  by macOS's `/bin/sh`, dash, ksh and bash.
- The test wants jq 1.6 or later, and ruby, python3 with PyYAML, or yq
  to read `microsoft.yaml` as data. With none of them it fails and says
  so, since a skip would leave the requests unpinned. It wants no
  network and no secret, and runs in a few seconds.
- The connector is written for API 8, because `content` answers with a
  file. A yardr that reads less refuses it and says to upgrade. The test
  compares the declaration with `yardr connector check` and runs the grants
  against the yardr on PATH, so it wants one that reads API 8.

## Testing

```sh
./test
```

in this directory. For each call, `render.jq` builds from the
declaration the request yardr sends for the fixture's parameters, the
way yardr's `internal/source/call.go` builds it, and what the call keeps
of the recorded answer, and the test compares both with the fixture,
which was written from Microsoft's examples and not from the
declaration. It then compares the call names, kinds, base and mint
command with what `yardr connector check` reads of the same file, where a
file call is named `file`, as yardr names it.

For the file call, `content`, the fixture records Graph's redirect and
the file that ends it, which is no JSON, and pins the request and that
the answer is a file: `render.jq` says so only of a declaration that
names `answer.file` and no `select`. The test also reads each call's
`$select` as data and fails where one names the download link or where
it finds none to read, checks that `connector.yaml` says `api: 8` while a file
call is declared, since yardr does not make it so, and that a preset
names each file call, since the word `read` covers none.

For the mint, each of 39 cases runs the script itself under a bare
environment, with a stand-in curl that records its arguments, stdin and
environment and answers from the case. The test compares the token,
the message and the exit status; the curl arguments and the form
against `testdata/mint/request.*`; and the proxy and CA variables
against those set. For every case it looks for the secret in the
output and in every argument of curl and jq, as it is, percent-encoded,
as stdin carries it, and by its longest run of letters and digits, and
it checks that no file was written. The golden secret has an ampersand,
angle brackets, quotes, a backslash, a plus, a slash, a percent sign, a
space and non-ASCII characters in it.

For the grant, the test reads the `source grant` commands SETUP.md
teaches (step 8's, and the `--run` of its cards) and runs each as written
against the yardr on PATH, in a scratch yard of its own with the connector
applied from its directory, as step 6 says. Each must be accepted. yardr
takes `--preset` only for a connector inside its own binary, so a SETUP that
teaches it fails there, with yardr's reason. Without a yardr the test
says so and goes on.

`render.jq` follows `call.go`, and `download.go` for the file call, as
read, not a capture from a running yard, so its fidelity is the reading's.
The first live run is the check on it.

## Left out

Converting a file as it downloads (Graph's `?format=pdf`, which asks for
a wider permission and takes a source file of 2 MB at most; a later call
if a tenant's documents need it); any write to Microsoft 365; Outlook
and Teams; reading as each person (yardr's B11 is not built); delta
sync; paging; private OneDrive content in search; the national clouds,
whose login and Graph hosts differ; a certificate or federated
credential in place of the client secret. Each is a later bead, on
mckean's word.
