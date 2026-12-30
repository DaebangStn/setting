# extras

What the user set up beyond the other modules (design section 4.8): one item per tool, so a
host file can pick a subset with `items = [...]` (default: all).

## Items

| item | what | how |
|---|---|---|
| `vscode` | `~/.config/Code/User/settings.json`, `keybindings.json` (links); the extensions in `files/vscode/extensions.txt` | missing ones via `code --install-extension`; skipped while `code` is absent (desktop-apps installs it) |
| `dconf` | curated GNOME settings, one group per `files/dconf/<group>.ini` (dconf dump format) | each key compared with `dconf read`, only differing keys written; GUI session only; host key `dconf = [...]` picks groups |
| `adb-unlock` | `~/.local/bin/adb-unlock` (link): wakes a USB-attached Android phone and swipes its lock screen away (relies on Extend Unlock; no PIN typed) | apt `adb` |
| `claude-cred-switch` | `~/.local/bin/claude-cred-switch` (link): curses picker that copies one of `~/.claude/.credentials.json.<label>` over the active credentials | link only; holds no credentials itself |
| `transcribe` | `~/.local/bin/transcribe` (link): speech to text with faster-whisper (Whisper large-v3, CPU int8 by default; `-l ko`, `-f srt`, `-o dir`), and who speaks with pyannote (`-s`, `--num-speakers N`); models cached in `~/.cache/huggingface/hub` | link only; a uv inline script, uv makes its env on first run (torch, about 6 GB); `-s` needs the terms of `pyannote/speaker-diarization-community-1` accepted and `hf auth login` |
| `ccswap` | Claude account switcher | `uv tool install ccswap` (PyPI; latest) |
| `qr` | terminal QR codes | apt `python3-qrcode` (ships `/usr/bin/qr`) |
| `github-mcp-server` | GitHub's MCP server binary | latest GitHub release asset into `~/.local/bin` |
| `kiro-cli` | Kiro CLI | official installer `https://cli.kiro.dev/install --no-modify-path` |
| `kimi-code` | Kimi Code CLI in `~/.kimi-code` | official installer with `KIMI_NO_MODIFY_PATH=1`; PATH is in `30-toolchains.zsh` |

dconf groups: `interface` (dark Yaru), `input-sources` (plain `us`; Korean is fcitx5's),
`dock` (bottom autohide dock, 64 px, favourites, enabled extensions, desktop icons),
`tiling-assistant` (its popup and hint colour; mutter edge tiling off), `power` (no idle
blank or suspend; power button suspends), `files` (list / compact views, hidden files),
`background` (Ubuntu's stock "Clouds" wallpaper and lock screen).

## Why it is shaped this way

- Links are made whatever the host's items (setup applies every `[[link]]`); they are harmless
  where the tool is absent. Items govern only what gets installed.
- Installers never edit shell rc files: `~/.zshrc` is a link into this repo, so an installer
  appending to it would write into the repo. PATH lines live in the shell module's fragments.
- Tools that a package manager installs are installed, not copied (`ccswap`, `qr`,
  `github-mcp-server`, `kiro-cli`, `kimi-code`); the binaries already present are kept, not
  upgraded (re-run their own update command to upgrade).
- dconf is a curated subset, never a whole-dconf load: notification lists, window geometry,
  app state, network-manager entries and legacy guake settings are left out.
- Private items live in the private overlay (`deck`: it points into the user's notes vault).
- Not covered here: project launchers (they belong to their projects), herdr / LaTeX
  helpers (`hr*`, `kittyprobe.py`: herdr and latex modules), agent-inbox (excluded), and the
  pip / uv leftovers in `~/.local/bin` (`cmake`, `ctest`, `cpack`, `ccmake`, `f2py`,
  `numpy-config`, `pymupdf`, `python3.10`).
