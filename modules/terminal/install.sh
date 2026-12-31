#!/usr/bin/env bash
. "$SETUP_ROOT/lib/common.sh"
. "$SETUP_ROOT/lib/gnome-keys.sh"

# ---- Ghostty from the mkasberg PPA (Ubuntu ships no ghostty package) --------
if compgen -G '/etc/apt/sources.list.d/mkasberg-ubuntu-ghostty-ubuntu-*.sources' >/dev/null \
   || compgen -G '/etc/apt/sources.list.d/mkasberg-ubuntu-ghostty-ubuntu-*.list' >/dev/null; then
  keep "apt source ppa:mkasberg/ghostty-ubuntu"
else
  sudo_run add-apt-repository -y ppa:mkasberg/ghostty-ubuntu && add "apt source ppa:mkasberg/ghostty-ubuntu"
fi
apt_install ghostty fontconfig || die "apt install failed"

# ---- JetBrainsMono Nerd Font, latest nerd-fonts release ---------------------
fontdir="$HOME/.local/share/fonts"
if fc-list 2>/dev/null | grep -q 'JetBrainsMono Nerd Font'; then
  keep "font JetBrainsMono Nerd Font"
elif dry; then
  printf '  .  would download the latest nerd-fonts JetBrainsMono.tar.xz into %s and run fc-cache\n' "$fontdir"
else
  url=$(gh_latest_asset ryanoasis/nerd-fonts '^JetBrainsMono\.tar\.xz$') || die "nerd-fonts: no JetBrainsMono.tar.xz in the latest release"
  tmp=$(mktemp -d)
  download "$url" "$tmp/JetBrainsMono.tar.xz" || die "download failed: $url"
  mkdir -p "$fontdir"
  tar -xJf "$tmp/JetBrainsMono.tar.xz" -C "$fontdir"
  rm -rf "$tmp"
  fc-cache -f "$fontdir" >/dev/null
  add "font JetBrainsMono Nerd Font -> $fontdir"
fi

# ---- GNOME custom keybinding ------------------------------------------------
kb_set "herdr drop-down" "$HOME/.local/bin/hrdrop" F4

# ---- autostart: preload the hrdrop drop-down (hrdrop itself comes from the herdr module) ----
dst="$HOME/.config/autostart/hrdrop.desktop"
tmp=$(mktemp)
sed "s#@HOME@#$HOME#g" "$(module_file files/hrdrop.desktop.in)" > "$tmp"
if [ -f "$dst" ] && cmp -s "$tmp" "$dst"; then keep "$dst"
elif [ -f "$dst" ]; then warn "$dst differs from the module's template; left alone (diff it against $(module_file files/hrdrop.desktop.in))"
else run mkdir -p "$(dirname "$dst")"; run install -m 0644 "$tmp" "$dst" && add "$dst"; fi
rm -f "$tmp"
[ -x "$HOME/.local/bin/hrdrop" ] || warn "$HOME/.local/bin/hrdrop missing: install the herdr module (F4 and the autostart call it)"
