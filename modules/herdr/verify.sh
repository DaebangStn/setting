#!/usr/bin/env bash
# herdr: binary runs, config parses, helpers resolve, skill stored once and linked, integrations
# current, listed plugins installed. Read-only. (Links themselves are checked by `setup`.)
. "$SETUP_ROOT/lib/common.sh"

export PATH="$HOME/.local/bin:$PATH"
cfg=${XDG_CONFIG_HOME:-$HOME/.config}/herdr/config.toml

check "herdr runs" herdr --version
check "herdr config parses" herdr config check

for h in hr hrwho hrname hrdir hrdrop hrskill; do
  if p=$(command -v "$h"); then ok "$h on PATH: $p"; else fail "$h not on PATH (~/.local/bin)"; fi
done
check "hr prints the cheat sheet" sh -c 'hr | grep -m1 "herdr helpers"'
for py in hrwho hrname hrdir; do
  check "$py parses as Python" python3 -c 'import ast,sys; ast.parse(open(sys.argv[1]).read()); print("ok")' \
    "$HOME/.local/bin/$py"
done

if grep -q 'hrdir tab' "$cfg" 2>/dev/null; then ok "prefix c/%/\" bound to hrdir (splits open at the workspace dir)"
else fail "hrdir not bound in $cfg: splits inherit the pane cwd (CAVEATS H3)"; fi
if grep -qE '^\s*host_cursor\s*=\s*"drawn"' "$cfg" 2>/dev/null; then ok 'ui.host_cursor = "drawn"'
else fail 'ui.host_cursor is not "drawn": the cursor blinks in the outer terminal'; fi

check "herdr skill stored once and linked (hrskill --check)" hrskill --check

status=$(herdr integration status 2>/dev/null)
for kind in claude codex kimi; do
  line=$(printf '%s\n' "$status" | grep -E "^$kind: " | head -n1)
  case "$line" in
    "$kind: current"*) ok "integration $line" ;;
    "$kind: not installed"*) vskip "integration $kind not installed" ;;
    "") vskip "integration $kind: not reported" ;;
    *) fail "integration $line -- refresh: herdr integration install $kind" ;;
  esac
done

plugins=$(cfg_list plugins)
if [ -n "$plugins" ]; then
  installed=$(herdr plugin list 2>/dev/null)
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    if l=$(printf '%s\n' "$installed" | grep "\[github:$p@"); then
      ok "plugin $p: $(printf '%s' "$l" | sed 's/^- //; s/ \[github.*//')"
    else fail "plugin $p not installed"; fi
  done <<< "$plugins"
else
  vskip "plugins: none listed in the host file"
fi

if gui; then
  for t in xdotool wmctrl; do
    if have "$t"; then ok "$t present (hrdrop)"; else fail "$t missing: hrdrop cannot find its window"; fi
  done
else
  vskip "hrdrop tools: no GUI session"
fi

verify_done
