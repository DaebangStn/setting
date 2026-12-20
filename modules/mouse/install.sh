#!/usr/bin/env bash
. "$SETUP_ROOT/lib/common.sh"

apt_install solaar || die "apt install failed"

# The package's udev rule grants the seat user the Logitech hidraw nodes, but only on an "add"
# event: on a receiver plugged in before the install, replay that event once.
uaccess_ok() {
  local h
  for h in /sys/class/hidraw/hidraw*; do
    grep -qi 'HID_ID=.*:0000046D:' "$h/device/uevent" 2>/dev/null || continue
    [ -r "/dev/${h##*/}" ] && [ -w "/dev/${h##*/}" ] && return 0
  done
  return 1
}
if uaccess_ok; then keep "Logitech hidraw access for $USER"
else
  sudo_run udevadm trigger --subsystem-match=hidraw --action=add && sudo_run udevadm settle \
    && add "replayed udev add events for hidraw (Logitech access for $USER)"
fi

if ! gui; then skip "button diversion and the Solaar tray process (no GUI session)"; exit 0; fi

# Solaar reads rules.yaml only when it starts, and setup links it after this script: on the first
# run the buttons stay ordinary (a diverted button does nothing without its rules) until a re-run.
if [ ! -e "$HOME/.config/solaar/rules.yaml" ]; then
  warn "rules.yaml not linked yet: run setup install mouse once more to divert the buttons and start Solaar"
  exit 0
fi

# Divert the forward and back buttons of every connected device that has them, so they reach
# Solaar's rules (files/solaar/rules.yaml) instead of the system.
mapfile -t devices < <(solaar show 2>/dev/null | sed -n 's/^ \{1,4\}[0-9]\+: \(.*\)$/\1/p')
[ ${#devices[@]} -gt 0 ] || warn "Solaar sees no Logitech device: connect the mouse, then re-run: setup install mouse"
for dev in "${devices[@]}"; do
  cur=$(solaar config "$dev" divert-keys 2>/dev/null | grep -m1 '^divert-keys')
  case "$cur" in *"Forward Button"*) ;; *) skip "$dev: no forward / back button to divert"; continue;; esac
  for key in "Forward Button" "Back Button"; do
    if printf '%s' "$cur" | grep -q "$key:Diverted"; then keep "$dev: $key diverted"
    else run solaar config "$dev" divert-keys "$key" Diverted >/dev/null && add "$dev: $key diverted"; fi
  done
done

# The package autostarts `solaar --window=hide` at login; start it now in this session.
if pgrep -u "$USER" -f '/usr/bin/solaar' >/dev/null; then keep "solaar running (pid $(pgrep -u "$USER" -f /usr/bin/solaar | head -n1))"
else run setsid -f solaar --window=hide >/dev/null 2>&1 && add "solaar started (tray, rules active)"; fi
