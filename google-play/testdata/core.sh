# The core part of the google-play test, sourced by ./test: the declaration as
# the yard reads it, the mint the apply copies, the presets and the grants
# SETUP.md teaches, and each testdata/calls/*.case made through the real yardr
# against a stand-in on a loopback port (testdata/standin.py). Everything runs in
# a scratch yard under a short path (a unix socket's path is held to 100 bytes)
# with its own home and an environment of nothing but PATH: none of this
# session's YARDR_* variables lead back to a real yard. No daemon is started, so
# no agent is, and the only listener is the stand-in's, on 127.0.0.1 and a port
# the system chooses.
#
# No real login, token or network is used. The calls' token is made up for each
# run and printed by testdata/fake-mint, which the test sets as the source's own
# mint_command (the operator's wins over the pack's, as SETUP.md says): the yard
# hands a mint nothing of its environment but PATH, HOME, USER and LOGNAME, so
# google-mint itself, which trades a refresh token for an access token at
# oauth2.googleapis.com, cannot be pointed at a stand-in from here. What holds
# google-mint to what yardr ships is its sha256, pinned in testdata.
#
# ./test has set $YARDR, $here, $tmp, sha256, check, ok and cleanup (which stops
# the stand-in by its pid, stops the scratch yard's server, and removes the
# scratch yard, whatever core is by then).
core=$(mktemp -d /tmp/gplt.XXXXXX) || { core=; echo "test: core FAILED: no temp directory under /tmp for the scratch yard"; exit 1; }
mkdir -p "$core/h"
yrun() { env -i HOME="$core/h" PATH="$PATH" "$YARDR" --home "$core/y" --actor tester "$@"; }

# The token the fake mint prints: a made-up string, new for each run and no
# secret, which the stand-in takes for the one right token. It stands in the
# scratch home, where the fake mint reads it, and nowhere else.
token=TESTTOKEN-$$-$(date +%s)
printf '%s\n' "$token" >"$core/h/token"
account=yard@example.test

if ! yrun init --harness claude --operator tester >"$core/init.out" 2>&1; then
  echo "test: core FAILED: the scratch yard could not be made: $(tail -c 300 "$core/init.out")"
  fail=1
elif ! yrun pack apply "$here" --yes >"$core/apply.out" 2>&1; then
  echo "test: core FAILED: the pack did not apply from its directory: $(tail -c 300 "$core/apply.out")"
  fail=1
else
  # -- the declaration as the yard reads it, with the shipped base
  yrun source show google-play --json | jq -S .declaration >"$core/declaration.json"
  check "declaration as the yard reads it (base, credential, calls)" "$core/declaration.json" testdata/declaration.golden
  # The kinds and the methods are what keep writing apart, and the body and the
  # query what keep a cancelled review out and a rollout where it belongs: two
  # reads that GET, and nine updates, one each of POST for an edit, a bundle and a
  # commit, DELETE for an abandon, and PUT for a release, a rollout on a testing
  # track and the three calls that act on production. The release's status is the
  # string draft in the declaration's own body and no parameter takes its place,
  # and so is every other status: completed for rollout, whose track is an enum of
  # the three testing tracks and so cannot be production; inProgress, halted and
  # completed for the production-* calls, whose path names production itself and
  # which have no track, notes, language or name parameter (a call card is one line
  # of plain words, and carries no free text). userFraction is in the body of
  # production-rollout alone, and only from the enum of six steps. The commit's
  # one query is fixed and no parameter names it; none sends
  # changesNotSentForReview, which Google takes only from an app whose last update
  # was rejected (README.md); and no path goes to anything but an edit, its
  # tracks, its bundles or its commit. Every call keeps Google's message and
  # status word from a refusal, the calls no case has refused too.
  jq -e '.base == "https://androidpublisher.googleapis.com" and (has("idempotency") | not)
         and ([.calls[] | .name] == ["open", "tracks", "track", "upload", "release", "rollout", "production-rollout", "production-halt", "production-complete", "commit", "abandon"])
         and ([.calls[] | select(.kind == "read") | .name] == ["tracks", "track"])
         and ([.calls[] | .answer.errors] | all(. == ["error.message", "error.status"]))
         and ([.calls[] | select(.kind == "read") | .request.method] | all(. == "GET"))
         and ([.calls[] | select(.kind == "update") | .name] == ["open", "upload", "release", "rollout", "production-rollout", "production-halt", "production-complete", "commit", "abandon"])
         and ([.calls[] | select(.kind == "update") | .request | .method + " " + .path] ==
              ["POST /androidpublisher/v3/applications/{app}/edits",
               "POST /upload/androidpublisher/v3/applications/{app}/edits/{edit}/bundles",
               "PUT /androidpublisher/v3/applications/{app}/edits/{edit}/tracks/{track}",
               "PUT /androidpublisher/v3/applications/{app}/edits/{edit}/tracks/{track}",
               "PUT /androidpublisher/v3/applications/{app}/edits/{edit}/tracks/production",
               "PUT /androidpublisher/v3/applications/{app}/edits/{edit}/tracks/production",
               "PUT /androidpublisher/v3/applications/{app}/edits/{edit}/tracks/production",
               "POST /androidpublisher/v3/applications/{app}/edits/{edit}:commit",
               "DELETE /androidpublisher/v3/applications/{app}/edits/{edit}"])
         and ([.calls[] | .request.path] | all(test("^(/upload)?/androidpublisher/v3/applications/\\{app\\}/edits(/\\{edit\\}(:commit|/tracks(/(\\{track\\}|production))?|/bundles)?)?$")))
         and ([.calls[] | select(.name == "release") | .request.body] == [{"track": "{track}", "releases": [{"name": "{name}", "versionCodes": ["{version}"], "status": "draft", "releaseNotes": [{"language": "{language}", "text": "{notes}"}]}]}])
         and ([.calls[] | select(.name == "release") | .params[] | .name] == ["app", "edit", "track", "version", "language", "notes", "name"])
         and ([.calls[] | select(.name == "rollout") | .request.body] == [{"track": "{track}", "releases": [{"name": "{name}", "versionCodes": ["{version}"], "status": "completed", "releaseNotes": [{"language": "{language}", "text": "{notes}"}]}]}])
         and ([.calls[] | select(.name == "rollout") | .params[] | .name] == ["app", "edit", "track", "version", "language", "notes", "name"])
         and ([.calls[] | select(.name == "rollout") | .params[] | select(.name == "track") | .type + " " + (.values | join(","))] == ["enum internal,alpha,beta"])
         and ([.calls[] | select(.name | startswith("production-")) | .name] == ["production-rollout", "production-halt", "production-complete"])
         and ([.calls[] | select(.name | startswith("production-")) | .request.path] | all(. == "/androidpublisher/v3/applications/{app}/edits/{edit}/tracks/production"))
         and ([.calls[] | select(.name | startswith("production-")) | .request.body.track] | all(. == "production"))
         and ([.calls[] | select(.name | startswith("production-")) | .params[] | .name | IN("track", "notes", "language", "name")] | any | not)
         and ([.calls[] | select(.name == "production-rollout") | .request.body.releases] == [[{"versionCodes": ["{version}"], "status": "inProgress", "userFraction": "{fraction}"}]])
         and ([.calls[] | select(.name == "production-rollout") | .params[] | .name] == ["app", "edit", "version", "fraction"])
         and ([.calls[] | select(.name == "production-halt") | .request.body.releases] == [[{"versionCodes": ["{version}"], "status": "halted"}]])
         and ([.calls[] | select(.name == "production-halt") | .params[] | .name] == ["app", "edit", "version"])
         and ([.calls[] | select(.name == "production-complete") | .request.body.releases] == [[{"versionCodes": ["{version}"], "status": "completed"}]])
         and ([.calls[] | select(.name == "production-complete") | .params[] | .name] == ["app", "edit", "version"])
         and ([.calls[] | select(.name == "production-rollout") | .params[] | select(.name == "fraction") | .type + " " + (.values | join(","))] == ["enum 0.01,0.02,0.05,0.1,0.2,0.5"])
         and ([.calls[] | select(.name == "commit") | .request.query] == [[{"key": "changesInReviewBehavior", "value": "ERROR_IF_IN_REVIEW"}]])
         and ([.calls[] | .request.query // [] | .[] | .key] | index("changesNotSentForReview") == null)
         and ([.calls[] | select(.name == "commit") | .params[] | .name] == ["app", "edit"])
         and ([.calls[] | select(.name == "upload") | .request.body, .request.query] == ["{bundle}", [{"key": "uploadType", "value": "media"}]])
         and ([.calls[] | select(.name == "upload") | .params[] | select(.name == "bundle") | .type + " " + (.max | tostring)] == ["file 209715200"])
         and ([.calls[] | .params[] | select(.name == "app") | .pattern] | all(. == "^[a-zA-Z][a-zA-Z0-9_]*(\\.[a-zA-Z][a-zA-Z0-9_]*)+$"))
         and ([.calls[] | select(.name != "open") | .params[] | select(.name == "edit") | .pattern] | all(. == "^[0-9A-Za-z_-]{1,64}$"))
         and .credential.env == "GOOGLE_TOKEN" and .credential.header == "Authorization: Bearer {credential}"
         and .credential.mint_command == ["google-mint"] and .credential.mint_scopes == ["https://www.googleapis.com/auth/androidpublisher"]
         and .credential.mint == ["GOOGLE_ACCOUNT"] and .credential.not_secret == ["GOOGLE_ACCOUNT"] and .credential.bound == ["GOOGLE_ACCOUNT"]
         and (.credential.login.run | length) == 1 and (.credential.login.run[0] | test("^gws auth login --scopes https://www.googleapis.com/auth/androidpublisher$"))
         and (.credential.login.paste | startswith("nothing to paste: run this on the yard"))
         and (.credential.login.paste | endswith("and the mint reads the login there"))
         and .needs == [{"program": "gws", "env": "GWS_BIN", "install": ["install-gws"]}]' "$core/declaration.json" >/dev/null
  ok "the declaration is Google Play's base with eleven calls (two GET reads; POST an edit, POST a bundle, PUT a release, PUT a rollout, three PUTs to production, POST a commit, DELETE an edit), every path an edit's, a release's status is the fixed draft with no status parameter, rollout's is the fixed completed on an enum of the three testing tracks, the production calls' path names production and none has a track, notes, language or name parameter, userFraction stands in production-rollout alone and takes one of six steps, a commit's one query is fixed with no parameter for it and no call sends changesNotSentForReview, a bundle is the file alone as the body, the credential is a Bearer token minted by google-mint for the androidpublisher scope, it needs gws, installed by install-gws, and every call keeps error.message and error.status of a refusal" $?

  # The call's body being one file alone is API 10's, so the pack says so: a
  # yardr that reads less is told to upgrade, and not left to misread upload.
  grep -q '^api: 10$' connector.yaml
  ok "connector.yaml says api: 10, the number that added a call's body being one file" $?

  # -- the mint. A pack carries the program beside its declaration, and applying
  # it copies those bytes: the copy under the yard's sources is the pinned
  # google-mint, mode 0700, and the plan and source show give its sha256, which
  # is what the apply card puts before the operator.
  copy=$core/y/sources/google-play/google-mint
  [ -f "$copy" ] && [ "$(sha256 "$copy")" = "$pinned" ] && [ "$(mode "$copy")" = 700 ]
  ok "applying the pack copies google-mint, mode 0700, as pinned" $?
  yrun source show google-play >"$core/show.out" 2>&1
  grep -qF "mint: google-mint, the declaration's own (credential.mint_command): file $copy sha256 $pinned" "$core/show.out"
  ok "source show names google-mint as the declaration's own mint, with the pinned sha256" $?
  grep -qF "command credential.mint_command: google-mint, sha256 $pinned" "$core/apply.out" || yrun pack check "$here" 2>&1 | grep -qF "command credential.mint_command: google-mint, sha256 $pinned"
  ok "the plan the operator approves names google-mint with the pinned sha256" $?

  # -- the presets, as pack show prints them
  yrun pack show google-play >"$core/packshow.out" 2>&1
  grep -q '1\. read: ' "$core/packshow.out" && grep -q '2\. stage: ' "$core/packshow.out" && grep -q '3\. testing: ' "$core/packshow.out" &&
    awk '/1\. read: /{ r = 1; next } /2\. stage: /{ r = 2; next } /3\. testing: /{ r = 3; next }
         r == 1 && /google-play:/ { read = $0 } r == 2 && /google-play:/ { stage = $0 } r == 3 && /google-play:/ { testing = $0 }
         END { exit !(read ~ /google-play: tracks, track, open, abandon$/ && stage ~ /google-play: tracks, track, open, abandon, upload, release, commit$/ && testing ~ /google-play: tracks, track, open, abandon, upload, release, rollout, commit$/) }' "$core/packshow.out"
  ok "pack show prints the three presets, read granting tracks, track, open and abandon, stage granting those and upload, release and commit, testing granting stage's calls and rollout" $?
  # Production is in no preset. The lines of grants are all the presets grant:
  # three of them, and none names a production-* call. The count is held so that
  # a change in how pack show prints them cannot leave nothing to look at.
  awk '/^presets of connector/ { p = 1 } p && /^ +google-play: / { print }' "$core/packshow.out" >"$core/presetgrants"
  [ "$(grep -c . "$core/presetgrants")" = 3 ] && ! grep -q 'production' "$core/presetgrants"
  ok "no preset names a production-* call" $? "$(head -c 400 "$core/presetgrants")"

  # -- SETUP.md says what to enable, whose rights, which login, and what to try
  grep -q 'Google Play Android Developer API' SETUP.md && grep -q 'play.google.com/console' SETUP.md && grep -q 'Users and permissions' SETUP.md \
    && grep -q 'https://www.googleapis.com/auth/androidpublisher' SETUP.md && grep -q -- '--scopes' SETUP.md && grep -q "as the user whose home the yard server runs under" SETUP.md && ! grep -q -e 'secret-google' -e 'export --unmasked' -e 'sign-in card' SETUP.md \
    && grep -q 'connector setup google-play' SETUP.md && grep -q 'yardr connector apply <connector dir>' SETUP.md \
    && grep -q 'yardr call google-play open app=<package>' SETUP.md && grep -q 'yardr call google-play tracks app=<package> edit=<edit>' SETUP.md && grep -q 'yardr call google-play abandon app=<package> edit=<edit>' SETUP.md
  ok "SETUP.md names the API to enable, the Play Console permission, the local login with the androidpublisher scope and --scopes, the setup card, the apply, and the first try: open, tracks, abandon" $?
  # What a commit of a draft does about review is not known (README.md), so SETUP.md
  # has the first one made by hand on the internal testing track with the
  # Publishing overview looked at before and after, and commit granted only then.
  # Both docs carry Google's own sentence on the query the commit sends, that with
  # nothing in review it "will continue and send the new changes for publishing":
  # the pack cannot keep a commit from sending, and the operator is told so.
  grep -q 'yardr call google-play release app=<package> edit=<edit> track=internal ' SETUP.md && grep -q 'Publishing overview' SETUP.md \
    && grep -q 'grant `commit` only after the first commit' SETUP.md && grep -q 'Make the first one by hand' SETUP.md \
    && grep -q 'will continue and send the new changes for publishing' SETUP.md && grep -q 'will continue and send the new changes for publishing' README.md
  ok "SETUP.md has the first commit made by hand on the internal testing track (track=internal) with the Publishing overview looked at, and commit granted only after it, and SETUP.md and README.md say Google's words on what the commit sends" $?
  # That release line names the release too, as the Console would title it, so
  # that the operator sees `name` where the first release is made.
  grep -q '^   yardr call google-play release app=<package> edit=<edit> track=internal version=<versionCode> notes="What is new." name="207 (0.1)"$' SETUP.md
  ok "SETUP.md's release line, step 7, gives name=\"207 (0.1)\" beside the notes" $?
  # The tries of the calls that roll out are written out as commands, and the
  # production flow is taught as it must be made. The notes and the name go on a
  # draft first, since no card can carry free text; the card is the operator's;
  # the track is read back before the commit; and SETUP.md says plainly that
  # Google's pages do not say whether the notes survive. A production call is
  # taught as a card and never as a typed call: no grant of one is taught
  # either, and the grants check below holds that.
  grep -q '^      yardr call google-play rollout app=<package> edit=<edit> track=internal version=<versionCode> notes="What is new." name="207 (0.1)"$' SETUP.md \
    && grep -q '^      yardr call google-play rollout app=<package> edit=<edit> track=alpha version=<versionCode> notes="What is new."$' SETUP.md \
    && grep -q 'yardr call google-play release app=<package> edit=<edit> track=production version=<versionCode> notes=' SETUP.md \
    && grep -q -e '--run "call google-play production-rollout app=<package> edit=<edit> version=<versionCode> fraction=0.01"' SETUP.md \
    && grep -q 'yardr call google-play track app=<package> edit=<edit> track=production' SETUP.md \
    && grep -q 'Google.s pages do not say whether the release keeps its notes and name' SETUP.md \
    && grep -q 'this read-back is the only thing between a stage or a raise and a release with blank notes' SETUP.md \
    && grep -q 'yardr source grant google-play rollout --crew yardmaster' SETUP.md \
    && ! grep -q 'yardr call google-play production-' SETUP.md
  ok "SETUP.md has the tries of rollout (internal, then alpha with no upload), the draft on production that carries the notes and name, the card of production-rollout, the read-back of the track before the commit and Google's silence on whether the notes survive, the typed grant of rollout, and no production call typed as a call" $?
  # README.md lists the four calls in its table, gives the flows in order with the
  # read-back as a step of the production ones, says in one paragraph how
  # production stays the operator's, and says what hand try 4 settles. It teaches
  # no production call as a typed call either.
  readme=0
  for c in rollout production-rollout production-halt production-complete; do
    grep -q "^| \`$c\` | update |" README.md || readme=1
  done
  grep -q '^## Rolling out$' README.md && grep -q "^### How production stays the operator's$" README.md \
    && grep -q '3\. `production-rollout` with `fraction` `0.01` or `0.05`, on the operator.s call card' README.md \
    && grep -q '4\. `track` on `production`, to read it back' README.md \
    && grep -q 'The read-back is a step, not advice' README.md \
    && grep -q 'the read-back is the only thing between a stage or a raise and a release with blank notes' README.md \
    && grep -q 'granting a `production-\*` call to a group or a crew member hands that group or member production' README.md \
    && grep -q 'yardr has no declaration key that makes a call card-only' README.md \
    && grep -q 'A card carries no free text' README.md \
    && ! grep -q 'yardr call google-play production-' README.md || readme=1
  ok "README.md lists rollout and the three production calls, has the flows in order with the read-back before the commit as a step, says how production stays the operator's and that a card carries no free text, and teaches no production call as a typed call" $readme

  # -- the grants SETUP.md teaches, run as written. They are read out of
  # SETUP.md and not copied here: a copy would pass whatever SETUP teaches, and
  # --preset is refused for a pack applied from a directory. The card of
  # SETUP.md grants the group reviewers, which a fresh yard has none of.
  grep -o 'source grant [^`"]*' SETUP.md >"$core/grants"
  if [ ! -s "$core/grants" ]; then
    echo "test: grant FAILED: SETUP.md teaches no source grant command"
    fail=1
  elif ! yrun group add reviewers --runner manual >"$core/out" 2>&1; then
    echo "test: grant FAILED: the group of the card could not be made: $(tail -c 300 "$core/out")"
    fail=1
  else
    while IFS= read -r cmd; do
      # A grant is plain words, so $cmd is split on purpose. Its stdin is
      # /dev/null so that it cannot read the rest of the list.
      # shellcheck disable=SC2086
      if yrun $cmd </dev/null >"$core/out" 2>&1; then
        echo "test: grant ok (yardr $cmd)"
      else
        echo "test: grant FAILED: yardr refused 'yardr $cmd', which SETUP.md teaches: $(tail -c 300 "$core/out")"
        fail=1
      fi
    done <"$core/grants"
    # What those grants gave: read as the word for the read calls, and every
    # update by its name; the three that only stage are the stage preset's, and
    # rollout the testing preset's. The list of what may be granted is closed, so
    # a production-* call is refused by it: SETUP.md teaches no grant of one.
    yrun source grants --json >"$core/grants.json" 2>&1
    jq -e 'length > 0
           and ([.[] | .kinds | to_entries[]] | all((.key == "read" and .value == "read") or (.key | IN("open", "abandon", "upload", "release", "rollout", "commit")) and .value == "update"))
           and ([.[] | .kinds | has("read")] | any) and ([.[] | .kinds | has("open")] | any) and ([.[] | .kinds | has("abandon")] | any)
           and ([.[] | .kinds | has("upload")] | any) and ([.[] | .kinds | has("release")] | any) and ([.[] | .kinds | has("rollout")] | any) and ([.[] | .kinds | has("commit")] | any)' "$core/grants.json" >/dev/null
    ok "SETUP.md's grants give read as read and open, abandon, upload, release, rollout and commit as updates, nothing else, so no production-* call" $? "$(head -c 300 "$core/grants.json")"
  fi

  # -- the setup card SETUP.md teaches, asked as written. The ask is read out of
  # SETUP.md and not copied here: a copy would pass whatever SETUP teaches, and
  # an ask yardr no longer took stayed in the setup steps of every pack for want
  # of this (yardr-packs-qbnm). A card is held to a commit of the directory the
  # pack was applied from, so the pack is applied again from a copy in a
  # repository of its own, which nothing in the worktree can move. The
  # yardmaster asks it: the operator is refused a card it needs none of.
  card=$core/card
  git_card() { env -i HOME="$core/h" PATH="$PATH" git -C "$card" -c user.name=scratch -c user.email=scratch@localhost "$@"; }
  mkdir -p "$card" && cp -R "$here" "$card/google-play" \
    && git_card init -q -b main && git_card add -A && git_card commit -q -m pack \
    && yrun pack apply "$card/google-play" --yes >"$core/out" 2>&1 \
    && bead=$(yrun bead create "the setup card of SETUP.md" --json | jq -r .id) \
    && awk '/^ *yardr bead ask <bead> - <<.ASK.$/ { on = 1; next } /^ *ASK$/ { on = 0 } on { sub(/^ +/, ""); print }' SETUP.md >"$core/ask" \
    && [ -s "$core/ask" ] \
    && env -i HOME="$core/h" PATH="$PATH" "$YARDR" --home "$core/y" --actor yardmaster bead ask "$bead" - <"$core/ask" >"$core/out" 2>&1 \
    && grep -q 'to approve, yardr connector setup google-play ' "$core/out"
  ok "the setup card SETUP.md teaches is taken when the yardmaster asks it as written" $? "$(tail -c 300 "$core/out")"

  # -- the calls, through the real yardr against the stand-in. The operator's
  # copy is the declaration with its base replaced: the real one is https and
  # Google's. The paths stay Google's own, so that the requests the stand-in sees
  # are shaped as the service's.
  mkdir -p "$core/mine"
  # The files the declaration names stand beside it: the mint, and the install
  # its needs names for gws.
  cp "$here/google-mint" "$here/install-gws" "$core/mine/"
  # The bundle over the call's 200 MiB, which yardr refuses before anything is
  # sent: a sparse file, so that the test writes nothing of it.
  dd if=/dev/null of="$core/big.aab" bs=1 count=0 seek=209715201 2>/dev/null
  : >"$core/requests"
  printf '{}\n' >"$core/answer.json"
  python3 -I testdata/standin.py "$core/port" "$core/requests" "$core/answer.json" "$core/h/token" 2>"$core/standin.err" &
  standin_pid=$!
  i=0
  while [ ! -s "$core/port" ] && [ "$i" -lt 200 ]; do sleep 0.05; i=$((i + 1)); done
  if [ ! -s "$core/port" ]; then
    echo "test: core FAILED: the stand-in did not listen: $(cat "$core/standin.err")"
    fail=1
  else
    site=http://127.0.0.1:$(cat "$core/port")
    sed "s|^base: .*|base: $site|" "$here/google-play.yaml" >"$core/mine/google-play.yaml"
    # The account is given as SETUP.md gives it: yardr source key, with the name
    # on its standard input, which the server writes into the source's env file.
    # It is an address, no secret. The token is minted by the test's own command.
    yrun source add "$core/mine/google-play.yaml" >"$core/add.out" 2>&1 \
      && printf 'GOOGLE_ACCOUNT=%s\n' "$account" | yrun source key google-play >>"$core/add.out" 2>&1 \
      && yrun source set google-play mint_command="$here/testdata/fake-mint" >>"$core/add.out" 2>&1 \
      && yrun source set google-play calls_per_hour=1000 >>"$core/add.out" 2>&1 \
      && yrun source set google-play updates_per_hour=1000 >>"$core/add.out" 2>&1
    ok "the operator's copy is added, the account given by source key and the test's own mint set" $? "$(tail -c 300 "$core/add.out")"

    # -- the file names no check call (SETUP.md says why: a check is a read call
    # without a parameter, and every call of Play needs an app and an edit), so
    # source check looks at the credential and sends nothing.
    : >"$core/requests"
    yrun source check google-play >"$core/check.out" 2>&1
    rc=$?
    [ "$rc" = 0 ] && grep -q 'names no check call' "$core/check.out" && [ ! -s "$core/requests" ]
    ok "source check sends nothing, since the file names no check call" $? "exit $rc: $(tail -c 300 "$core/check.out")"

    # A case file is sections, each opened by a line "=== name": args (the
    # call and its parameters, one word to a line; key=@testfile:<name> stands
    # for the fixture under testdata/, key=@tmpfile:<name> for the file the test
    # made under its scratch directory), answer (the stand-in's body; a line
    # "@name" stands for testdata/answers/name.json) and status (its HTTP
    # status, 200 if left out).
    for c in testdata/calls/*.case; do
      n=$(basename "$c" .case)
      d="$core/case_$n"
      mkdir "$d"
      awk -v dir="$d" '/^=== /{ name = substr($0, 5); f = dir "/" name; printf "" > f; next } { print >> f }' "$c"
      if [ -e "$d/answer" ]; then
        first=$(head -n 1 "$d/answer")
        case $first in
          @*) cp "testdata/answers/${first#@}.json" "$core/answer.json" ;;
          *) cp "$d/answer" "$core/answer.json" ;;
        esac
      else
        printf '{}\n' >"$core/answer.json"
      fi
      rm -f "$core/answer.json.status"
      [ ! -e "$d/status" ] || cp "$d/status" "$core/answer.json.status"
      : >"$core/requests"
      set --
      while IFS= read -r word; do
        case $word in
          *=@testfile:*) word="${word%%=@testfile:*}=$here/testdata/${word#*=@testfile:}" ;;
          *=@tmpfile:*) word="${word%%=@tmpfile:*}=$core/${word#*=@tmpfile:}" ;;
        esac
        set -- "$@" "$word"
      done <"$d/args"
      yrun call google-play "$@" --json >"$d/stdout" 2>"$d/stderr"
      status=$?
      {
        echo "--- requests"
        cat "$core/requests"
        echo "--- status"
        echo "$status"
        echo "--- stdout"
        if [ -s "$d/stdout" ]; then jq -S . "$d/stdout" 2>/dev/null || cat "$d/stdout"; fi
        echo "--- stderr"
        cat "$d/stderr"
      } | sed "s|$core|SANDBOX|g" >"$d/golden"
      check "call $n" "$d/golden" "testdata/calls/$n.golden"
    done
    rm -f "$core/answer.json.status"

    # Of all the requests the cases made: each is one of Google's documented
    # addresses for an edit, its tracks, its bundles or its commit, and no other
    # method or address. The address does not say what a PUT does, though: its body
    # does, and the check on the PUTs below holds that.
    cat "$core"/case_*/golden >"$core/all.golden"
    grep -c '^GET ' "$core/all.golden" >/dev/null
    ok "the cases made reads" $?
    ! grep -E '^[A-Z]+ ' "$core/all.golden" | grep -vE '^(POST /androidpublisher/v3/applications/com\.example\.app/edits|GET /androidpublisher/v3/applications/com\.example\.app/edits/[0-9A-Za-z_-]+/tracks(/[A-Za-z0-9_:%-]+)?|POST /upload/androidpublisher/v3/applications/com\.example\.app/edits/[0-9A-Za-z_-]+/bundles\?uploadType=media|PUT /androidpublisher/v3/applications/com\.example\.app/edits/[0-9A-Za-z_-]+/tracks/[A-Za-z0-9_:%-]+|POST /androidpublisher/v3/applications/com\.example\.app/edits/[0-9A-Za-z_-]+:commit\?[A-Za-z=&_]+|DELETE /androidpublisher/v3/applications/com\.example\.app/edits/[0-9A-Za-z_-]+)$' | grep -q .
    ok "every request is an open, a read of the tracks, an upload of a bundle, a PUT of a track, a commit or a DELETE of an edit, at the documented address" $?
    # Every PUT is one release on the track its path names, and what the release
    # may hold depends on its status and on that track. The test's own cases
    # include a notes value and a name that look like JSON and a status argument,
    # and none may change it. put_ok is the table, one line per way a release may
    # be put:
    #   - draft, on any track, with its notes, and a name where the call gave one;
    #   - completed on a testing track (rollout), with the same keys;
    #   - completed on production (production-complete): its version codes and its
    #     status and nothing else;
    #   - inProgress on production (production-rollout): its version codes, its
    #     status and one of the six steps as userFraction, a string, and nothing
    #     else;
    #   - halted on production (production-halt): its version codes and its status.
    # A userFraction stands nowhere else, so none is ever sent to a testing track,
    # which no page read says Google takes. A note has a language and a text that
    # is not empty: a note with a language alone, which a body that leaves a text
    # out would send, is refused. The path's last segment is taken from the request
    # line, so that a body whose track is not the path's is refused too.
    put_ok='def steps: ["0.01", "0.02", "0.05", "0.1", "0.2", "0.5"];
            def only($allowed): (keys - $allowed) == [];
            def put_ok:
              .path as $p | .body as $b | $b.releases[0] as $r
              | ($b | keys) == ["releases", "track"] and $b.track == $p and ($b.releases | length) == 1
                and ([$r.releaseNotes[]? | keys == ["language", "text"] and (.text | length) > 0] | all)
                and (($r.status == "draft" and ($r | only(["name", "releaseNotes", "status", "versionCodes"])) and ($r | has("releaseNotes")))
                  or ($r.status == "completed" and ($p | IN("internal", "alpha", "beta")) and ($r | only(["name", "releaseNotes", "status", "versionCodes"])) and ($r | has("releaseNotes")))
                  or ($r.status == "completed" and $p == "production" and ($r | keys) == ["status", "versionCodes"])
                  or ($r.status == "inProgress" and $p == "production" and ($r.userFraction | IN(steps[])) and ($r | keys) == ["status", "userFraction", "versionCodes"])
                  or ($r.status == "halted" and $p == "production" and ($r | keys) == ["status", "versionCodes"]));'
    awk '/^[A-Z]+ \//{ m = $1; n = split($2, seg, "/"); last = seg[n] } m == "PUT" && /^  body: /{ sub(/^  body: /, ""); print "{\"path\":\"" last "\",\"body\":" $0 "}" }' "$core/all.golden" >"$core/puts"
    puts_n=$(grep -c . "$core/puts")
    [ "$puts_n" -gt 1 ] && jq -s -e "$put_ok"' all(.[]; put_ok)
        and ([.[] | .body.releases[0].status] | unique) == ["completed", "draft", "halted", "inProgress"]
        and ([.[] | .body.releases[0] | has("name")] | any) and ([.[] | .body.releases[0] | has("name") | not] | any)' "$core/puts" >/dev/null
    ok "every PUT ($puts_n) is one release put as the table of the pack allows: a draft on any track, completed on a testing track or on production, inProgress with one of six steps or halted on production alone, no userFraction anywhere else, no note without a text, the body's track the path's; each status was made, and a name was sent in some and left out of others" $?
    # The check has to be able to fail, which the one before it could not: its
    # $? came after a command substitution, so it was the substitution's. So it is
    # shown a good PUT, which it takes, and four that no call here may send, which
    # it refuses: a userFraction on a testing track, a note with a language and no
    # text, a fraction that is none of the six steps, and a body whose track is not
    # the path's.
    good='{"path":"alpha","body":{"track":"alpha","releases":[{"releaseNotes":[{"language":"en-US","text":"x"}],"status":"completed","versionCodes":["43"]}]}}'
    bad1='{"path":"alpha","body":{"track":"alpha","releases":[{"releaseNotes":[{"language":"en-US","text":"x"}],"status":"completed","userFraction":"0.1","versionCodes":["43"]}]}}'
    bad2='{"path":"production","body":{"track":"production","releases":[{"releaseNotes":[{"language":"en-US"}],"status":"draft","versionCodes":["43"]}]}}'
    bad3='{"path":"production","body":{"track":"production","releases":[{"status":"inProgress","userFraction":"0.3","versionCodes":["43"]}]}}'
    bad4='{"path":"beta","body":{"track":"production","releases":[{"releaseNotes":[{"language":"en-US","text":"x"}],"status":"draft","versionCodes":["43"]}]}}'
    shown=0
    printf '%s\n' "$good" | jq -s -e "$put_ok"' all(.[]; put_ok)' >/dev/null 2>&1 || shown=1
    for bad in "$bad1" "$bad2" "$bad3" "$bad4"; do
      if printf '%s\n' "$bad" | jq -s -e "$put_ok"' all(.[]; put_ok)' >/dev/null 2>&1; then shown=1; fi
    done
    ok "the check on the PUTs takes a good PUT and refuses a userFraction on a testing track, a note with no text, a fraction that is no step and a body whose track is not the path's" $shown
    # Where a PUT went, by the case that made it. The rollout cases went to testing
    # tracks and none to production, and production was reached by a case of
    # release (a draft) or of a production-* call alone. The count of PUTs the
    # rollout cases made is held, so that a glob that matches nothing cannot pass.
    [ "$(cat "$core"/case_rollout*/golden | grep -c '^PUT ')" -ge 3 ] \
      && ! grep -l '^PUT .*/tracks/production$' "$core"/case_rollout*/golden | grep -q . \
      && ! grep -l '^PUT .*/tracks/production$' "$core"/case_*/golden | sed 's|.*/case_||; s|/golden$||' | grep -vE '^(release|production-)' | grep -q .
    ok "no rollout case reached production, and production was reached by release (a draft) and the production-* calls alone" $?
    # Every commit asks the one query and no other, whatever else the cases tried:
    # a commit left without it would cancel a review in progress.
    commits=$(grep -c '^POST .*:commit' "$core/all.golden")
    [ "$commits" -gt 0 ] && [ "$(grep -c '^POST .*:commit?changesInReviewBehavior=ERROR_IF_IN_REVIEW$' "$core/all.golden")" = "$commits" ]
    ok "every commit ($commits) asks changesInReviewBehavior=ERROR_IF_IN_REVIEW and no other query" $?
    # And no request of any call carries changesNotSentForReview. Google takes it
    # only from an app whose last update was rejected and refuses it from any
    # other with a 400, so a commit that always sent it would stage nothing for an
    # app in good standing (README.md). Only the request lines are looked at: a
    # case that names the flag as an argument shows it in its refusal.
    ! grep -E '^[A-Z]+ /' "$core/all.golden" | grep -q 'changesNotSentForReview'
    ok "no request of any case carries changesNotSentForReview" $?
    ! grep -E '^  (accept|content-type|user-agent): ' "$core/all.golden" | grep -vE '^  (accept: application/json|content-type: (application/json|application/octet-stream)|user-agent: yardr)$' | grep -q .
    ok "every request asked for JSON, sent JSON or a raw bundle where it had a body, and named yardr as its User-Agent" $?
    ! grep -q 'auth: WRONG\|auth: missing' "$core/all.golden"
    ok "every request carried the minted token as a Bearer" $?
    # The upload is the file's bytes as they stand: the one bundle the cases
    # send is 1028 bytes, and the stand-in's digests of what arrived are the
    # file's own, which it answered, so the answer's sha256 is held to the file.
    want=$(sha256 testdata/app.aab)
    grep -q "^  body: raw size=1028 sha256=$want\$" "$core/case_upload/golden" && grep -q '^  content-type: application/octet-stream$' "$core/case_upload/golden" \
      && jq -e --arg want "$want" '.versionCode == 43 and .sha256 == $want' "$core/case_upload/stdout" >/dev/null
    ok "the upload is the bundle's own bytes as application/octet-stream, and the sha256 Google answers is the file's" $?

    # -- what the calls handed the mint: the account, and a scope, which for
    # this credential is the empty string (google-mint needs the key, and ignores
    # its value: Google's token narrows by the gws grant, not by call). The yard
    # keeps a minted token in memory by credential and scope, so the mint runs
    # once and not for each call.
    [ -s "$core/h/mint.in" ] && jq -s -e --arg a "$account" 'all(.[]; .inputs == {"GOOGLE_ACCOUNT": $a} and (.scope | type) == "string")' "$core/h/mint.in" >/dev/null
    ok "the mint was handed the account alone, an address, and the scope key google-mint reads each time" $? "$(head -c 300 "$core/h/mint.in")"

    # -- the token is in no file of the yard, and in no output
    kill "$standin_pid" 2>/dev/null
    standin_pid=
    leaks=$(grep -rlF -e "$token" "$core/y" 2>/dev/null)
    [ -z "$leaks" ]
    ok "the token is in no file of the yard" $? "found in: $leaks"
    ! grep -qF -e "$token" "$core/add.out" "$core/all.golden" "$core"/case_*/stdout "$core"/case_*/stderr
    ok "the token is in no output of the yard's commands" $?
  fi
fi
[ -z "${standin_pid:-}" ] || { kill "$standin_pid" 2>/dev/null; standin_pid=; }
