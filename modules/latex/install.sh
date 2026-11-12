#!/usr/bin/env bash
# latex: the TeX Live set this workstation uses, and TFormula built from its upstream source with
# the default-foreground patch (files/patch-tformula.sh), linked onto npm's global PATH.
# hrmath / hrclaude / hrcodex / hrtf / kittyprobe.py are links, made by `setup` after this script.
. "$SETUP_ROOT/lib/common.sh"

# ---- TeX Live ------------------------------------------------------------------
# fonts-nanum: NanumMyeongjo for xeCJK documents (\setCJKmainfont{NanumMyeongjo}).
apt_install texlive-xetex texlive-latex-extra texlive-lang-cjk texlive-fonts-recommended \
  texlive-fonts-extra texlive-publishers texlive-bibtex-extra latexmk biber fonts-nanum

# ---- TFormula --------------------------------------------------------------------
case "$(cfg_get tformula true)" in
  False|false|0) skip "TFormula: host file sets tformula = false"; exit 0 ;;
esac

export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
# shellcheck disable=SC1091
[ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh" >/dev/null 2>&1
for t in node npm git; do
  have "$t" || { warn "TFormula needs $t (toolchains module: node via nvm; base: git); skipped"; exit 0; }
done

SRC="$HOME/.local/src/tformula"
REPO=https://github.com/mikewang817/TFormula
PATCH=$(module_file files/patch-tformula.sh)
MARK='foreground: this.#capabilities.foreground'

if [ -d "$SRC/.git" ]; then
  keep "TFormula checkout $SRC ($(git -C "$SRC" log -1 --format='%h %cs' 2>/dev/null)); update: see README"
else
  run git clone --quiet "$REPO" "$SRC" && add "TFormula cloned to $SRC (upstream main)"
fi

if dry && [ ! -d "$SRC" ]; then
  printf '  .  would run: sh %s %s; npm ci; npm run build; npm link\n' "$PATCH" "$SRC"
  exit 0
fi

if grep -q 'LOCAL PATCH: render formulas in the terminal' "$SRC/src/screen.ts" 2>/dev/null; then
  keep "TFormula source patched (default foreground)"
else
  run sh "$PATCH" "$SRC" || { warn "TFormula patch failed (upstream changed): fix $PATCH"; exit 1; }
  add "TFormula source patched"
fi

if grep -q "$MARK" "$SRC/dist/screen.js" 2>/dev/null && [ -x "$SRC/dist/cli.js" ]; then
  keep "TFormula built ($SRC/dist)"
else
  if dry; then run sh -c "cd $SRC && npm ci && npm run build"
  else
    (cd "$SRC" && npm ci --no-audit --no-fund --loglevel=error && npm run --silent build) \
      || { warn "TFormula build failed in $SRC"; exit 1; }
    add "TFormula built ($SRC/dist)"
    tf_cache_clear=1
  fi
fi

shim=$(command -v tformula 2>/dev/null || true)
if [ -n "$shim" ] && [ "$(readlink -f "$shim")" = "$(readlink -f "$SRC/dist/cli.js")" ]; then
  keep "tformula on PATH -> $SRC/dist/cli.js"
else
  if dry; then run sh -c "cd $SRC && npm link"
  else
    (cd "$SRC" && npm link --no-audit --no-fund --loglevel=error >/dev/null) \
      || { warn "npm link failed in $SRC"; exit 1; }
    add "tformula linked onto npm's global PATH ($(npm root -g)/tformula -> $SRC)"
  fi
fi

# Renders cached under the old colours would be reused after a (re)build.
if [ "${tf_cache_clear:-0}" = 1 ]; then
  tformula cache clear >/dev/null 2>&1 && add "tformula cache cleared"
fi
exit 0
