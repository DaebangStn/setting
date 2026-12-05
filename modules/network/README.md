# network

Network services and this host's network identity. The public module is the mechanism only;
every host-specific value comes from the host file or the private overlay
(`setting-private/modules/network/`), and each such step prints a `-` skip line without it.

## What it installs (public)

- **tailscale** from Tailscale's apt repo (`pkgs.tailscale.com/stable/ubuntu <codename>`).
  `sudo tailscale up` is a human step (`login:tailscale`); the install prints it when the
  machine is not logged in.
- **openssh-server**, run as `ssh.service` with `ssh.socket` disabled (as on the source
  machine). Public drop-in `files/sshd_config.d/50-wezterm-acceptenv.conf` (accepts the
  terminal variables WezTerm sends) goes to `/etc/ssh/sshd_config.d/`.
- **sshfs**, with `user_allow_other` in `/etc/fuse.conf` (managed block) so user sshfs mounts
  may use `allow_other`.
- **fail2ban**, enabled.
- `~/.ssh` (700) and `~/.ssh/cm` (the ssh `ControlPath` directory).

## Private overlay data (`setting-private/modules/network/`)

| file | applied as |
|---|---|
| `files/etc/hosts` | `/etc/hosts` lines, in a `setup:network-hosts` managed block; a line already present outside the block is left where it is (`=`), so nothing is duplicated |
| `files/etc/fstab` | data-disk `UUID=` entries, in a `setup:network-disks` block of `/etc/fstab`; an entry is applied only when its disk exists here (`/dev/disk/by-uuid/<uuid>` or `blkid -U`), its mount point is created, new entries are mounted; an entry already in fstab (same UUID or mount point) is kept as is |
| `files/etc/sshd.conf` | `/etc/ssh/sshd_config.d/60-setup.conf`, unless every line is already in the live sshd config; checked with `sshd -t` before `systemctl reload ssh` |
| `files/etc/jail.local` | `/etc/fail2ban/jail.local` when absent (a differing live file is left alone with a warning), then fail2ban restarts |
| `files/ssh/config` | linked as `~/.ssh/config`; the private `install.sh` keeps it mode 600 (Git does not store modes and ssh rejects a group-writable config) |
| `module.toml` `[[secret]]` | the SSH private keys the config uses, by name only, with `path` for `setup secrets pull`; the keys are never in a repo |

The host name comes from the host file and is set with `hostnamectl` only when it differs; if
`/etc/hosts` then has no loopback line for it, a `setup:network-hostname` block adds
`127.0.1.1 <name>`. <!-- privacy-scan: allow (loopback) -->

```toml
[module.network]
hostname = "<this machine's name>"
```

Because `setup` picks `hosts/<hostname>.toml` by the current host name, a fresh machine runs
`setup --host <name> install` the first time.

## Tailnet-only SSH (host file)

```toml
[module.network]
ssh_tailnet_only = true   # default false
```

writes `/etc/ssh/sshd_config.d/05-tailnet-only.conf` with
`AllowUsers *@100.64.0.0/10 *@fd7a:115c:a1e0::/48 *@127.0.0.1 *@::1`, so sshd accepts logins <!-- privacy-scan: allow (Tailscale's and loopback ranges) -->
only from Tailscale addresses and from this machine; the port stays open and fail2ban still
bans what knocks on it. The file is installed only while tailscale is connected (`sshd -t`
before the reload), and removed again when the key is false. Sessions already open survive
the reload. With it on, a machine whose tailscale is down is reachable only at its console.

## Verify

Public: tailscale connected (backend state `Running`), `ssh.service` active and listening on
the configured port, `sshfs` runs, fail2ban active (its `sshd` jail when sudo is available),
host name as in the host file; with `ssh_tailnet_only`, sshd's effective `AllowUsers` holds only
the tailnet and loopback ranges. Private: the ssh config parses, present data disks are mounted,
the `/etc/hosts` names resolve to the repo's addresses.
