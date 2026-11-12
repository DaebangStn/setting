#!/usr/bin/env bash
# latex: xelatex compiles a Korean (xeCJK + NanumMyeongjo) document; TFormula resolves, runs and
# carries the colour patch; the launchers parse. Read-only (the compile runs in a temp dir).
# The render chain itself (Kitty graphics through herdr) needs a TTY inside a herdr pane: see
# README "Render check".
. "$SETUP_ROOT/lib/common.sh"

export PATH="$HOME/.local/bin:$PATH"
for t in xelatex latexmk biber; do
  if p=$(command -v "$t"); then ok "$t present: $p"; else fail "$t missing"; fi
done
if fc-list 2>/dev/null | grep -qi 'NanumMyeongjo'; then ok "font NanumMyeongjo installed"
else fail "font NanumMyeongjo missing (fonts-nanum)"; fi

if quick; then
  vskip "xelatex compile (quick mode)"
else
  tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
  cat > "$tmp/t.tex" <<'EOF'
\documentclass{article}
\usepackage{fontspec}
\usepackage{xeCJK}
\setCJKmainfont{NanumMyeongjo}
\xeCJKsetup{CJKspace=true}
\begin{document}
한국어 띄어쓰기 확인 $E = mc^2$
\end{document}
EOF
  if (cd "$tmp" && timeout 120 latexmk -xelatex -interaction=nonstopmode -halt-on-error t.tex >/dev/null 2>&1) \
     && [ -s "$tmp/t.pdf" ]; then
    ok "latexmk -xelatex compiled a xeCJK + NanumMyeongjo document ($(stat -c %s "$tmp/t.pdf") bytes PDF)"
  else
    fail "xelatex compile failed: $(grep -m1 '^!' "$tmp/t.log" 2>/dev/null)"
  fi
fi

case "$(cfg_get tformula true)" in
  False|false|0) vskip "TFormula: host file sets tformula = false"; verify_done ;;
esac

export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
# shellcheck disable=SC1091
[ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh" >/dev/null 2>&1
SRC="$HOME/.local/src/tformula"
if shim=$(command -v tformula 2>/dev/null); then
  cli=$(readlink -f "$shim")
  case "$cli" in
    *.js) ok "tformula shim resolves to $cli (hrmath needs a .js target)" ;;
    *) fail "tformula shim resolves to $cli, not a .js file: hrmath falls back to npm root" ;;
  esac
  check "tformula runs" timeout 20 tformula --version
  if grep -q 'foreground: this.#capabilities.foreground' "$(dirname "$cli")/screen.js" 2>/dev/null; then
    ok "colour patch built into $(dirname "$cli")/screen.js"
  else
    fail "colour patch missing from the build: formulas take the highlighter's colour (CAVEATS 3)"
  fi
else
  fail "tformula not on PATH (expected npm link of $SRC)"
fi

check "hrmath, hrclaude, hrcodex parse as shell" sh -c \
  'for f in hrmath hrclaude hrcodex; do bash -n "$HOME/.local/bin/$f" || exit 1; done; echo ok'
check "hrtf and kittyprobe.py parse as Python" python3 -c \
  'import ast,sys; [ast.parse(open(f).read()) for f in sys.argv[1:]]; print("ok")' \
  "$HOME/.local/bin/hrtf" "$HOME/.local/bin/kittyprobe.py"

# herdr only re-emits pane images when experimental.kitty_graphics = true. Reported, not judged:
# this host may keep TFormula dormant on purpose (see README).
hcfg=${XDG_CONFIG_HOME:-$HOME/.config}/herdr/config.toml
if grep -qE '^\s*kitty_graphics\s*=\s*true' "$hcfg" 2>/dev/null; then
  ok "herdr experimental.kitty_graphics = true (formula images reach the client)"
else
  vskip "herdr experimental.kitty_graphics is not true: formula images are not re-emitted (TFormula dormant)"
fi

verify_done
