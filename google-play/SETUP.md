# Setting up Google Play

The pack adds Google Play to the yard as the declared source `google-play`. An agent can open an edit of an app, read its tracks, upload a bundle from a file, put it on a track as a draft release with release notes, and commit the edit. The commit saves the draft into the Play Console, where it waits until a person rolls it out. The source can roll out as well. `rollout` serves a release to everyone on a testing track. `production-rollout`, `production-halt` and `production-complete` stage, raise, resume, halt and complete a rollout on production, and they are made on the operator's call card and granted to nobody (step 6). None of these can hold a commit's changes back from Google's review either, and README.md, "What a commit does about review", says why.

**The pack was first run on 1 December 2026 against one app.** On that run, the draft calls (`open`, `tracks`, `track`, `abandon`, `upload`, `release` and `commit`) ran end to end on the internal testing track and landed a draft in the Play Console; README.md says what that run showed and what is still open (whether a commit sends along changes waiting under "Changes not yet sent for review", a first release of an app, and a commit after a rejection). None of the calls that roll out has been made against Google: the second half of step 7 is their first try.

**The yard acts as one Google account.** Every agent granted a call of this source reaches every app that account has rights on, whatever it asks for. Nobody is asked before a call is made, so the grant is the permission. The `stage` preset lets an agent put a draft on any track of those apps, production included, and commit it. Google says that with nothing in review the commit "will continue and send the new changes for publishing". No page of Google's says what that means for a draft, or whether it sends along what the Publishing overview holds under "Changes not yet sent for review". So grant `commit` only after the first commit has been made by hand and looked at (step 7). The `testing` preset adds `rollout`, which serves a release to everyone on internal, closed or open testing. Those tracks have testers, who are people, so granting it is a choice too, but it takes no other track and cannot reach production. Production is in no preset (step 6).

You need:

- an app that already has a release in the Play Console. Google's API changes an existing app only, so the first upload is made in the Console;
- gws and curl on the yard's machine, because the mint runs them, and the gws setup of `yardr docs google` (step 1). A yard without gws is told so by `yardr doctor` and the setup card, and `yardr pack install google-play` installs it;
- a yardr that reads pack API 10 or later, which is what lets a call send a bundle as its raw body.

Commands below call the pack's directory (the `google-play` directory of the yardr-packs checkout) `<pack dir>`.

1. **The API, in Google Cloud.** Only Google's console can do this one. In the Google Cloud project of the gws OAuth client (the one `gws auth setup` used), enable "Google Play Android Developer API". Open https://console.cloud.google.com/apis/library/androidpublisher.googleapis.com in that project and press Enable. With gcloud, `gcloud services enable androidpublisher.googleapis.com --project <project id>` does the same. Until it is on, Google refuses every call.

2. **The account's rights, in the Play Console.** Only the Console can do this one too. The Google account the yard mints for needs release rights on the app, unless it is the developer account's owner, which has every right. Open https://play.google.com/console, go to Users and permissions, and invite the account's address. Under App permissions pick the app and tick "Release to production, exclude devices, and use Play App Signing" for the production track, or "Release apps to testing tracks" for testing tracks. Google's help page for this is https://support.google.com/googleplay/android-developer/answer/9844686. The account signs in to the Console with the exact address you invited and accepts. Make an account for the yard and invite it for this app alone, rather than lending the yard the owner's.

3. **The login with the Play scope.** The login is the yard's whole Google access, and a new login replaces the last, as `yardr docs google` says for services. So log in with the Play scope and the scopes of every other google pack the yard uses. On the machine that signs in, a yard with no other google pack:
   ```sh
   gws auth login --scopes https://www.googleapis.com/auth/androidpublisher
   ```
   Add each pack's scopes to the same comma-separated `--scopes` value: `https://www.googleapis.com/auth/gmail.modify` for google-mail, `https://www.googleapis.com/auth/drive` for google-drive, `https://www.googleapis.com/auth/documents` and `https://www.googleapis.com/auth/presentations` for google-docs, `https://www.googleapis.com/auth/calendar` for google-calendar. A yard with all four and Play:
   ```sh
   gws auth login --scopes https://www.googleapis.com/auth/androidpublisher,https://www.googleapis.com/auth/gmail.modify,https://www.googleapis.com/auth/drive,https://www.googleapis.com/auth/documents,https://www.googleapis.com/auth/presentations,https://www.googleapis.com/auth/calendar
   ```
   Then look at what it holds:
   ```sh
   gws auth status
   ```
   `user` is the account's address, which step 2 invited and step 5 gives the yard. `scopes` must hold `https://www.googleapis.com/auth/androidpublisher`, else every call comes back 403. Export the login:
   ```sh
   gws auth export --unmasked
   ```
   The export holds a refresh token, so it goes to the yard by card, answered where the field shows dots. `yardr docs google` (step 1) says which door gives which. A crew member asks:
   ```sh
   yardr bead ask <bead> - --secret-google <the account gws auth status showed> <<'ASK'
   The yard's Google sign-in
   Sign in with gws auth login on your machine, then paste gws auth export --unmasked.
   ASK
   ```
   On a yard that runs on the machine that signs in, no card is needed: the login is read where it stands.

4. **The pack.** As the operator, in a terminal, from the yardr-packs checkout with nothing uncommitted in it. The setup card of step 5 is refused for a pack applied from a directory that has changed since. Read the plan first. It names two programs with their sha256: `google-mint`, a copy of the mint the four google packs of yardr bring, and `install-gws`, a copy of the install they bring for gws. The apply copies both into the yard and runs neither.
   ```sh
   yardr pack check <pack dir>
   ```
   ```sh
   yardr pack apply <pack dir>
   ```

5. **The setup card.** Two cards carry the apply, the grants and the account. A crew member asks the first, and the operator approves it in footplate or in `yardr chat` (`ctrl+o`), or at a terminal with `yardr bead answer <bead> <ask> --approve`. The operator asking it of themselves is refused, since the operator needs no card: step 6 has the typed commands. The preset is in the command, one of the three step 6 lists, and the first try's is `read`. The card says what the preset grants and that no account is set, and it shows the pack's login line, which lists the Play scope alone, so the card says to add the other scopes. `--account new` leaves the account to the second card. Where another google pack has the account, `--account <its source>` takes it from there instead, as `--account google-mail` does (`yardr docs google`, step 3):
   ```sh
   yardr bead ask <bead> - <<'ASK'
   Q: Set up Google Play for the yardmaster?
   C: The yardmaster reads an app's tracks and opens and drops edits. It stages no release yet.
   C: The login line below lists the Play scope alone. Log in with the scopes of every other google pack the yard uses as well, or they are lost (SETUP.md, step 3).
   R: connector setup google-play --crew yardmaster --preset read --account new
   ASK
   ```
   The second card is a secret card for the account: the address `gws auth status` showed in step 3, which the operator gives where the field shows dots, at a terminal with `yardr bead answer <bead> <ask> --secret`. It asks for no token, since the mint makes one for each call:
   ```sh
   yardr bead ask <bead> - --secret google-play <<'ASK'
   The yard's Google address
   The address gws auth status showed in SETUP.md step 3: the address alone, no token.
   ASK
   ```
   Once the address stands, another preset is the first card asked again with another `--preset`, and with `--account keep` in place of `--account new`, since yardr refuses `new` for a source that holds an account already.

6. **Who may call what.** A pack of kind source asks no grants at import. `yardr pack show google-play` prints three suggested presets:
   1. `read`: `tracks`, `track`, `open` and `abandon`. An edit is a copy of the live app that expires by itself, so opening and dropping one changes nothing anyone sees.
   2. `stage`: those, and `upload`, `release` and `commit`. These put a bundle in the edit, a draft release on a track, and save the edit into the Play Console. A person rolls the draft out there.
   3. `testing`: those, and `rollout`, which serves a release to everyone on a testing track: `internal`, `alpha` (closed) or `beta` (open). It takes no other track, so it cannot reach production.

   `yardr source grant` takes no `--preset` for a pack applied from a directory, so by hand each call is granted by name, and `read` covers every read call. The operator types them:
   ```sh
   yardr source grant google-play read --crew yardmaster
   ```
   ```sh
   yardr source grant google-play open --crew yardmaster
   ```
   ```sh
   yardr source grant google-play abandon --crew yardmaster
   ```
   Grant the three that stage a release after step 7's first try has worked, and `commit` last, after its first commit by hand has been looked at. Or ask the card of step 5 again then with `--preset stage --account keep`, which grants all three at once, `commit` included. By hand:
   ```sh
   yardr source grant google-play upload --crew yardmaster
   ```
   ```sh
   yardr source grant google-play release --crew yardmaster
   ```
   ```sh
   yardr source grant google-play commit --crew yardmaster
   ```
   `rollout` comes after the rollout tries of step 7, by asking the card of step 5 again with `--preset testing --account keep`, or by hand:
   ```sh
   yardr source grant google-play rollout --crew yardmaster
   ```
   **Production is in no preset, and nobody is granted it.** `production-rollout`, `production-halt` and `production-complete` reach real users once an edit is committed. yardr has no declaration key that makes a call card-only, so this rests on the grants: a grant of one of them to a group or a crew member hands that group or member production. They are made on the operator's call card. The yardmaster files the card with every parameter, the card shows each one, it weighs outside as every update does, and the call is made as the one who approves it, who may make any call. A card is one line of plain words, split at spaces and quoting nothing, so it carries no free text. That is why the production calls take no notes and no name, and why step 7 puts them on first, as a draft. A card for the first stage of a release:
   ```sh
   yardr bead ask <bead> "Stage version <versionCode> on production at 1%?" --run "call google-play production-rollout app=<package> edit=<edit> version=<versionCode> fraction=0.01" --context "The draft of this version, with its notes and name, is already in the edit. The call serves it to 1% of users once the edit is committed."
   ```
   A grantee who comes later gets one card:
   ```sh
   yardr bead ask <bead> "Let the reviewers read Google Play" --run "source grant google-play read --group reviewers" --context "The reviewers read an app's tracks to check a release; the card names each call it covers."
   ```
   One caller may make 60 calls of a source in an hour, 10 of them updates. A release takes four updates (`open`, `upload`, `release`, `commit`). `yardr source set google-play updates_per_hour=<n>` raises the limit. To take a grant back, run `yardr source revoke google-play read --crew yardmaster`.

7. **Try it.** As the operator, who may make any call, or in a session granted the calls. The package name is the one the Play Console shows for the app. Open an edit, read the tracks in it, and drop it:
   ```sh
   yardr call google-play open app=<package>
   ```
   ```sh
   yardr call google-play tracks app=<package> edit=<edit>
   ```
   ```sh
   yardr call google-play abandon app=<package> edit=<edit>
   ```
   `open` answers the `id` that every other call takes as `edit`, and `expiryTimeSeconds`, when Google drops it by itself. `tracks` lists every track, those with no release too, each with its releases. If those three work, the account, the API and the login are right, and nothing was changed. They stand where a check call would. The source has none, because a check is a read call with no parameter and every call of Play needs an app and an edit. `yardr source check google-play` looks at the credential and sends nothing.

   Then a whole release. Make the first one by hand, as the operator, on the internal testing track. Google's help says updates there "are not subject to reviews", with two exceptions: an app's first release, and the next submission after a rejection. If either is true of the app, a review may start whatever the track.

   Before it, open the app's Publishing overview in the Play Console and write down what stands under "Changes in review" and under "Changes not yet sent for review" (store listing updates, country targeting, app content and store settings wait there). A commit is refused while changes are in review. With none in review, Google says it "will continue and send the new changes for publishing". Whether it sends along what waits unsent, no page says. Send it or take it back in the Console first, so that nothing half done is left when the commit goes.

   The bundle is a path on the yard server's machine, at most 200 MiB. The upload can take a minute or two, and a call that sends a file has five minutes:
   ```sh
   yardr call google-play open app=<package>
   ```
   ```sh
   yardr call google-play upload app=<package> edit=<edit> bundle=/path/to/app-release.aab
   ```
   `upload` answers the bundle's `versionCode` and `sha256`. Check the sha256 against the file's own, with `shasum -a 256 /path/to/app-release.aab` or `sha256sum`. Put the version code on the internal testing track as a draft, with its notes and its name:
   ```sh
   yardr call google-play release app=<package> edit=<edit> track=internal version=<versionCode> notes="What is new." name="207 (0.1)"
   ```
   The other tracks are `production`, `beta` for open testing, `alpha` for the closed testing track of a new app, and the name of any other closed testing track. `tracks` lists the names the app has, so read them there rather than guess. The notes are in `en-US` unless `language` says another, and at most 500 characters. `name` is the draft's title in the Play Console, at most 100 characters. Google's help says it is used only in the Console and is not visible to users. Left out, Google titles the draft by the bundle's version name alone: `0.1` for a bundle whose version name is 0.1. A release made in the Console was seen titled with the version code first, `200 (0.1)`. The `207 (0.1)` above is that form for version code 207 and version name 0.1: write your bundle's own, or a title of your own. Last, save the edit into the Play Console:
   ```sh
   yardr call google-play commit app=<package> edit=<edit>
   ```
   Then look. Open the Publishing overview again, and the internal testing track. Google's Tracks page says a draft committed this way "can now be inspected and rolled out via the Google Play Console". On 1 December 2026, one live commit for one app landed the draft on internal testing beside the completed release already there and left nothing under "Changes in review" (the app's last submission stood at 30 November). What is still open from that run is whether anything waited under "Changes not yet sent for review" before the commit, so whether a commit sends such changes along, and neither a first release of an app nor a commit after a rejection was tried. One app's result is not every app's, so still make the first commit by hand and look: write down where the draft landed, whether anything now stands under "Changes in review", and whether anything that waited unsent has gone. That is why `commit` is granted only now. If a review did start, move the changes back in the Publishing overview. Then you know what a commit does for your app, and you grant `commit` knowing it. A person rolls the draft out in the Console.

   **Then roll out.** None of the calls below has been made against Google. Each try answers a question README.md lists under "Not checked", and its result goes on the bead and in README.md, "What was checked". Make them in this order, each in a new edit, as the operator or in a session granted the calls. `<versionCode>` is a build already uploaded, such as the draft above.

   1. A draft turns into a completed release on a testing track. Open an edit, roll the version code out on the internal track, read the track back, and commit:
      ```sh
      yardr call google-play rollout app=<package> edit=<edit> track=internal version=<versionCode> notes="What is new." name="207 (0.1)"
      ```
      ```sh
      yardr call google-play track app=<package> edit=<edit> track=internal
      ```
      The release should be `completed`, with its notes and its name. After the commit, look at the track in the Console.
   2. Promotion. Open a new edit and roll the same version code out on the closed testing track, with no upload, then commit. If Google does not take a version code that is already on another track, the call fails with the status Google answered, and the edit is abandoned:
      ```sh
      yardr call google-play rollout app=<package> edit=<edit> track=alpha version=<versionCode> notes="What is new."
      ```
   3. The first stage on production, only when the operator names the release for it. Each step is its own call, and the card is the operator's:
      1. Open an edit.
      2. Put the notes and the name on the release first, as a draft on production. The yardmaster makes this call, with no card, since free text cannot ride a card:
         ```sh
         yardr call google-play release app=<package> edit=<edit> track=production version=<versionCode> notes="What is new." name="207 (0.1)"
         ```
      3. The yardmaster files the card of step 6, with fraction `0.01` or `0.05`, and the operator approves it. This is the first time Google is sent `userFraction` as a string, since yardr has no decimal parameter, and what Google answers settles whether it takes one. If Google answers 400, abandon the edit and file a bead of the yardr depot for a decimal parameter type.
      4. Read the track back, and check it before anything else. The release of that version code must show its notes and its name, and neither may be empty. If either is gone or empty, abandon the edit and stop: nothing was committed. Google's pages do not say whether the release keeps its notes and name when this call sets its status, so until try 4 has passed once, this read-back is the only thing between a stage or a raise and a release with blank notes:
         ```sh
         yardr call google-play track app=<package> edit=<edit> track=production
         ```
      5. Commit:
         ```sh
         yardr call google-play commit app=<package> edit=<edit>
         ```
   4. A raise, and what it does to the notes. Both this and try 3 must end with the notes and the name still on the release:
      1. Open a new edit.
      2. The yardmaster files a card for `production-rollout` with the same `version` and a higher fraction, and the operator approves it. There is no draft this time, since the release is already there.
      3. Read the track back, as in step 4 of try 3, and check that the release still shows its notes and its name, neither of them empty. If not, abandon the edit and stop.
      4. Commit.

      Whatever the tries show, the read-back stays a numbered step of every production flow (README.md, "Rolling out"): of every stage, every raise, every resume (a card for `production-rollout` with the fraction to resume at), and of `production-halt` and `production-complete`, whose bodies leave the notes out in the same way.

8. **When it does not work.** yardr prints the status Google answered and not Google's message.
   - *a 403 on every call*: the API is off in the project (step 1), the account has no rights on the app (step 2), or the login lacks the Play scope (step 3, `gws auth status`). If `release` on `production` alone is refused, the account most likely has the testing-tracks right and not the production one.
   - *`open` is refused for one package name and not another*: the name is mistyped, or the account has no rights on that app. Check both in the Console.
   - *a call on an edit is refused after it worked*: Google drops an edit when it expires, when this account opens another for the app, when anyone commits an edit of the app, and when anyone changes the app in the Play Console. Open a new one and repeat the steps.
   - *a 400 on `commit`*: there are two likely causes, and the Publishing overview tells them apart, since yardr prints the status and not Google's message. Either changes are already in review. The pack asks Google to refuse then, and not to cancel that review (README.md, "What a commit does about review"). The edit stays valid. Wait for the review or take the changes out of it in the Console, then commit again. Or the app's last update was rejected. Vendors report that Google then refuses a commit that does not set `changesNotSentForReview`, and the pack has no call that sets it. Clear the rejection in the Console (send the fix for review there), then commit again.
   - *a 400 on `upload`*: Google refused the bundle. Most likely it holds a version code the app already has, or it is no bundle Google can read. Build it again with a higher version code.
   - *a 400 on `rollout` or on a production call*: Google refused the body, and yardr prints the status and not Google's message. The causes to look at first are the untried ones that README.md lists under "Not checked": a version code that is already on another track, `userFraction` sent as a quoted number, a status set on a release that was put in the edit as a draft. Abandon the edit and write down which call it was and what it sent.
   - *an argument is refused with its pattern*: the call was not sent. `yardr source show google-play` lists each call's arguments and their patterns. A track named with its form factor, such as `wear:production`, is allowed.
   - *the mint fails*: `google-mint` says in one line what it lacks: gws or curl on the PATH, or a gws login for the account. `yardr docs google` (step 4) has it.
   - *a call that worked stops working, or answers in another shape*: Google changed its API. README.md names what the pack was read against.

9. **Ending.** Take the grants back, then remove the source and its program. Remove the account's rights in the Play Console (Users and permissions) and, if nothing else uses it, turn the API off in the Google Cloud project. The gws login stays where gws keeps it.
   ```sh
   yardr source revoke google-play read --crew yardmaster
   ```
   ```sh
   yardr source rm google-play
   ```
