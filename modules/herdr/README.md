# herdr

[herdr](https://herdr.dev) (a terminal workspace manager for coding agents), its config, the
`hr*` helpers, the herdr agent skill stored once for every agent, herdr's agent integrations and
its plugins. Absorbed from the `herdr-setup` repo (its herdr layer; the LaTeX layer is the
`latex` module, the shared agent instructions are the `agents` module).

The rule carried over from herdr-setup: **anything two agents both read exists once on disk**.
Copies drift silently; links cannot.

## What it puts where

```
~/.local/bin/herdr                 official installer (curl https://herdr.dev/install.sh | sh), latest
~/.config/herdr/config.toml     -> files/config.toml
~/.local/bin/hr hrwho hrname    -> files/bin/*
            hrdir hrdrop hrskill
~/.local/share/herdr/SKILL.md      `herdr --skill`, written by hrskill
  <- ~/.claude/skills/herdr/SKILL.md, ~/.codex/skills/herdr/SKILL.md, ~/.kimi-code/skills/herdr/SKILL.md
~/.claude/hooks/herdr-agent-state.sh, ~/.codex/herdr-agent-state.sh, ~/.codex/hooks.json
                                   herdr-owned: `herdr integration install claude|codex|kimi`
~/.config/herdr/plugins/           `herdr plugin install --yes <owner/repo>` per host file
```

`depends = ["agents"]`: `herdr integration install claude` edits `~/.claude/settings.json` (it
adds a SessionStart hook). The agents module links that file first, so herdr's edit lands in the
linked repo copy (which already carries the hook) instead of creating a stray live file that
would then block the link.

## Pieces

- **Binary.** Installed once with the official script; `herdr update` upgrades in place. After
  every update run `hrskill` (the skill ships inside the binary) and re-run
  `setup install herdr` (integrations may be outdated, see verify).
- **config.toml.** tmux-compatible keys (prefix `ctrl+b`); `prefix c/%/"` are released from the
  built-in actions and rebound to `hrdir` so splits open at the *workspace* dir; the `alt`
  variants keep the pane-cwd behaviour. Commands are written `$HOME/.local/bin/...`: herdr runs
  `[[keys.command]]` through `/bin/sh` (its own docs use `${SHELL:-sh}` in a command), so the
  file needs no rendering and no username. `onboarding = false` is herdr state kept so a fresh
  machine skips onboarding. `experimental.kitty_graphics` is `false` as on the source machine
  (TFormula images off; the latex module explains).
- **hr\* helpers** are executables, not shell functions, so `zsh -c` from an agent sees them.
  `hr` is the cheat sheet; other docs point at it. `hrname` also relabels a single-pane tab and
  `/rename`s a Claude session. `hrdrop` is the Ghostty drop-down (F4 binding and autostart are
  the `terminal` module's); it needs `xdotool` + `wmctrl` (the `base` module installs them; verify checks). The
  private overlay replaces `hrdrop` with a variant that starts herdr inside a systemd user slice.
- **Agent skill.** `hrskill` stores `herdr --skill` once and links every existing agent skills
  dir to it; `hrskill --check` reports drift (exit 1). install.sh runs the repo copy because
  the `~/.local/bin/hrskill` link is made after install.sh.
- **Integrations.** herdr-owned hook files giving the sidebar working/idle/blocked state. Add
  custom hooks beside them, never inside; herdr overwrites them on install.
- **Plugins.** Only those the host file lists. `0cv/herdr-mobile-relay` downloads its release
  bundle, then needs a human pairing step (`herdr plugin action invoke setup --plugin
  herdr-mobile-relay.events`). `devswha/herdr-web-ui` is no longer carried (removed 2026-12-20:
  the user replaces it with an app of their own that keeps Claude Code's dictation).

## Host keys (`[module.herdr]`)

| key | default | meaning |
|---|---|---|
| `plugins` | `[]` | GitHub `owner/repo` of each herdr plugin to install |

## Verify

`verify.sh` checks: `herdr --version`, `herdr config check`, helpers on PATH and parseable, the
hrdir bindings and drawn cursor, `hrskill --check`, each integration `current`, listed plugins
installed, xdotool/wmctrl on GUI hosts. A render check of the whole chain inside a pane is the
latex module's.

Known failure modes: `docs/CAVEATS.md` (H1-H4).
