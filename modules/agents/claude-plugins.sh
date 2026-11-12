#!/usr/bin/env bash
# Install the Claude Code plugins that ~/.claude/settings.json enables, adding their marketplaces
# first. Called by the public install.sh in public-only mode, and by the private install.sh after
# the private settings.json has been linked (setup runs private install.sh after links).
# Disabled plugins (value false) are not installed; directory marketplaces whose path does not
# exist on this host (a project checkout) are skipped with a note.
. "$SETUP_ROOT/lib/common.sh"

settings="$HOME/.claude/settings.json"
qrun() { if dry; then run "$@"; else "$@" >/dev/null; fi; }
export PATH="$HOME/.local/bin:$PATH"
if ! have claude; then warn "claude not on PATH: plugins skipped"; exit 0; fi
if [ ! -f "$settings" ]; then skip "no $settings: no plugins to install"; exit 0; fi

marketplaces=$(claude plugin marketplace list --json 2>/dev/null || echo '[]')
plugins=$(claude plugin list --json 2>/dev/null || echo '[]')

# Plan as lines: "market NAME KIND SOURCE" (KIND github|directory|git|url) and "plugin ID".
plan=$(python3 - "$settings" "$marketplaces" "$plugins" <<'PY'
import json, os, sys
settings = json.load(open(sys.argv[1]))
have_m = {m["name"] for m in json.loads(sys.argv[2])}
have_p = {p["id"] for p in json.loads(sys.argv[3])}
builtin = {"claude-plugins-official": {"source": "github", "repo": "anthropics/claude-plugins-official"}}
extra = {k: v.get("source", {}) for k, v in settings.get("extraKnownMarketplaces", {}).items()}
want = [k for k, v in settings.get("enabledPlugins", {}).items() if v]
for m in sorted({p.split("@", 1)[1] for p in want if "@" in p}):
    src = extra.get(m) or builtin.get(m)
    if m in have_m:
        print("market-ok", m)
    elif not src:
        print("market-unknown", m)
    else:
        kind = src.get("source")
        val = src.get("repo") or src.get("path") or src.get("url") or ""
        print("market", m, kind, os.path.expanduser(val))
for p in want:
    print("plugin-ok" if p in have_p else "plugin", p)
PY
) || { warn "could not read $settings"; exit 1; }

declare -A blocked=()
while read -r verb a b c; do
  case "$verb" in
    market-ok) keep "claude marketplace $a" ;;
    market-unknown) warn "claude marketplace $a: no source in settings.json extraKnownMarketplaces"; blocked[$a]=1 ;;
    market)
      if [ "$b" = directory ] && [ ! -d "$c" ]; then
        skip "claude marketplace $a: directory $c absent on this host (project checkout)"; blocked[$a]=1
      elif qrun claude plugin marketplace add "$c"; then add "claude marketplace $a ($c)"
      else warn "claude marketplace add $c failed"; blocked[$a]=1; fi ;;
    plugin-ok) keep "claude plugin $a" ;;
    plugin)
      if [ -n "${blocked[${a#*@}]:-}" ]; then skip "claude plugin $a: marketplace unavailable"
      elif qrun claude plugin install "$a"; then add "claude plugin $a"
      else warn "claude plugin install $a failed (try it by hand: claude plugin install $a)"; fi ;;
  esac
done <<< "$plan"
exit 0
