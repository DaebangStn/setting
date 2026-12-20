# mouse

Logitech mouse side buttons as Claude Code voice keys, through Solaar. Needs a GUI session on X11.

## What it does

| button | focused window is Ghostty | anywhere else |
|---|---|---|
| forward | held = Alt+V held: Claude Code voice push-to-talk (hold mode), text stays in the prompt | forward |
| back | one Enter per press (sends the prompt; holding it sends one Enter, not a repeat) | back |

- apt `solaar` (its udev rule gives the seat user the Logitech hidraw nodes; its autostart entry
  runs `solaar --window=hide` at login).
- install.sh sets `divert-keys` Forward Button / Back Button to Diverted on every connected device
  that has them (Solaar saves it in `~/.config/solaar/config.yaml` and re-applies it on reconnect),
  replays the hidraw udev add events once if the receiver was plugged in before the install, and
  starts Solaar in the current session.
- link `~/.config/solaar/rules.yaml` -> `files/solaar/rules.yaml`.

Alt+V comes from the agents module (`~/.claude/keybindings.json`: `meta+v` -> `voice:pushToTalk`);
voice hold mode from the Claude settings (`"voice": {"enabled": true, "mode": "hold"}`).

## Why it is shaped this way

- Claude Code has no key name for mouse side buttons (only `wheelup` / `wheeldown`), so the button
  becomes a key before it reaches the terminal.
- Solaar rather than input-remapper or logiops: only Solaar's rules have a focused-window condition
  (`Process`, X11), which keeps forward / back working in the browser.
- The rules press and release separately (`depress` / `release`), so hold mode sees a held key.
- A forward release outside Ghostty also releases Alt+V: focus may leave Ghostty while the button is
  held. The Ghostty back release is consumed so Ghostty never gets a lone button-8 release.
- Diverted buttons send nothing while Solaar is not running: if forward / back stop working, check
  `pgrep -f /usr/bin/solaar`.
- Solaar's rule editor saves by replacing `rules.yaml`, which turns the link into a plain file
  (CAVEATS A1 pattern): edit the repo file, not the editor.
- Wayland: `Process` needs Solaar's GNOME extension there; this module assumes X11.
