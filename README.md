# setting

Rebuild my Ubuntu workstation with a coding agent: shell, terminal, herdr, Neovim, agent
setup, toolchains, GPU stack, desktop apps. Built to be driven by Claude Code or Codex.

## New machine

```sh
bash -c "$(curl -fsSL https://raw.githubusercontent.com/DaebangStn/setting/main/bootstrap.sh)"
```

It installs git and gh, clones this repo to `~/setting`, logs in to GitHub with a one-time
code (for my private overlay repo; skip with `SETUP_PUBLIC_ONLY=1`), installs Claude Code, and
tells you the one sentence to give it. The agent then follows [AGENTS.md](AGENTS.md).

## By hand

```sh
cd ~/setting
./setup list                 # modules and what they do
./setup plan                 # what is installed / missing / drifted, human steps owed
./setup install nvim         # one module (dependencies first); --dry-run to preview
./setup verify               # read-only checks with evidence
./setup status               # link states, uncommitted edits
```

## Layout

| Path | What |
|---|---|
| `setup` | the CLI (Python 3.11+ standard library) |
| `bootstrap.sh` | fresh-machine entry point |
| `modules/<name>/` | `module.toml`, `install.sh`, `verify.sh`, `README.md`, `files/` |
| `hosts/example.toml` | host file template (real host files live in the private repo) |
| `docs/module-contract.md` | how a module is written; public/private rule |
| `docs/CAVEATS.md` | known failures, causes, fixes |
| `tests/run.sh` | unit tests + shellcheck |

Live config files are symlinks into the repo; an edit on the machine is an edit here.
Private things (hosts, disks, accounts, my agent rules, proprietary installers) live in a
separate private overlay repo with the same module names; this repo works without it.
