#!/usr/bin/env bash
# agents: Claude Code (official installer) and Codex (npm), both at their latest; third-party
# skills from their upstreams; the hwpforge CLI behind the hwpforge skill; Claude plugins (here
# only in public-only mode: with the private overlay, its install.sh runs them after the private
# settings.json is linked). Logins are human steps.
#
# Host keys ([module.agents]); a missing key means the default in brackets:
#   claude_skill_repos = ["owner/repo", ...]  git clones into ~/.claude/skills/<repo>
#                                             [Imbad0202/academic-research-skills]
#   codex_skills = ["name", ...]              openai/skills curated skills for Codex
#                                             [gh-address-comments, gh-fix-ci, pdf, screenshot]
#   hwpforge = true|false                     build the hwpforge CLI with cargo [true]
. "$SETUP_ROOT/lib/common.sh"

export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"
qrun() { if dry; then run "$@"; else "$@" >/dev/null; fi; }
# list_or_default KEY DEFAULT...: the host list, or the defaults when the key is absent
list_or_default() {
  local key=$1; shift
  if [ "$(cfg_get "$key" __unset__)" = __unset__ ]; then printf '%s\n' "$@"; else cfg_list "$key"; fi
}

# ---- Claude Code ------------------------------------------------------------------
if have claude; then
  keep "claude $(claude --version 2>/dev/null | head -n1) at $(command -v claude) (updates itself)"
else
  run bash -c 'curl -fsSL https://claude.ai/install.sh | bash' && add "Claude Code installed ($HOME/.local/bin/claude)"
fi

# ---- Codex (npm global under nvm's node) --------------------------------------------
export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
# shellcheck disable=SC1091
[ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh" >/dev/null 2>&1
if ! have npm; then
  warn "npm not found (toolchains module installs node via nvm): Codex skipped"
elif npm ls -g --depth=0 @openai/codex >/dev/null 2>&1; then
  keep "codex $(codex --version 2>/dev/null | head -n1) (npm global; update: npm install -g @openai/codex@latest)"
else
  qrun npm install -g --no-audit --no-fund @openai/codex@latest && add "Codex installed (npm global @openai/codex)"
fi

# ---- skills ---------------------------------------------------------------------------
mkdir_run() { [ -d "$1" ] || run mkdir -p "$1"; }
mkdir_run "$HOME/.claude/skills"
while IFS= read -r repo; do
  [ -n "$repo" ] || continue
  d="$HOME/.claude/skills/${repo##*/}"
  if [ -e "$d" ]; then keep "claude skill ${repo##*/} ($d)"
  else run git clone --quiet "https://github.com/$repo" "$d" && add "claude skill ${repo##*/} cloned from github.com/$repo"; fi
done < <(list_or_default claude_skill_repos Imbad0202/academic-research-skills)

installer="$HOME/.codex/skills/.system/skill-installer/scripts/install-skill-from-github.py"
while IFS= read -r s; do
  [ -n "$s" ] || continue
  if [ -f "$HOME/.codex/skills/$s/SKILL.md" ]; then keep "codex skill $s"
  elif [ ! -f "$installer" ]; then
    warn "codex skill $s: Codex's skill-installer is not there yet (Codex creates it on first start); re-run after logging in"
  else
    qrun python3 "$installer" --repo openai/skills --path "skills/.curated/$s" && add "codex skill $s (openai/skills curated)"
  fi
done < <(list_or_default codex_skills gh-address-comments gh-fix-ci pdf screenshot)

case "$(cfg_get hwpforge true)" in
  False|false|0) skip "hwpforge CLI: host file sets hwpforge = false" ;;
  *)
    if have hwpforge; then keep "hwpforge CLI $(command -v hwpforge)"
    elif ! have cargo; then warn "hwpforge CLI needs cargo (toolchains module: rustup); skipped"
    else
      qrun cargo install --locked --git https://github.com/ai-screams/HwpForge hwpforge-bindings-cli \
        && add "hwpforge CLI built with cargo (~/.cargo/bin/hwpforge)"
    fi ;;
esac

# ---- Claude plugins --------------------------------------------------------------------
if [ -n "${SETUP_PRIVATE_MODULE_DIR:-}" ] && [ -f "$SETUP_PRIVATE_MODULE_DIR/files/claude/settings.json" ]; then
  skip "claude plugins: installed by the private install.sh once its settings.json is linked"
else
  bash "$SETUP_MODULE_DIR/claude-plugins.sh"
fi

# ---- logins (human steps) ----------------------------------------------------------------
[ -s "$HOME/.claude/.credentials.json" ] && keep "Claude Code logged in" \
  || warn "human step: run \`claude\` and /login (browser), then re-run: setup install agents"
[ -s "$HOME/.codex/auth.json" ] && keep "Codex logged in" \
  || warn "human step: codex login   (then re-run: setup install agents)"
exit 0
