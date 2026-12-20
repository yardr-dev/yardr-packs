# Video

A line for a yard that makes short films by code with Remotion: storyboard
first, then the MP4. A brief goes in, a maker storyboards it with one still per
shot, a person lets the storyboard through, the maker renders the MP4 and its
frame contact sheet, and the person holds the MP4. Nothing lands. Nothing here
is compiled into yardr; apply it with:

```sh
yardr line apply <line dir> --depot <depot>
```

`yardr line check <line dir> --depot <depot>` shows what the import would do
first, and writes nothing. `SETUP.md` is the operator's steps.

The line adds the bead type `video` beside the flows a depot already follows.
One type follows one flow, so `video` is this line's own type and an import
leaves every other type's flow, routes and groups as they are.

## How it hangs together

```
backlog -> film
film -> pick on done | pick on storyboard | pick on question | backlog
pick -> picked | film | backlog
picked terminal
```

| stage | worked by | what happens |
|---|---|---|
| `backlog` | `backlog`, people | the bead waits until its brief names the format, exact pixel size and frame rate, length, subject, audience, material, words, fixed brand tokens, sound (or silent) and references |
| `film` | `video-makers` | round one writes `video/storyboard.md` and one headless-Chrome still per shot and leaves as `storyboard`; round two renders `video/out/<bead>.mp4` with Remotion, checks it with `ffprobe` and a frame contact sheet via `ffmpeg`, and leaves as `done` |
| `pick` | `decisions`, people | a person reads the storyboard or watches the film and moves the bead to `film` (to approve the storyboard, ask for changes, or answer a question), to `picked` to hold the film, or to `backlog`; the yard puts a moves card on the bead |
| `picked` | | the end: the bead closes and nothing lands; the person holds the MP4 on the note and its project on `yard/<bead>` under `video/` |

There is no assembly stage. The storyboard, Remotion project, MP4 and frame
sheet stay on the bead's branch `yard/<bead>` and on its notes, never landed on
the base.

## What it needs

- **An agent for `<depot>-video-makers`.** The line owns this group so it never
  rewrites another group's role. Limit is 1 at a time; raise it with
  `yardr group set <depot>-video-makers --limit 2`. Pick a kind and model that
  run shell commands and inspect PNG images.
- **The yard's people groups** `backlog` and `decisions` (reused when present),
  and a crew member named `yardmaster` (or mapped with
  `--crew yardmaster=<name>`), which hears `pick`, `attention` and `done: true`
  and keeps its existing role.
- **Machine tools (`needs`, `api: 9`):** `git`, `node`, `npm`, `ffmpeg`,
  `ffprobe`, and `chrome` (`SHOT_CHROME`, `google-chrome`,
  `google-chrome-stable`, `chromium`, `chromium-browser`, or macOS Google
  Chrome). `yardr line check`, `yardr line apply`, `yardr line needs video` and
  `yardr doctor` report missing tools. The yardmaster can offer an install card
  for the machine. It also needs network access to install Remotion from npm
  and clone `Vincentwei1021/video-shotcraft` (Apache-2.0) at its pinned commit.

**Remotion licence.** Remotion is under its own licence
(https://www.remotion.dev/license), which a company may need to buy. This line
installs Remotion per film from npm (`--ignore-scripts`) and carries none of it.

## What the import asks

On a yard that already has `backlog`, `decisions` and `yardmaster`: the agent
for `<depot>-video-makers` (`--bind video-makers=<kind>[:<model>]`), or an
existing group (`--group video-makers=<group>`). Otherwise also the members of
`backlog` and `decisions` (`--members decisions=<person>`) and the crew member
for `yardmaster` (`--crew yardmaster=<name>`).

## Files

- `line.yaml`: the `video` flow, groups, `yardmaster` hooks and `needs`.
- `flows/video/`: `backlog.md`, `film.md` and `pick.md`.
- `roles/video-maker.md`: the maker's role (plan note, commits, title, blocking
  and exit; filming rules stay in `film.md`).
- `SETUP.md`: operator steps.
- `test`: the line's tests (`sh` and `grep`).

Files not named in `line.yaml` are not installed, and neither the role nor the
stage files point at them.

## Testing

`sh .yardr/test` at the repository root checks the line and runs `video/test`.
The test needs no network and no secret and finishes in well under a second. It
pins the stage summaries, the `pick.md` moves card, `film.md`'s outcomes,
`--ignore-scripts`, pinned shot-library commit and MP4 output path, `line.yaml`'s
type, stages, `video-makers` group, `yardmaster` hooks and six `needs`, and that
no role or stage file links to uninstalled files.

## Left out

- **Migrating or re-applying an existing yard flow.** Applying this line leaves
  other flows and routes as they are.
- **Fetched sound, a music library, and publishing or upload steps.** The stage
  files refuse them.
- **Vendoring or bundling the shot library, Remotion or a template.** The stage
  clones the shot library by URL at a pinned commit and installs Remotion per
  film from npm.
- **A `dir` depot version, and a version check on `node`.** The line is `kind:
  git`, and Remotion's version is pinned in each film's lockfile.
- **An install command in the line.** Missing tools are declared in `needs`, and
  the yardmaster writes the install card for the machine at apply time.
- **The `visuals` line's own `needs`.** That is separate work from this line.
- **Landing anything on a base.** There is no assembly stage by design.
