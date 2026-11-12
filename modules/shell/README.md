# shell

zsh with antigen + oh-my-zsh, and `~/.zshrc` split into ordered fragments.

## What it installs

- apt `zsh`; the login shell set to zsh with `sudo chsh` (host key `login_shell = false`
  leaves it alone). Takes effect at the next login.
- `~/.antigen.zsh`: antigen, latest from upstream (`zsh-users/antigen` master). antigen clones
  its bundles itself on the first interactive start (needs git and network once).
- Links:
  - `~/.zshrc` → `files/zshrc`: a loader that sources `${ZDOTDIR:-$HOME}/.zshrc.d/*.zsh` in
    name order. It is linked last, after the fragments it sources.
  - `~/.zshenv` → `files/zshenv`: sources `~/.cargo/env` (as live).
  - `~/.zshrc.d/00-antigen.zsh`: oh-my-zsh, bundles git, heroku, pip, lein,
    command-not-found, zsh-syntax-highlighting, zsh-completions, zsh-autosuggestions, theme
    robbyrussell, `DISABLE_AUTO_TITLE`, and the `precmd` that sets the window title to the
    host name.
  - `10-path.zsh`: `~/.local/bin` first on PATH.
  - `20-aliases.zsh`: `ccp` (xsel to clipboard), `ur` (uv run), `pr` (pixi run), `gitrst`,
    `gitconfigpush`, `gitrebase`.
  - `30-toolchains.zsh`: micromamba hook, pixi, nvm, bun (+ completions), kimi-code PATH.
  - `40-agents.zsh`: `HRMATH_AGENTS=0`, `_hrmath_should_wrap`, the `claude()` / `codex()`
    wrappers (hrmath under herdr when enabled; `codex --no-daemon` for interactive sessions),
    `ccdays N` (ccusage daily over the last N days).
- The private overlay adds `90-projects.zsh` (project completions and hooks). Any project can
  drop its own fragment into `~/.zshrc.d/` (90-99 by convention); the public repo never names
  one.

## Why it is shaped this way

- Same behaviour as the old 147-line `~/.zshrc`, checked by starting an interactive zsh on
  both and diffing PATH, aliases, every function body, options, completions and fpath. The
  only differences: `tmuxcat` (a tmux leftover) is gone, and `~/.pixi/bin` is added to PATH
  once instead of twice. Project lines moved from the middle to the end (`90-projects.zsh`);
  they only define completions and wrap `claude()`, which needs `40-agents.zsh` first.
- `/home/<user>` paths became `$HOME`.
- Fragments are linked one by one into a real `~/.zshrc.d/` directory (not the directory as
  one link) so projects can add their own fragments there and the `.zwc` files antigen
  compiles next to them stay out of the repo.
- antigen rebuilds its bundle cache only when a file in `ANTIGEN_CHECK_FILES` is newer than
  its `.zwc`; by default that is `~/.zshrc` alone, which now never changes. `00-antigen.zsh`
  adds itself to the list so a bundle edit takes effect at the next start.

## Caveats

- `~/.zshrc` is a link: installers that append to it (`micromamba shell init`, nvm's and
  bun's install scripts, kimi-code's, rustup without `--no-modify-path`) write into the
  repo. Run them with their no-profile options; put lines into a fragment.
- `~/.zshenv` runs for every zsh, including `zsh -c`; until rustup has created
  `~/.cargo/env` (toolchains module) each zsh prints a "no such file" error.
- After adopting on a machine with the old setup, a stale `~/.zshrc.zwc` is ignored (the
  repo file is newer) and antigen recompiles it at the next start.
