# agents

Claude Code and Codex, their skills and Claude plugins. The user's own agent rules and the
configs that name private projects, hosts and accounts live in the private overlay
(`setting-private/modules/agents/`); without it this module still installs both agents and the
generic skills.

## Public part

| piece | how |
|---|---|
| Claude Code | official installer `curl -fsSL https://claude.ai/install.sh \| bash` (also run by `bootstrap.sh`); updates itself |
| Codex | `npm install -g @openai/codex` (latest), under nvm's node: `depends = ["toolchains"]` |
| `~/.claude/skills/interactive-shells` | link: the user's own generic skill (tmux pattern for blocking tools) |
| `~/.claude/skills/hwpforge` | link: the user's skill for the `hwpforge` HWP/HWPX CLI; the CLI itself is built with `cargo install --locked --git https://github.com/ai-screams/HwpForge hwpforge-bindings-cli` |
| third-party Claude skills | `git clone` from upstream into `~/.claude/skills/<repo>` (default: `Imbad0202/academic-research-skills`) |
| Codex skills | openai/skills curated skills through Codex's own skill-installer (default: gh-address-comments, gh-fix-ci, pdf, screenshot) |
| Claude plugins | `claude-plugins.sh`: for every plugin `settings.json` enables, add its marketplace (`claude plugin marketplace add`), then `claude plugin install <plugin>@<marketplace>` |
| logins | human steps (`needs = ["login:claude", "login:codex"]`); `setup secrets` lists them |

Not carried, on purpose:
- `~/.claude/skills/synced/`: Claude Code syncs these from the account itself after login.
- herdr's skill link and herdr's hook files: the `herdr` module.
- `~/.codex/hooks.json`: it holds only herdr's SessionStart hook, written by `herdr
  integration install codex`.
- agent-inbox (user decision 2026-11-12): its Stop hook, Codex `notify` entry and Codex
  `prompts/notify.md` are dropped.
- Disabled plugins (`false` in `enabledPlugins`) are not installed; marketplaces no enabled
  plugin uses are not added.
- `~/.claude/settings.local.json` (machine-local permission accretions) and leftovers of an
  old third-party install (`hooks/gsd-workflow-guard.js`, `gsd-file-manifest.json`).

## Plugins and the settings link

Claude Code reads enabled plugins and extra marketplaces from `~/.claude/settings.json`, but a
fresh machine also needs the marketplace clones and plugin caches. `claude plugin install`
writes `enabledPlugins` into `settings.json`, so it must run after that file is linked: with the
private overlay, the private `install.sh` (which `setup` runs after links) calls
`claude-plugins.sh`; in public-only mode the public install.sh calls it. A marketplace of
`source: "directory"` whose path does not exist on the host (a project checkout) is skipped
with a note; it becomes available when that project is cloned.

## Host keys (`[module.agents]`)

| key | default | meaning |
|---|---|---|
| `claude_skill_repos` | `["Imbad0202/academic-research-skills"]` | GitHub repos cloned into `~/.claude/skills/` |
| `codex_skills` | `["gh-address-comments", "gh-fix-ci", "pdf", "screenshot"]` | openai/skills curated skills |
| `hwpforge` | `true` | build the hwpforge CLI |

## Linked files tools rewrite

`settings.json` (plugin toggles, `/config`), Codex `config.toml` (trusted projects, UI state)
and Codex `rules/default.rules` (approved commands) are rewritten by the tools at runtime. They
are linked anyway so each change shows up as a git diff to keep or drop. If a tool saves by
replacing the file instead of writing through the link, `setup status` shows the link as
`differs` (docs/CAVEATS.md A1).

## Verify

Both CLIs run, both logins present, every skill dir has a `SKILL.md`, the hwpforge CLI runs,
every plugin `settings.json` enables is installed, and `settings.json` names no agent-inbox.
