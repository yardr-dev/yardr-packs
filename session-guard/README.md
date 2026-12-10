# Session guard

An optional pre-nudge gate for yards with interactive crew panes. It reads
the current editor through yardr's local `SessionScreen` RPC. When it sees
an apparent draft, it returns a fixed reason such as
`draft text detected in codex pane`. Yardr withholds the automatic nudge,
records the hold and leaves the inbox unread. The gate keeps pane contents
out of its output and never sends keys.

The gate recognizes Claude Code (`claude`), Codex (`codex`), Grok Build
(`grok`), Antigravity CLI (`agy`), Muse Code (`muse`) and Kimi Code
(`kimi`). An empty editor, a styled placeholder or an idle Antigravity
editor above a background-task strip lets the nudge proceed. Screen reads
are bounded. An unavailable screen, a changed target, an unsupported
harness or an unrecognized editor lets delivery continue. Detection depends
on the harness's visible layout and can miss drafts when the layout changes.

## Setup

See [SETUP.md](SETUP.md) for the `pre_nudge_gate` setting and the
operator-pane workflow for a held draft: finish or clear the draft directly
in the crew pane, after which the next gate pass allows automatic delivery.
This pack needs a yardr build with the pre-nudge gate, Python 3 and curl
with Unix-socket support on the daemon's PATH.

## Tests

Run `<pack dir>/test` for the executable's JSON contract, editor detection
and local RPC behavior. The tests use synthetic screens and a temporary
Unix socket. They need no network or credentials.
