# relay

herdr-relay lets laptops and the phone use Claude Code's own voice dictation and see the
herdr panes of the desktop. Its design lives in the herdr-relay repo (`docs/design.md`); this module only builds
and runs it.

- **Role `adapter`** (the desktop that runs herdr): builds `herdr-relayd`, runs it as the user unit
  `herdr-relayd.service`. It listens on 127.0.0.1 and the tailnet address, port 7381, and accepts only this
  machine or the same Tailscale login. It creates the PipeWire source `herdr-relay-remote-mic` while running.
- **Role `mic`** (a Linux laptop): builds `relay-mic`, writes `~/.config/herdr-relay/mic.env`
  (`RELAY_ADAPTER=ws://HOST:7381/relay`) and runs `relay-mic.service`. The microphone opens only while the
  desktop's Claude Code records from this laptop.
- Windows laptops: `cargo build --release -p relay-mic --target x86_64-pc-windows-gnu` and run the `.exe` at
  logon; not managed by this repo.

## Host keys (`[module.relay]`)

| key | default | meaning |
|---|---|---|
| `repo` | — | clone URL, used when `dir` has no checkout |
| `dir` | `~/herdr-relay` | the checkout |
| `role` | `adapter` | `adapter` or `mic` |
| `adapter` | — | role `mic`: the adapter's ws URL |

Links come after install.sh, so a first install needs a second `setup install relay` to enable the unit.
