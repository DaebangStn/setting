# base

Always installed first. Everything later relies on it.

## What it installs

1. **Passwordless sudo** for the current user: `/etc/sudoers.d/90-nopasswd-$USER` with
   `$USER ALL=(ALL) NOPASSWD: ALL`, checked with `visudo -cf` before it is installed.
   This is the one up-front human step: the script never prompts. When `sudo` has no cached
   password it prints `sudo -v` as the step to run and stops; after `sudo -v`, re-run
   `setup install base`. Already passwordless (from any sudoers file) counts as done.
   Host key `sudoers = false` skips it (shared machines).
2. **apt essentials** at the distribution's current version: build tools (build-essential,
   cmake, ninja, clangd, pkg-config, gettext, libssl/zlib headers), fetch and VCS tools
   (curl, wget, git, git-lfs, rsync), everyday CLI (jq, tree, htop, vim, sqlite3, pandoc),
   python3-pip / -dev / the venv package of the distribution's python3, media (ffmpeg,
   ImageMagick, v4l-utils, hdf5-tools), X11 scripting (xsel, wmctrl, xdotool, xvfb,
   libfuse2 for AppImages, dconf-cli), diagnostics (net-tools, nmap, sysstat) and the
   English and Korean language packs (GNOME ones only with a GUI session).
   Host key `apt_extra = [...]` adds packages (e.g. a project's build dependencies).
3. **Timezone** from host key `timezone = "Area/City"`; absent = left alone.
4. **`~/.gitconfig`** (link): the gh credential helper for github.com / gist, the git-lfs
   filter, `init.defaultBranch = main`. The `[user]` name and email live only in the private
   overlay's copy (`setting-private/modules/base/files/gitconfig`), which replaces the public
   file when present.

## Why it is shaped this way

- ImageMagick and python venv are matched by what is installed, not by meta package
  (`imagemagick`, `python3-venv`), so a machine with `imagemagick-6.q16` and
  `python3.12-venv` already counts as done and a newer release picks its own flavour.
- Left out on purpose: docker, audacity, flameshot (user's exclusions), tmux (legacy, replaced
  by herdr), the many `lib*-dev` packages that only project builds need (put them in the host
  file's `apt_extra`), and anything another module owns (zsh: shell; TeX: latex; gh: bootstrap
  and toolchains; desktop apps: desktop-apps).

## Caveats

- `bootstrap.sh` runs `gh auth setup-git` before this module, which leaves a plain
  `~/.gitconfig` holding only the credential helpers. When every setting of a plain
  `~/.gitconfig` is also in the repo copy, `install.sh` moves it under `~/.local/state/setup-backups/`
  so setup can link the repo copy; a file with settings of its own is left for
  `setup adopt base` (`--replace` or `--take-live`) to decide.
- git writes through the link: `git config --global ...` edits the repo file. Commit or drop it.
