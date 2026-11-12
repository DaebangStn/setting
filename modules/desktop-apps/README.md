# desktop-apps

GUI applications, one entry each, so a host file can pick a subset. Skipped on a host without a
graphical session. Every app installs at its vendor's current release (no pinning); an app
already installed is kept.

| app | source |
|---|---|
| `chrome` | `dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb` (registers Google's apt repo) |
| `edge` | newest `microsoft-edge-stable` deb from `packages.microsoft.com/repos/edge` (registers its repo) |
| `slack` | newest `slack-desktop` deb from Slack's packagecloud repo (its cron job keeps the repo) |
| `zoom` | `zoom.us/client/latest/zoom_amd64.deb` (no repo: reinstall to update) |
| `obsidian` | latest `obsidian_*_amd64.deb` from the obsidianmd/obsidian-releases GitHub release |
| `code` | `code.visualstudio.com` stable deb (registers Microsoft's apt repo) |
| `chatgpt` | newest `chatgpt` deb from the repo in the app's own `chatgpt.sources` (`persistent.oaistatic.com/codex-app-prod/linux/deb`); the deb installs its signing key and repo |
| `obs-studio` | PPA `obsproject/obs-studio` |
| `rustdesk` | latest `rustdesk-*-x86_64.deb` from the rustdesk/rustdesk GitHub release |
| `vlc`, `remmina`, `filezilla`, `ksnip`, `gromit-mpx`, `pdfarranger` | Ubuntu archive |
| `hoffice-hwp` | Hancom Office HWP deb from the private overlay (below) |
| `gimp`, `firefox`, `scrcpy` | snaps |
| `zotero` | the official Linux tarball (`zotero.org/download/client/dl?channel=release&platform=linux-x86_64`) unpacked into `~/.local/share/zotero`, linked as `~/.local/bin/zotero`, plus `~/.local/share/applications/zotero.desktop`; Zotero updates itself |
| `strata` | GTK4 file manager from github.com/lgse/strata: latest release tarball's binary into `~/.local/bin/strata`, its desktop entry and icon under `~/.local/share`; its GTK4 / GStreamer libraries from apt. Upstream's `install.sh` only knows pacman, so the tarball is unpacked directly; no folder association (the default folder handler stays) |

Excluded by the user: audacity, flameshot.

## Host file

```toml
[module.desktop-apps]
apps = ["chrome", "edge", "slack", "zoom", "obsidian", "code", "chatgpt", "obs-studio", "vlc",
        "remmina", "rustdesk", "filezilla", "ksnip", "gromit-mpx", "pdfarranger", "hoffice-hwp",
        "gimp", "firefox", "scrcpy", "zotero", "strata"]   # default: all of them
```

## Why vendor debs first

Chrome, Edge, VS Code, ChatGPT and Slack ship debs whose maintainer scripts add their own apt
repository and key (with their own file names). Adding the repo by hand first would create a
second entry for the same URL with a different `Signed-By`, which apt rejects. Installing the
vendor deb once and letting it register its repo avoids that; `apt upgrade` then keeps each
current. For Edge, Slack and ChatGPT the newest deb is looked up in the repo's `Packages` index
over HTTPS (the repo key is not on the machine yet at that point).

## Hancom Office HWP (`hoffice-hwp`)

No online source exists, so the deb lives in the private overlay at
`modules/desktop-apps/debs/hoffice*_amd64.deb`, stored with Git LFS (it is about 700 MB, over
GitHub's file limit). The install:

1. skips with a note when the private overlay (or the deb) is absent (public-only mode);
2. when the file is an LFS pointer (a small text file; `setup private` clones with
   `GIT_LFS_SKIP_SMUDGE=1`), runs `git -C $SETUP_PRIVATE lfs pull --include
   "modules/desktop-apps/debs/*"` first;
3. installs it with `apt-get install <deb>`.

This is the one fixed version in the setup, since no other version is available.

## Verify

Each selected app: its package (or snap) is installed and its launcher command is on `PATH`
(`hoffice-hwp`: its desktop entry; `zotero`, `strata`: `~/.local/bin/<app> --version` runs). Launching GUI apps is not automated.
