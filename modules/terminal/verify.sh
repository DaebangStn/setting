#!/usr/bin/env bash
. "$SETUP_ROOT/lib/common.sh"
. "$SETUP_MODULE_DIR/lib.sh"

check "ghostty" ghostty --version
if fc-list 2>/dev/null | grep -q 'JetBrainsMono Nerd Font'; then
  ok "font: $(fc-list : family 2>/dev/null | grep -c 'JetBrainsMono') JetBrainsMono Nerd Font family entries"
else fail "font JetBrainsMono Nerd Font not in fc-list"; fi
check "ghostty config parses" ghostty +show-config
for c in maim ksnip; do
  if have "$c"; then ok "$c: $(command -v "$c")"; else fail "$c missing (ksnip-last-rect needs it)"; fi
done

if ! gui; then vskip "GNOME keybindings and autostart (no GUI session)"; verify_done; fi
for key in hrdrop ksnip; do
  want_key "$key" || { vskip "key $key (not in host key keys)"; continue; }
  IFS='|' read -r _ cmd binding < <(key_spec "$key")
  if p=$(kb_find "$binding" "$cmd"); then ok "key $binding -> $cmd ($p)"
  else fail "key $binding is not bound to $cmd"; fi
  if [ -x "$cmd" ]; then ok "$cmd is executable"; else fail "$cmd missing (hrdrop: herdr module)"; fi
done
if want_key ksnip; then
  v=$(gsettings get org.gnome.shell.keybindings show-screenshot-ui 2>/dev/null)
  if [ "$v" = "@as []" ]; then ok "Print free of GNOME's screenshot UI"; else fail "show-screenshot-ui still bound: $v"; fi
fi
if want_key hrdrop; then
  dst="$HOME/.config/autostart/hrdrop.desktop"
  if [ -f "$dst" ] && grep -qx "Exec=$HOME/.local/bin/hrdrop --hidden" "$dst"; then ok "autostart $dst"
  else fail "autostart $dst missing or not running $HOME/.local/bin/hrdrop --hidden"; fi
fi
verify_done
