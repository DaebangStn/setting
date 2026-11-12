# Module contract

Every module is a directory `modules/<name>/` in the public repo (`~/setting`), optionally
overlaid by `modules/<name>/` in the private repo (`~/setting-private`).

## Files

| File | Required | Purpose |
|---|---|---|
| `module.toml` | yes | metadata, links, secrets |
| `install.sh` | if the module installs anything | idempotent; dry-run aware |
| `verify.sh` | yes | read-only checks with evidence; exit 0 = works |
| `README.md` | yes | what it installs and why each piece is shaped that way; caveats |
| `files/` | if it links files | the files that live configs link to |

## module.toml

```toml
name = "nvim"                       # = directory name
purpose = "Neovim + the LazyVim config, mouse-drag copy"   # one line
depends = ["base"]                  # modules that must be installed first
needs = ["sudo", "gui", "reboot", "login:gh"]   # see below

[[link]]                            # repeatable; `setup` creates/checks these symlinks
src = "files/nvim"                  # relative to the module dir
dst = "~/.config/nvim"              # ~ and $VARS expand
ignore = ["lazy-lock.json"]         # (dirs) names ignored when comparing live vs repo

[[secret]]                          # repeatable; listed by `setup secrets`
name = "gh login"
check = "gh auth status"            # shell; exit 0 = present
how = "gh auth login --web --git-protocol https --scopes repo,read:org,gist,workflow"
path = "~/.config/gh/hosts.yml"     # optional; enables `setup secrets pull --from HOST`
```

`needs`: `sudo` (uses sudo; NOPASSWD comes from `base`), `gui` (skipped when the host has no
graphical session, e.g. a headless server), `reboot` (a reboot is required before verify can
pass), `login:<what>` (a human login step), `human:<what>` (any other human-only step). Every
`needs` item except `gui` is printed by `setup plan` as a step the install will stop at.

## Overlay (private repo)

- A private file at the same relative path as a public `[[link]].src` replaces it.
- A private `module.toml` may add `depends`, `needs`, `[[link]]` (src relative to the private
  module dir) and `[[secret]]`.
- A private `install.sh` runs after the public one and after links; a private `verify.sh`
  runs after the public one.
- In scripts, `module_file REL` returns the private copy of REL if present, else the public.
- A module must work without its private overlay (public-only mode): skip private-only steps
  with a `skip` line, never fail on their absence.

## Scripts

Start every script with:

```bash
#!/usr/bin/env bash
. "$SETUP_ROOT/lib/common.sh"
```

Environment: `SETUP_ROOT SETUP_PRIVATE SETUP_MODULE SETUP_MODULE_DIR SETUP_PRIVATE_MODULE_DIR
SETUP_HOST SETUP_HOST_FILE SETUP_CFG SETUP_DRY_RUN SETUP_QUICK SETUP_GUI`.
`SETUP_CFG` is the host file's `[module.<name>]` table as JSON (`cfg_get`, `cfg_list`,
`cfg_has_item`).

install.sh rules
- Idempotent: a second run prints only `=` lines.
- Every state change goes through `run` / `sudo_run` / `apt_install` / `apt_source` /
  `snap_install` / `download` / `managed_block`, so `--dry-run` changes nothing.
- Output: `add` (+ changed), `keep` (= already so), `warn` (! needs attention), `skip`
  (- skipped). One fact per line, absolute paths.
- Never a fixed version (user, 2026-11-12: no version pinning): install the latest release or
  the distribution's current package. Exception: a file that exists only as one version.
- Non-interactive: no prompts. A human step is declared in `needs` and printed with `warn`
  plus the exact command, then the script exits 0 without doing it.
- Never overwrite a file the user may have edited: links are `setup`'s job; for files that
  must be edited in place (`/etc/hosts`, fstab) use `managed_block`.
- Never write a secret into either repo; never print one.

verify.sh rules
- Read-only. `ok`/`fail`/`vskip` lines with evidence (`check NAME CMD...` does it for a
  command); end with `verify_done`.
- `quick` (SETUP_QUICK=1, used by `setup plan`): skip slow checks (network, GPU runs).
- Check behaviour, not version numbers.
- GUI-only checks: `vskip` when `gui` is false.

## Classification (public or private)

A file is private when it names a host, IP address, disk UUID, account, email address or
person, names the user's private projects, contains the user's own agent rules, or is a
proprietary binary. Everything else is public. Secrets (keys, tokens, credentials) are in
neither repo.
