# Operating manual for agents

This repo rebuilds the user's workstation. You (Claude Code, Codex, ...) are its main operator;
the human only does what you cannot: passwords, browser logins, reboots, physical choices.
Read this file to the end before running anything.

Two repos work together:
- **public** `~/setting` (this repo): the `setup` CLI, every module's code and generic config.
- **private** `~/setting-private` (overlay; may be absent): host files, the user's agent
  rules, network data, configs naming private things, proprietary installers. Same module
  names; private files replace or add to public ones. Its own `AGENTS.md` says what lives there.

Without the private repo everything public still installs ("public-only mode").

## Setting up a machine

1. `cd ~/setting && ./setup list` — the modules and what they are for.
2. Host file: `./setup plan` names it (`hosts/<hostname>.toml`, private repo first). If it is
   missing, copy `hosts/example.toml` to `~/setting-private/hosts/<hostname>.toml` (or to this
   repo's `hosts/` in public-only mode, without private values), ask the human only what the
   file needs (which optional modules and apps; data disks), and fill it in.
3. `./setup plan` — show the human the plan (installed / missing / drifted per module, and the
   human steps it will stop at) before installing anything.
4. `./setup install` installs the host's modules in dependency order. Prefer one module at a
   time (`./setup install base`, then the next) so each result is read before going on. Every
   install ends with that module's verify.
5. Human steps: when a module prints `!` with a command for the human (sudo password, `gh auth
   login`, `claude`/`codex` login, `sudo tailscale up`, a reboot after the GPU driver), stop,
   tell the human exactly that command and why, wait, then re-run the module.
6. `./setup secrets` lists keys and logins this host needs. Logins are redone with the tool's
   own login. Files (SSH keys) come from the human, or with the human's per-item approval from
   an old machine: `./setup secrets pull --from <host> --yes <name>,<name>`.
7. Finish with `./setup verify` and report what each check showed (its evidence lines), not
   what it was meant to show.

`--dry-run` before any command prints what would change and changes nothing.

## Keeping this machine and the repos in sync

- Live configs are symlinks into the repos, so editing a live file edits the repo.
  `./setup status` lists link states and uncommitted edits in both repos.
- A live file that differs from the repo is never overwritten silently. `./setup adopt <m>
  --replace` makes the repo win (live kept under `~/.local/state/setup-backups/<time>/`); `--take-live` copies the
  live content into the repo and links it. Show the human the diff and let them choose.
- Nothing auto-commits. Uncommitted edits are "local edits", not errors. Commit only when the
  human asks, or when they asked you to change these repos; push only on their word.

## Rules

- Do only what a module declares. Do not improvise system changes outside a module; if
  something is missing, add or fix a module (with its verify) instead.
- Classification for every new or moved file: **private** if it names a host, IP address,
  disk UUID, account, email address or person, names the user's private projects, contains
  the user's own agent rules, or is a proprietary binary; otherwise public. Secrets proper
  (keys, tokens, credential files) go in neither repo, and are never printed.
- No version pinning: install the latest release or the distribution's current package;
  verify behaviour, not version numbers.
- Excluded on purpose (user, 2026-11-12): agent-inbox, docker, audacity, flameshot;
  micromamba (user, 2026-12-05: projects build with pixi).
  Project environments (project services, datasets, per-project toolchains) are not this
  repo's; projects bootstrap themselves and may drop shell fragments into `~/.zshrc.d/`.
- Run long work (apt, downloads, `setup install` of several modules) as background tasks and
  read the output when it ends.

## Changing the repos

- Module layout and rules: `docs/module-contract.md`. Known failures: `docs/CAVEATS.md`.
- Tests: `tests/run.sh` (unit tests of `setup` + shellcheck of every script) must pass.
- A new module: `modules/<name>/{module.toml,install.sh,verify.sh,README.md,files/}`; its
  install must be idempotent and dry-run aware, its verify read-only with evidence.
