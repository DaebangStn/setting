#!/usr/bin/env bash
# network: tailscale up, sshd running and listening, sshfs and fail2ban working, hostname as
# the host file says. Host data (hosts entries, disks, ssh config) is checked by the private
# overlay's verify.sh.
. "$SETUP_ROOT/lib/common.sh"

if have tailscale; then
  if quick; then ok "tailscale installed ($(command -v tailscale))"
  else
    st=$(tailscale status --json 2>/dev/null | python3 -c 'import json,sys; print(json.load(sys.stdin).get("BackendState",""))' 2>/dev/null)
    if [ "$st" = Running ]; then ok "tailscale connected (backend state Running)"
    else fail "tailscale not connected (backend state ${st:-unknown}); run: sudo tailscale up"; fi
  fi
else
  fail "tailscale not installed"
fi

check "ssh server active" systemctl is-active ssh.service
if have ss; then
  ports=$(ss -Hltnp 2>/dev/null | awk '{print $4}' | sed 's/.*://' | sort -u | tr '\n' ' ')
  want=$(sshd_port=$(awk 'tolower($1)=="port"{print $2; exit}' /etc/ssh/sshd_config.d/*.conf /etc/ssh/sshd_config 2>/dev/null); echo "${sshd_port:-22}")
  case " $ports" in
    *" $want "*) ok "sshd listens on port $want" ;;
    *) fail "nothing listens on the configured ssh port $want (listening: $ports)" ;;
  esac
fi
check "sshfs present" sshfs --version
case "$(cfg_get ssh_tailnet_only false)" in
  True | true | 1)
    if sudo -n true 2>/dev/null; then
      au=$(sudo -n sshd -T 2>/dev/null | awk '$1=="allowusers"{print $2}' | tr '\n' ' ')
      other=$(printf '%s' "$au" | tr ' ' '\n' | grep -v '^$' | grep -vE '@(100\.64\.0\.0/10|fd7a:115c:a1e0::/48|127\.0\.0\.1|::1)$' || true)
      if [ -z "$au" ]; then fail "ssh_tailnet_only: sshd has no AllowUsers; logins are open to every address"
      elif [ -n "$other" ]; then fail "ssh_tailnet_only: sshd also allows $(printf '%s ' "$other")"
      else ok "sshd allows logins only from the tailnet and this machine (AllowUsers $au)"; fi
    else vskip "ssh_tailnet_only: reading sshd -T needs sudo"; fi ;;
esac
check "fail2ban active" systemctl is-active fail2ban
if have fail2ban-client && sudo -n true 2>/dev/null; then
  check "fail2ban sshd jail loaded" sudo -n fail2ban-client status sshd
else
  vskip "fail2ban jail status: needs sudo"
fi

hn=$(cfg_get hostname)
if [ -n "$hn" ]; then
  cur=$(hostnamectl hostname 2>/dev/null || hostname)
  if [ "$cur" = "$hn" ]; then ok "hostname $cur"; else fail "hostname is $cur, host file says $hn"; fi
else
  vskip "hostname: not set in the host file"
fi
verify_done
