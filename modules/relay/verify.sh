#!/usr/bin/env bash
. "$SETUP_ROOT/lib/common.sh"

role=$(cfg_get role adapter)
case "$role" in adapter) pkg=herdr-relayd; unit=herdr-relayd.service ;; *) pkg=relay-mic; unit=relay-mic.service ;; esac
check "$pkg" "$HOME/.local/bin/$pkg" --version
if systemctl --user is-active --quiet "$unit"; then ok "$unit active"; else fail "$unit not active (journalctl --user -u $unit)"; fi
if [ "$role" = adapter ]; then
  if ss -ltn 2>/dev/null | grep -q ':7381 '; then ok "listening on 7381: $(ss -ltn | awk '/:7381 /{print $4}' | tr '\n' ' ')"
  else fail "nothing listening on 7381"; fi
  if ss -ltn 2>/dev/null | awk '/:7381 /{print $4}' | grep -qvE '^(127\.|100\.|\[fd7a:)'; then
    fail "7381 bound outside loopback / tailnet"
  else ok "7381 bound to loopback / tailnet only"; fi
fi
verify_done
