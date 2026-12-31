#!/usr/bin/env bash
. "$SETUP_ROOT/lib/common.sh"
. "$SETUP_ROOT/lib/gnome-keys.sh"

check "ghostty" ghostty --version
if fc-list 2>/dev/null | grep -q 'JetBrainsMono Nerd Font'; then
  ok "font: $(fc-list : family 2>/dev/null | grep -c 'JetBrainsMono') JetBrainsMono Nerd Font family entries"
else fail "font JetBrainsMono Nerd Font not in fc-list"; fi
check "ghostty config parses" ghostty +show-config

if ! gui; then vskip "GNOME keybindings and autostart (no GUI session)"; verify_done; fi
cmd="$HOME/.local/bin/hrdrop"
if p=$(kb_find F4 "$cmd"); then ok "key F4 -> $cmd ($p)"; else fail "key F4 is not bound to $cmd"; fi
if [ -x "$cmd" ]; then ok "$cmd is executable"; else fail "$cmd missing (herdr module)"; fi
dst="$HOME/.config/autostart/hrdrop.desktop"
if [ -f "$dst" ] && grep -qx "Exec=$HOME/.local/bin/hrdrop --hidden" "$dst"; then ok "autostart $dst"
else fail "autostart $dst missing or not running $HOME/.local/bin/hrdrop --hidden"; fi
verify_done
