# latex

Two things: the TeX Live set this workstation compiles documents with, and the TFormula layer
that turns the LaTeX Claude Code and Codex write into typeset images inside a herdr pane.
Absorbed from `herdr-setup` (LATEX.md); where its copies and the source machine differed, the
machine won.

## TeX Live

apt: `texlive-xetex texlive-latex-extra texlive-lang-cjk texlive-fonts-recommended
texlive-fonts-extra texlive-publishers texlive-bibtex-extra latexmk biber fonts-nanum` (the
distribution's current packages). `fonts-nanum` gives NanumMyeongjo for xeCJK documents
(`\setCJKmainfont{NanumMyeongjo}`, `\xeCJKsetup{CJKspace=true}` or Korean word spaces vanish).
verify.sh compiles exactly such a document with `latexmk -xelatex`.

## TFormula

```
TFormula (PTY proxy: finds TeX, renders it via MathJax, emits a Kitty image)
  -> herdr pane  (Ghostty core decodes it, re-emits it when experimental.kitty_graphics = true)
  -> herdr client
  -> outer terminal (must speak the Kitty graphics protocol: Ghostty, kitty, WezTerm)
```

- **Install from source, patched.** `git clone https://github.com/mikewang817/TFormula
  ~/.local/src/tformula` (upstream main = latest), `files/patch-tformula.sh` inserts the
  default-foreground patch into `src/screen.ts` by anchor, `npm ci && npm run build`, then
  `npm link` puts the `tformula` shim (a symlink to `dist/cli.js`) on npm's global PATH. The
  patch makes formulas render in the terminal's default foreground instead of the source cells'
  colour (otherwise a syntax-highlighted block paints them dark blue on dark). herdr-setup
  patched the npm registry package's `dist/` instead, which `npm update -g` reverted silently;
  the source checkout keeps the patch as a visible `git diff`.
- **Update:** `cd ~/.local/src/tformula && git stash && git pull && git stash pop` (or drop
  the change, pull, and re-run `setup install latex`, which re-patches and rebuilds), then
  `tformula cache clear`. If the anchor moved upstream, the patch script stops and says so.
- **Launchers** (links into `~/.local/bin`): `hrmath <agent>` runs an agent under TFormula with
  `TERM_PROGRAM=ghostty` (TFormula gates graphics on the terminal name) and `exec -a <agent>`
  (herdr detects a pane's agent by argv[0]; without it the pane reads as `node`); codex gets
  `--no-daemon` (its shared daemon inherits a stale pane context). `--min-readable-scale 0.3`
  (override `HRMATH_MIN_SCALE`). `hrclaude` / `hrcodex` are the explicit forms. `hrtf` switches
  a running agent in this pane between wrapped and unwrapped, resuming the same session.
  `kittyprobe.py` prints the raw terminal replies (Kitty graphics, DA, OSC 10/11).
- **Shell wrappers** (`claude()` / `codex()` routing through `hrmath`, `HRMATH_AGENTS`) belong to
  the `shell` module; this module only provides `hrmath`.

### Dormant on the source machine

The source machine keeps TFormula installed but off: `HRMATH_AGENTS=0` in the shell and
`experimental.kitty_graphics = false` in the herdr config. verify.sh reports that state as a
skip line, not a failure. To turn it on: set `kitty_graphics = true` in the herdr config,
`herdr server reload-config`, and use `hrmath claude` / `hrtf on` or set `HRMATH_AGENTS=1`.

## Host keys (`[module.latex]`)

| key | default | meaning |
|---|---|---|
| `tformula` | `true` | `false` installs TeX Live only |

## Render check (by hand)

Run inside a herdr pane, on a TTY (TFormula disables itself when stdout is redirected):
`kittyprobe.py` should print `kitty graphics SUPPORTED`; `printf '$$\nE = mc^2\n$$\n' > /tmp/f.tex;
hrmath --debug sh -c 'cat /tmp/f.tex; sleep 4'` should log `math=true` and a `rendered ...px`
line. herdr-setup's `verify.sh` sections 4-7 did this; it needs a TTY that `setup verify` does
not have.

Known failure modes: `docs/CAVEATS.md` 1-12.
