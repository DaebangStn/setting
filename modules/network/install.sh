#!/usr/bin/env bash
# network: tailscale, the SSH server (+ fail2ban), sshfs; and, from the private overlay, this
# host's name, /etc/hosts entries, data-disk fstab entries, sshd settings and fail2ban jail.
# Host file key: ssh_tailnet_only = true|false  SSH logins only from the tailnet [false]
# Public mechanism only: every host-specific value comes from the host file or the private
# overlay (files/etc/*); without them those steps print a skip line.
. "$SETUP_ROOT/lib/common.sh"

. /etc/os-release
codename=${VERSION_CODENAME:-noble}

# norm: one line per entry, comments and blank lines dropped, whitespace collapsed
norm() { sed -e 's/#.*//' "$@" | awk 'NF{$1=$1; print}'; }
# outside_block FILE TAG: FILE without the setup:TAG managed block
outside_block() {
  [ -f "$1" ] || return 0
  awk -v b="# >>> setup:$2 >>>" -v e="# <<< setup:$2 <<<" '$0==b{s=1;next} $0==e{s=0;next} !s' "$1"
}
# private_data REL: the private overlay's file REL, or empty
private_data() {
  local f; f=$(module_file "$1")
  case "$f" in "${SETUP_PRIVATE_MODULE_DIR:-/nonexistent}"/*) [ -f "$f" ] && printf '%s\n' "$f" ;; esac
}
# install_root_file SRC DST MODE: copy SRC to DST (root-owned) unless identical; refuses to
# overwrite a differing DST that this setup did not write (prints the diff command instead)
install_root_file() {
  local src=$1 dst=$2 mode=$3
  if [ -f "$dst" ] && cmp -s "$src" "$dst"; then keep "$dst"; return 0; fi
  if [ -f "$dst" ]; then
    warn "$dst differs from $src; left alone (compare: diff $dst $src; replace by hand if the repo is right)"
    return 1
  fi
  sudo_run install -m "$mode" -o root -g root "$src" "$dst" && add "$dst"
}

rc=0

# ---- packages ----
if pkg_installed tailscale; then keep "apt tailscale"
else
  apt_source tailscale "https://pkgs.tailscale.com/stable/ubuntu/$codename.gpg" \
    "deb [signed-by=/etc/apt/keyrings/tailscale.gpg] https://pkgs.tailscale.com/stable/ubuntu $codename main"
  apt_install tailscale
fi
apt_install openssh-server sshfs fail2ban

# ---- hostname (host file: [module.network] hostname = "...") ----
hn=$(cfg_get hostname)
if [ -z "$hn" ]; then
  skip "hostname: no [module.network] hostname in the host file"
elif [ "$(hostnamectl hostname 2>/dev/null || hostname)" = "$hn" ]; then
  keep "hostname $hn"
else
  sudo_run hostnamectl set-hostname "$hn" && add "hostname $hn"
fi
if [ -n "$hn" ]; then
  if awk -v h="$hn" '$1 ~ /^127\./ {for (i = 2; i <= NF; i++) if ($i == h) f = 1} END {exit !f}' /etc/hosts; then
    keep "/etc/hosts maps $hn to a loopback address"
  else
    tmp=$(mktemp); printf '127.0.1.1\t%s\n' "$hn" > "$tmp"  # privacy-scan: allow (Debian's hostname loopback)
    managed_block /etc/hosts network-hostname "$tmp" sudo
    rm -f "$tmp"
  fi
fi

# ---- /etc/hosts entries (private files/etc/hosts) ----
src=$(private_data files/etc/hosts)
if [ -z "$src" ]; then
  skip "/etc/hosts entries: no private overlay data (files/etc/hosts)"
else
  outside=$(outside_block /etc/hosts network-hosts | norm)
  tmp=$(mktemp)
  while IFS= read -r line; do
    if printf '%s\n' "$outside" | grep -qxF -- "$line"; then keep "/etc/hosts has: $line"
    else printf '%s\n' "$line" >> "$tmp"; fi
  done < <(norm "$src")
  if [ -s "$tmp" ] || grep -qxF '# >>> setup:network-hosts >>>' /etc/hosts; then
    managed_block /etc/hosts network-hosts "$tmp" sudo
  fi
  rm -f "$tmp"
fi

# ---- data disks (private files/etc/fstab): only disks present on this machine ----
src=$(private_data files/etc/fstab)
if [ -z "$src" ]; then
  skip "fstab data disks: no private overlay data (files/etc/fstab)"
else
  outside=$(outside_block /etc/fstab network-disks | norm)
  tmp=$(mktemp)
  new_mounts=()
  while read -r spec mp rest; do
    uuid=${spec#UUID=}
    if [ "$uuid" = "$spec" ]; then warn "fstab: entry for $mp is not UUID=...; ignored"; continue; fi
    if [ ! -e "/dev/disk/by-uuid/$uuid" ] && ! blkid -U "$uuid" >/dev/null 2>&1; then
      skip "fstab $mp: its disk is not on this machine"
      continue
    fi
    if printf '%s\n' "$outside" | awk -v u="$spec" -v m="$mp" '($1==u || $2==m){f=1} END{exit !f}'; then
      keep "fstab $mp (already in /etc/fstab)"
    else
      printf '%s %s %s\n' "$spec" "$mp" "$rest" >> "$tmp"
      new_mounts+=("$mp")
    fi
    if [ -d "$mp" ]; then keep "mount point $mp"; else sudo_run mkdir -p "$mp" && add "mount point $mp"; fi
  done < <(norm "$src")
  if [ -s "$tmp" ] || grep -qxF '# >>> setup:network-disks >>>' /etc/fstab; then
    managed_block /etc/fstab network-disks "$tmp" sudo
  fi
  rm -f "$tmp"
  if [ ${#new_mounts[@]} -gt 0 ]; then
    sudo_run systemctl daemon-reload
    for mp in "${new_mounts[@]}"; do
      findmnt -rn "$mp" >/dev/null 2>&1 || { sudo_run mount "$mp" && add "mounted $mp"; } || { warn "mount $mp failed"; rc=1; }
    done
  fi
fi

# ---- sshfs: let users mount with allow_other ----
if grep -qx 'user_allow_other' /etc/fuse.conf 2>/dev/null; then keep "/etc/fuse.conf user_allow_other"
else
  tmp=$(mktemp); echo user_allow_other > "$tmp"
  managed_block /etc/fuse.conf network-fuse "$tmp" sudo
  rm -f "$tmp"
fi

# ---- SSH server ----
sshd_changed=0
for f in "$SETUP_MODULE_DIR"/files/sshd_config.d/*.conf; do
  [ -f "$f" ] || continue
  dst=/etc/ssh/sshd_config.d/$(basename "$f")
  if [ -f "$dst" ] && cmp -s "$f" "$dst"; then keep "$dst"
  else install_root_file "$f" "$dst" 0644 && sshd_changed=1; fi
done
src=$(private_data files/etc/sshd.conf)
if [ -z "$src" ]; then
  skip "sshd settings: no private overlay data (files/etc/sshd.conf); Ubuntu defaults"
else
  dst=/etc/ssh/sshd_config.d/60-setup.conf
  live=$( { norm /etc/ssh/sshd_config; cat /etc/ssh/sshd_config.d/*.conf 2>/dev/null | norm; } )
  absent_lines=$(norm "$src" | while IFS= read -r l; do printf '%s\n' "$live" | grep -qxF -- "$l" || printf '%s\n' "$l"; done)
  if [ -f "$dst" ] && cmp -s "$src" "$dst"; then keep "$dst"
  elif [ -z "$absent_lines" ]; then keep "sshd settings already in /etc/ssh/sshd_config"
  else install_root_file "$src" "$dst" 0644 && sshd_changed=1
  fi
fi
# Tailnet-only logins (host file: ssh_tailnet_only = true). Applied only while tailscale is
# connected, so turning it on cannot cut this machine off.
tn_ranges='*@100.64.0.0/10 *@fd7a:115c:a1e0::/48 *@127.0.0.1 *@::1'  # privacy-scan: allow (Tailscale's and loopback ranges, the same everywhere)
tn_dst=/etc/ssh/sshd_config.d/05-tailnet-only.conf
tn_src=$(mktemp)
cat > "$tn_src" <<EOF_TN
# Installed by the setting repo's network module when the host file sets
# ssh_tailnet_only = true: SSH logins only from the Tailscale tailnet and this machine.
# The ranges are the IPv4 and IPv6 address blocks Tailscale assigns, plus loopback.
AllowUsers $tn_ranges
EOF_TN
case "$(cfg_get ssh_tailnet_only false)" in
  True | true | 1)
    if [ -f "$tn_dst" ] && cmp -s "$tn_src" "$tn_dst"; then keep "$tn_dst (ssh logins from the tailnet only)"
    elif ! dry && [ "$(tailscale status --json 2>/dev/null | python3 -c 'import json,sys; print(json.load(sys.stdin).get("BackendState",""))' 2>/dev/null)" != Running ]; then
      warn "ssh_tailnet_only: tailscale is not connected; $tn_dst not installed (run: sudo tailscale up, then re-run)"; rc=1
    else install_root_file "$tn_src" "$tn_dst" 0644 && sshd_changed=1
    fi ;;
  *)
    if [ -f "$tn_dst" ]; then sudo_run rm -f "$tn_dst" && add "removed $tn_dst (ssh_tailnet_only is off)" && sshd_changed=1
    else skip "ssh logins from any address (ssh_tailnet_only = true limits them to the tailnet)"
    fi ;;
esac
rm -f "$tn_src"
if [ "$sshd_changed" = 1 ]; then
  if dry || sudo sshd -t; then sudo_run systemctl reload ssh && add "ssh reloaded"
  else warn "sshd -t rejects the new settings; ssh not reloaded"; rc=1; fi
fi
# The SSH server runs as ssh.service (not socket-activated), as on the source machine.
if systemctl is-enabled ssh.service >/dev/null 2>&1 && ! systemctl is-enabled ssh.socket >/dev/null 2>&1; then
  keep "ssh.service enabled (ssh.socket disabled)"
else
  sudo_run systemctl disable --now ssh.socket >/dev/null 2>&1
  sudo_run systemctl enable --now ssh.service && add "ssh.service enabled (ssh.socket disabled)"
fi

# ---- fail2ban ----
src=$(private_data files/etc/jail.local)
if [ -z "$src" ]; then
  skip "fail2ban jail.local: no private overlay data; the distribution's sshd jail applies"
elif [ -f /etc/fail2ban/jail.local ] && cmp -s "$src" /etc/fail2ban/jail.local; then
  keep /etc/fail2ban/jail.local
elif install_root_file "$src" /etc/fail2ban/jail.local 0644; then
  sudo_run systemctl restart fail2ban
else
  rc=1
fi
if systemctl is-enabled fail2ban >/dev/null 2>&1; then keep "fail2ban enabled"
else sudo_run systemctl enable --now fail2ban && add "fail2ban enabled"; fi

# ---- ~/.ssh (the config itself is a private link; keys are secrets: `setup secrets`) ----
if [ -d "$HOME/.ssh" ] && [ "$(stat -c %a "$HOME/.ssh")" = 700 ]; then keep "$HOME/.ssh (700)"
else run install -d -m 700 "$HOME/.ssh" && add "$HOME/.ssh (700)"; fi
if [ -d "$HOME/.ssh/cm" ]; then keep "$HOME/.ssh/cm (ControlPath directory)"
else run install -d -m 700 "$HOME/.ssh/cm" && add "$HOME/.ssh/cm (ControlPath directory)"; fi

# ---- tailscale login (human step) ----
if have tailscale && tailscale status >/dev/null 2>&1; then keep "tailscale logged in"
else warn "tailscale: not logged in; run: sudo tailscale up   (then approve the machine in the browser)"; fi

exit $rc
