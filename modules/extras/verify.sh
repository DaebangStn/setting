#!/usr/bin/env bash
. "$SETUP_ROOT/lib/common.sh"
. "$SETUP_MODULE_DIR/lib.sh"

if ! want vscode; then vskip "vscode (not in host key items)"
elif ! have code; then vskip "vscode extensions: code not installed"
else
  installed=$(code --list-extensions 2>/dev/null | tr 'A-Z' 'a-z')
  missing=()
  while IFS= read -r ext; do
    [ -n "$ext" ] || continue
    printf '%s\n' "$installed" | grep -qx "$(printf '%s' "$ext" | tr 'A-Z' 'a-z')" || missing+=("$ext")
  done < "$(module_file files/vscode/extensions.txt)"
  total=$(grep -c . "$(module_file files/vscode/extensions.txt)")
  if [ ${#missing[@]} -eq 0 ]; then ok "vscode: all $total listed extensions installed"
  else fail "vscode extensions missing: ${missing[*]}"; fi
fi

if ! want dconf; then vskip "dconf (not in host key items)"
elif ! gui; then vskip "dconf (no GUI session)"
else
  while IFS= read -r g; do
    f=$(module_file "files/dconf/$g.ini")
    [ -f "$f" ] || { fail "dconf group $g: no $f"; continue; }
    bad=(); n=0
    while IFS=$'\t' read -r path value; do
      n=$((n + 1))
      [ "$(dconf read "$path")" = "$value" ] || bad+=("$path")
    done < <(dconf_entries "$f")
    if [ ${#bad[@]} -eq 0 ]; then ok "dconf $g: $n keys as in the repo"
    else fail "dconf $g differs: ${bad[*]}"; fi
  done < <(dconf_groups)
fi

if want adb-unlock; then check "adb (for adb-unlock)" adb version; fi
if want claude-cred-switch; then check "claude-cred-switch parses" python3 -c 'import ast, sys; ast.parse(open(sys.argv[1]).read()); print(sys.argv[1])' "$HOME/.local/bin/claude-cred-switch"; fi
if want transcribe; then check "transcribe (uv script, faster-whisper + pyannote)" "$HOME/.local/bin/transcribe" --help; fi
if want ccswap; then
  if uv tool list 2>/dev/null | grep -q '^ccswap '; then ok "uv tool ccswap: $(uv tool list 2>/dev/null | grep '^ccswap ')"
  else fail "ccswap not installed as a uv tool"; fi
fi
if want qr; then
  if have qr; then ok "qr: $(command -v qr)"; else fail "qr missing"; fi
fi
if want github-mcp-server; then
  gms=$(command -v github-mcp-server || echo "$HOME/.local/bin/github-mcp-server")
  check "github-mcp-server" "$gms" --version
fi
if want kiro-cli; then
  kc=$(command -v kiro-cli || echo "$HOME/.local/bin/kiro-cli")
  check "kiro-cli" "$kc" --version
fi
if want kimi-code; then check "kimi-code" "$(kimi_bin)" --version; fi
verify_done
