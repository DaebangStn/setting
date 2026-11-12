#!/usr/bin/env bash
. "$SETUP_ROOT/lib/common.sh"

# ---- 1. passwordless sudo (the one up-front human step) ---------------------
# Host keys: sudoers = false skips this step.
sudoers_drop="/etc/sudoers.d/90-nopasswd-$USER"
if [ "$(cfg_get sudoers true)" = False ]; then
  skip "passwordless sudo (host file: sudoers = false)"
elif sudo -n -l 2>/dev/null | grep -q 'NOPASSWD: ALL'; then
  keep "passwordless sudo for $USER"
elif sudo -n true 2>/dev/null; then
  # sudo works right now (cached password): write the drop-in, validated before it goes live.
  tmp=$(mktemp)
  printf '%s ALL=(ALL) NOPASSWD: ALL\n' "$USER" > "$tmp"
  if ! /usr/sbin/visudo -cf "$tmp" >/dev/null; then
    rm -f "$tmp"; die "generated sudoers line failed visudo -c; nothing installed"
  fi
  sudo_run install -m 0440 -o root -g root "$tmp" "$sudoers_drop" && add "$sudoers_drop"
  rm -f "$tmp"
else
  warn "sudo needs a password once: run 'sudo -v' in this terminal, then re-run: setup install base"
  exit 0
fi

# ---- 2. apt essentials -------------------------------------------------------
# Distribution packages at their current version. Host keys: apt_extra = [...] adds packages.
pkgs=(
  # build
  build-essential make cmake ninja-build clangd pkg-config gettext libssl-dev zlib1g-dev
  # fetch, VCS, archives
  ca-certificates curl wget gnupg git git-lfs rsync openssh-client unzip zip unrar exfatprogs
  software-properties-common lsb-release
  # everyday CLI
  jq tree htop vim file less sqlite3 pandoc librsvg2-bin
  # python (the venv package of the distribution's python3 is added below)
  python3-pip python3-dev
  # media and devices
  ffmpeg v4l-utils hdf5-tools
  # X11 / desktop scripting (xsel is the clipboard behind `ccp` and nvim)
  xsel wmctrl xdotool xvfb libfuse2t64 dconf-cli
  # diagnostics
  net-tools nmap sysstat
  # language packs
  language-pack-en language-pack-en-base language-pack-ko hunspell-ko
)
if gui; then
  pkgs+=(language-pack-gnome-en language-pack-gnome-en-base language-pack-gnome-ko gnome-user-docs-ko)
fi
# python3.X-venv of the distribution's python3 (python3-venv is only a meta package of it)
if have python3; then
  pkgs+=("$(python3 -c 'import sys; print(f"python3.{sys.version_info.minor}-venv")')")
else
  pkgs+=(python3 python3-venv)
fi
while IFS= read -r p; do [ -n "$p" ] && pkgs+=("$p"); done < <(cfg_list apt_extra)
apt_install "${pkgs[@]}" || die "apt install failed"

# ImageMagick: any installed flavour counts (imagemagick is only a meta package)
if have convert || have magick; then keep "imagemagick ($(command -v magick || command -v convert))"
else apt_install imagemagick || die "apt install imagemagick failed"; fi

# ---- 3. a plain ~/.gitconfig that the repo copy fully contains ---------------
# bootstrap.sh runs `gh auth setup-git` before this module, which writes a plain ~/.gitconfig
# with only the credential helpers. When every setting of the live file is also in the repo
# copy, nothing is lost: move it aside so setup can link the repo copy. Anything else is left
# for `setup adopt base` to show as a diff.
gc="$HOME/.gitconfig"
if [ -f "$gc" ] && [ ! -L "$gc" ]; then
  repo_gc=$(module_file files/gitconfig)
  if cmp -s "$gc" "$repo_gc"; then
    keep "$gc identical to the repo copy (setup links it)"
  elif extra=$(comm -23 <(git config -f "$gc" --list | sort -u) <(git config -f "$repo_gc" --list | sort -u)) \
       && [ -z "$extra" ]; then
    bak="${XDG_STATE_HOME:-$HOME/.local/state}/setup-backups/$(date +%Y%m%d-%H%M%S)/.gitconfig"
    run mkdir -p "$(dirname "$bak")"
    run mv "$gc" "$bak" && add "$gc moved to $bak (all its settings are in the repo copy)"
  else
    skip "$gc has settings the repo copy lacks; setup reports the diff"
  fi
fi

# ---- 4. timezone (host key: timezone = "Area/City") ----------------------------
tz=$(cfg_get timezone "")
if [ -z "$tz" ]; then
  skip "timezone (no host key timezone)"
elif [ "$(timedatectl show -p Timezone --value 2>/dev/null)" = "$tz" ]; then
  keep "timezone $tz"
else
  sudo_run timedatectl set-timezone "$tz" && add "timezone $tz"
fi
