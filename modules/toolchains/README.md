# toolchains

Language toolchains and CLI tools, each from its official installer or release, at the latest
version at install time (no pinning). A tool already on `PATH` (or in its installer's home) is
kept as it is, so a second run prints only `=` lines.

| tool | how | where |
|---|---|---|
| `node` | nvm (latest release's `install.sh`, `PROFILE=/dev/null`), then `nvm install --lts`, default `lts/*` | `~/.nvm` |
| `cf` | `npm install -g cf` (the Cloudflare CLI) | nvm's node |
| `ccusage` | `npm install -g ccusage` | nvm's node |
| `bun` | the official `bun-linux-<arch>.zip` from the latest oven-sh/bun release (what `bun.sh/install` downloads; the script itself has no switch to leave rc files alone); links `bun`, `bunx` into `~/.local/bin` | `~/.bun/bin` |
| `pixi` | `https://pixi.sh/install.sh` with `PIXI_NO_PATH_UPDATE=1` | `~/.pixi/bin` |
| `uv` | `https://astral.sh/uv/install.sh` with `UV_NO_MODIFY_PATH=1` | `~/.local/bin` |
| `micromamba` | `micro.mamba.pm/api/micromamba/<platform>/latest` binary | `~/.local/bin` |
| `rust` | `https://sh.rustup.rs -y --no-modify-path` (stable toolchain) | `~/.cargo`, `~/.rustup` |
| `just` | `https://just.systems/install.sh --to ~/.local/bin` | `~/.local/bin` |
| `gh` | apt source `cli.github.com/packages` | apt |
| `lazygit` | latest GitHub release tarball | `~/.local/bin` |
| `rclone` | `downloads.rclone.org/rclone-current-linux-<arch>.zip` | `~/.local/bin` |
| `cloudflared` | latest GitHub release binary | `~/.local/bin` |
| `hq` | latest HyperQueue release tarball into `~/.local/opt/hq/versions/<v>/`, linked from `~/.local/opt/hq/bin/hq` and `~/.local/bin/hq` | `~/.local/opt/hq` |

Codex (npm) is installed by the `agents` module, not here.

## Host file

```toml
[module.toolchains]
tools = ["node", "cf", "ccusage", "bun", "pixi", "uv", "micromamba", "rust", "just", "gh",
         "lazygit", "rclone", "cloudflared", "hq"]   # default: all of them
```

Tools install in the fixed order above (node before the npm globals) whatever order the list
uses.

## Why it is shaped this way

- No installer edits shell rc files (nvm `PROFILE=/dev/null`, `PIXI_NO_PATH_UPDATE=1`,
  `UV_NO_MODIFY_PATH=1`, rustup `--no-modify-path`; bun and micromamba are unpacked from their
  release archives; `micromamba shell init` is never run): after adoption `~/.zshrc` is a link
  into the `shell` module, and the `PATH`, nvm, cargo and micromamba init lines live in its
  `~/.zshrc.d/` fragments.
- User-local binaries (`~/.local/bin`) need no sudo; only `gh` uses apt.
- `hq` keeps the layout an existing HyperQueue deployment uses (`~/.local/opt/hq/bin/hq` ->
  `versions/<v>/hq`), so project scripts that call that path keep working. Project files in
  `~/.local/opt/hq` (`hq.env`, `whq`, workers) are not this module's.

## Verify

`verify.sh` runs each selected tool (`--version`), with nvm loaded and the installers' homes
on `PATH`, so it passes in a shell started before the `shell` module's init lines. `ccusage`
is checked as an npm global package. Once `~/.zshrc` is the shell module's link, verify also
fails if it carries an installer-appended line (`BUN_INSTALL`, `NVM_DIR`, `.pixi/bin`, mamba
init, `.cargo/env`, `.local/bin/env`; comment lines ignored).

## Secrets / logins

`setup secrets` lists the `cf` login (`cf auth login`). The GitHub login belongs to the
bootstrap / `base` step that clones the private repo.
