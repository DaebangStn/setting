#!/usr/bin/env bash
. "$SETUP_ROOT/lib/common.sh"
. "$SETUP_MODULE_DIR/lib.sh"

# ---- Ghostty from the mkasberg PPA (Ubuntu ships no ghostty package) --------
if compgen -G '/etc/apt/sources.list.d/mkasberg-ubuntu-ghostty-ubuntu-*.sources' >/dev/null \
   || compgen -G '/etc/apt/sources.list.d/mkasberg-ubuntu-ghostty-ubuntu-*.list' >/dev/null; then
  keep "apt source ppa:mkasberg/ghostty-ubuntu"
else
  sudo_run add-apt-repository -y ppa:mkasberg/ghostty-ubuntu && add "apt source ppa:mkasberg/ghostty-ubuntu"
fi
# maim + ksnip: what ksnip-last-rect runs (desktop-apps may list ksnip too; apt is idempotent)
apt_install ghostty maim ksnip libnotify-bin fontconfig || die "apt install failed"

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

# ---- GNOME custom keybindings ----------------------------------------------
for key in hrdrop ksnip; do
  if ! want_key "$key"; then skip "key $key (not in host key keys)"; continue; fi
  IFS='|' read -r label cmd binding < <(key_spec "$key")
  if p=$(kb_find "$binding" "$cmd"); then keep "key $binding -> $cmd ($p)"; continue; fi
  if p=$(kb_find "$binding"); then
    # the binding exists with another command: repoint it
    run gsettings set "$KB_SCHEMA.custom-keybinding:$p" command "$cmd"
    run gsettings set "$KB_SCHEMA.custom-keybinding:$p" name "$label"
    add "key $binding -> $cmd ($p, repointed)"; continue
  fi
  # a new slot: first free customN
  mapfile -t paths < <(kb_paths)
  n=0; while printf '%s\n' "${paths[@]}" | grep -qx "$KB_BASE/custom$n/"; do n=$((n + 1)); done
  p="$KB_BASE/custom$n/"
  list=$(printf '%s\n' "${paths[@]}" "$p" | sed '/^$/d' | python3 -c 'import sys; print(repr([l.strip() for l in sys.stdin]))')
  run gsettings set "$KB_SCHEMA.custom-keybinding:$p" name "$label"
  run gsettings set "$KB_SCHEMA.custom-keybinding:$p" command "$cmd"
  run gsettings set "$KB_SCHEMA.custom-keybinding:$p" binding "$binding"
  run gsettings set "$KB_SCHEMA" custom-keybindings "$list"
  add "key $binding -> $cmd ($p)"
done
# Print must not be grabbed by GNOME's own screenshot UI, or the custom Print key never fires.
if want_key ksnip; then
  if [ "$(gsettings get org.gnome.shell.keybindings show-screenshot-ui 2>/dev/null)" = "@as []" ]; then
    keep "GNOME screenshot UI unbound from Print"
  else
    run gsettings set org.gnome.shell.keybindings show-screenshot-ui "[]" && add "GNOME screenshot UI unbound from Print"
  fi
fi

# ---- autostart: preload the hrdrop drop-down (hrdrop itself comes from the herdr module) ----
if want_key hrdrop; then
  dst="$HOME/.config/autostart/hrdrop.desktop"
  tmp=$(mktemp)
  sed "s#@HOME@#$HOME#g" "$(module_file files/hrdrop.desktop.in)" > "$tmp"
  if [ -f "$dst" ] && cmp -s "$tmp" "$dst"; then keep "$dst"
  elif [ -f "$dst" ]; then warn "$dst differs from the module's template; left alone (diff it against $(module_file files/hrdrop.desktop.in))"
  else run mkdir -p "$(dirname "$dst")"; run install -m 0644 "$tmp" "$dst" && add "$dst"; fi
  rm -f "$tmp"
  [ -x "$HOME/.local/bin/hrdrop" ] || warn "$HOME/.local/bin/hrdrop missing: install the herdr module (F4 and the autostart call it)"
fi
