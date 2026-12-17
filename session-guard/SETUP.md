# Set up session guard

Use a yardr build with the `pre_nudge_gate` setting. Put the pack in a
stable location readable to the daemon. The manifest declares the runtime
requirements and these setup notes. The gate runs directly from the pack
directory.

1. Check the pack. Replace `<pack dir>` with its absolute path on the yard
   host.

   ```sh
   yardr pack check "<pack dir>"
   ```

2. Set the gate command to the executable in that directory.

   ```sh
   yardr settings set pre_nudge_gate "<pack dir>/scripts/pre-nudge-guard"
   ```

## Clear a held draft

When `pre-nudge-guard` holds a nudge for a visible draft, open the held
crew pane and check the current editor. Finish or send any text you want to
keep, or clear the draft directly in the pane. You can also clear it
without switching focus, for example with `herdr key send <pane> ctrl+c`
or the harness's own clear key. After the editor is empty, the next
`pre_nudge_gate` pass allows automatic delivery for unread mail.
