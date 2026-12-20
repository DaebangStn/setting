#!/usr/bin/env bash
. "$SETUP_ROOT/lib/common.sh"

pkg_installed solaar || fail "apt solaar missing"
check "solaar" solaar --version
if [ -f /etc/xdg/autostart/solaar.desktop ]; then ok "autostart: $(grep -m1 '^Exec=' /etc/xdg/autostart/solaar.desktop)"
else fail "no /etc/xdg/autostart/solaar.desktop"; fi
rules="$HOME/.config/solaar/rules.yaml"
if grep -q 'Process: ghostty' "$rules" 2>/dev/null; then ok "rules: $(grep -c '^- Key:' "$rules") rules in $rules"
else fail "rules missing or without the Ghostty rules ($rules)"; fi

if ! gui; then vskip "solaar running and buttons diverted (no GUI session)"; verify_done; fi
if pgrep -u "$USER" -f '/usr/bin/solaar' >/dev/null; then ok "solaar running (pid $(pgrep -u "$USER" -f /usr/bin/solaar | head -n1))"
else fail "solaar not running (start: setsid -f solaar --window=hide)"; fi
n=0
while IFS= read -r dev; do
  cur=$(solaar config "$dev" divert-keys 2>/dev/null | grep -m1 '^divert-keys')
  case "$cur" in *"Forward Button"*) n=$((n + 1));; *) continue;; esac
  for key in "Forward Button" "Back Button"; do
    if printf '%s' "$cur" | grep -q "$key:Diverted"; then ok "$dev: $key diverted"
    else fail "$dev: $key not diverted ($cur)"; fi
  done
done < <(solaar show 2>/dev/null | sed -n 's/^ \{1,4\}[0-9]\+: \(.*\)$/\1/p')
[ "$n" -gt 0 ] || vskip "no connected Logitech device with forward / back buttons"
verify_done
