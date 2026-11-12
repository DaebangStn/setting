#!/bin/sh
# Make TFormula render formulas in the terminal's default foreground.
#
# Without this the image inherits the colour of the source *cells*, so a syntax-highlighted
# LaTeX block in an agent TUI paints the formula in the highlighter's colour -- dark blue on a
# dark background, unreadable (docs/CAVEATS.md 3).
#
# Patches the SOURCE checkout (src/screen.ts) by anchor, not by line numbers, so it survives
# upstream edits around the spot; the caller rebuilds dist/ afterwards. Idempotent.
# usage: patch-tformula.sh <tformula checkout>     exit 0 patched or already, 1 anchor lost
set -eu
TARGET="${1:?usage: patch-tformula.sh <tformula checkout>}/src/screen.ts"
[ -f "$TARGET" ] || { echo "not found: $TARGET" >&2; exit 1; }
if grep -q 'LOCAL PATCH: render formulas in the terminal' "$TARGET"; then
  echo "already patched: $TARGET"
  exit 0
fi
TARGET="$TARGET" python3 - <<'PY'
import os, pathlib
p = pathlib.Path(os.environ["TARGET"])
s = p.read_text()
anchor = """          renderColors = {
            foreground: currentPresentation.foreground,
            background: currentPresentation.background
          };
        }
"""
n = s.count(anchor)
if n != 1:
    raise SystemExit(f"anchor found {n} times (want 1) -- tformula changed; patch {p} by hand")
patch = """        // LOCAL PATCH: render formulas in the terminal's default foreground.
        // Upstream takes the colour of the source *cells*, so a syntax-highlighted
        // LaTeX block in an agent TUI paints the image in the highlighter's colour
        // (dark blue on a dark background, effectively invisible). Normalised here,
        // before the fingerprint, so the cache key matches what is drawn.
        renderColors = { ...renderColors, foreground: this.#capabilities.foreground };
"""
p.write_text(s.replace(anchor, anchor + patch))
print("patched", p)
PY
