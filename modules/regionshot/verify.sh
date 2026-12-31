#!/usr/bin/env bash
. "$SETUP_ROOT/lib/common.sh"
. "$SETUP_ROOT/lib/gnome-keys.sh"

bin="$HOME/.local/bin"
for b in regionshot regionshot-edit; do
  if [ ! -x "$bin/$b" ]; then fail "$bin/$b missing"
  elif miss=$(ldd "$bin/$b" | grep 'not found'); then fail "$b: $miss"
  else ok "$bin/$b, every library found"; fi
done
if ! gui; then vskip "GNOME keys, autostart, tray (no GUI session)"; verify_done; fi
for key in Print "<Control><Alt>s"; do
  if p=$(kb_find "$key" "$bin/regionshot"); then ok "key $key -> $bin/regionshot ($p)"; else fail "key $key is not bound to $bin/regionshot"; fi
done
v=$(gsettings get org.gnome.shell.keybindings show-screenshot-ui 2>/dev/null)
if [ "$v" = "@as []" ]; then ok "Print free of GNOME's screenshot UI"; else fail "show-screenshot-ui still bound: $v"; fi
dst="$HOME/.config/autostart/regionshot.desktop"
if grep -qx "Exec=$bin/regionshot --resident" "$dst" 2>/dev/null; then ok "autostart $dst"; else fail "autostart $dst missing or not running $bin/regionshot --resident"; fi
if pgrep -u "$(id -u)" -x regionshot >/dev/null; then ok "resident process running"; else vskip "resident process: starts at the next login or key press"; fi
verify_done
