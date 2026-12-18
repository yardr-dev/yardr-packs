# Setting up the video line

The line adds the bead type `video` to a git depot. A brief goes in, a maker
storyboards it with stills, a person lets the storyboard through, the maker
films it with Remotion and checks its frames, and the person holds the MP4.
Nothing lands.

Replace `<depot>` with your depot's name and `<line dir>` with the path to this
`video` directory.

1. **Check what the import would do.** Writes nothing, and shows the flow, the
   group `<depot>-video-makers`, the `yardmaster` subscriptions and the six
   `needs`:
   ```sh
   yardr line check <line dir> --depot <depot>
   ```
2. **Import the line.** Pick an agent kind and model that run shell commands
   and read PNG images, with the permission arguments your builders use:
   ```sh
   yardr line apply <line dir> --depot <depot>
   ```
   Or answer non-interactively:
   ```sh
   yardr line apply <line dir> --depot <depot> --yes --bind video-makers=<kind>[:<model>]
   ```
   Where the yard does not yet have `backlog`, `decisions` or `yardmaster`, add
   `--members backlog= --members decisions=<person>` or
   `--crew yardmaster=<name>`.
3. **Check the machine's tools.** Reports each tool (`git`, `node`, `npm`,
   `ffmpeg`, `ffprobe`, `chrome`) as `ok` or `missing`; where one is missing,
   the yardmaster can offer an install card for this machine:
   ```sh
   yardr line needs video
   ```
4. **Create a video bead and send it to `film`.** The body is the brief (format,
   size, rate, length, subject, audience, material, words, brand tokens, sound
   and references):
   ```sh
   yardr bead create "Short product promo" --depot <depot> --type video -b -
   ```
   ```sh
   yardr bead advance <id> --to film
   ```
5. **Review in `pick`.** After round one, inspect the storyboard and stills on
   the maker's note and move the bead to `film` with any changes (or use the
   pick card):
   ```sh
   yardr bead advance <id> --to film --note "go"
   ```
   After round two, watch the MP4 and inspect its contact sheet, then hold it
   at `picked` (or send it back to `film` with changes):
   ```sh
   yardr bead advance <id> --to picked
   ```
   To run more than one film at a time, raise the group limit:
   ```sh
   yardr group set <depot>-video-makers --limit 2
   ```
