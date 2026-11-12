#!/usr/bin/env bash
# agents: both CLIs run, logins present, skills readable, enabled Claude plugins installed,
# the herdr-free parts of the setup in place. Read-only. Links are checked by `setup`.
. "$SETUP_ROOT/lib/common.sh"

export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$PATH"
export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
# shellcheck disable=SC1091
[ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh" >/dev/null 2>&1

check "claude runs" claude --version
check "codex runs" codex --version
if [ -s "$HOME/.claude/.credentials.json" ]; then ok "Claude credentials present (~/.claude/.credentials.json)"
else fail "Claude not logged in: run claude, then /login"; fi
if [ -s "$HOME/.codex/auth.json" ]; then ok "Codex auth present (~/.codex/auth.json)"
else fail "Codex not logged in: codex login"; fi

for d in "$HOME"/.claude/skills/*/; do
  n=$(basename "$d")
  [ "$n" = synced ] && continue          # Claude Code's own account-synced skills
  if [ -f "$d/SKILL.md" ] || compgen -G "$d*/SKILL.md" >/dev/null; then ok "claude skill $n has a SKILL.md"
  else fail "claude skill $n: no SKILL.md (broken link or empty dir)"; fi
done
for d in "$HOME"/.codex/skills/*/; do
  n=$(basename "$d")
  if [ -f "$d/SKILL.md" ]; then ok "codex skill $n has a SKILL.md"; else fail "codex skill $n: no SKILL.md"; fi
done
if have hwpforge; then check "hwpforge CLI runs" hwpforge --version
else
  case "$(cfg_get hwpforge true)" in False|false|0) vskip "hwpforge CLI not wanted on this host" ;;
    *) fail "hwpforge CLI missing (the hwpforge skill needs it)" ;; esac
fi

# Enabled plugins in settings.json must be installed (directory marketplaces absent here excepted).
settings="$HOME/.claude/settings.json"
if [ -f "$settings" ] && have claude; then
  while IFS='|' read -r st id note; do
    case "$st" in
      ok) ok "claude plugin $id installed" ;;
      skip) vskip "claude plugin $id: $note" ;;
      *) fail "claude plugin $id enabled in settings.json but not installed" ;;
    esac
  done < <(python3 - "$settings" "$(claude plugin list --json 2>/dev/null || echo '[]')" <<'PY'
import json, os, sys
s = json.load(open(sys.argv[1]))
have = {p["id"] for p in json.loads(sys.argv[2])}
extra = s.get("extraKnownMarketplaces", {})
for pid, on in s.get("enabledPlugins", {}).items():
    if not on:
        continue
    src = extra.get(pid.split("@", 1)[-1], {}).get("source", {})
    if pid in have:
        print(f"ok|{pid}|")
    elif src.get("source") == "directory" and not os.path.isdir(os.path.expanduser(src.get("path", ""))):
        print(f"skip|{pid}|directory marketplace absent on this host")
    else:
        print(f"missing|{pid}|")
PY
)
else
  vskip "claude plugins: no settings.json or no claude"
fi

if [ -f "$settings" ] && grep -q 'agent-inbox' "$settings"; then
  fail "settings.json still names agent-inbox (excluded from this setup)"
else ok "settings.json has no agent-inbox hook"; fi

verify_done
