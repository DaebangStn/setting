# Caveats

Ported from `herdr-setup` (entries 1-12, H1-H3) and extended for this repo (H4, A1-A3, 13).
Module docs: `modules/herdr`, `modules/latex`, `modules/agents`.

Everything here is known, measured, and deliberately left in place. Nothing is a
mystery to be rediscovered — the point of this file is that when one of these
surfaces, you recognize it in one line instead of spending an afternoon on it.

They are ordered by how likely you are to hit them.

The dangerous property they share is that **most of them fail quietly**: the
setup keeps half-working, so the symptom does not point at the cause. That is why
each entry below leads with the symptom.

---

## 1. A formula renders with pieces missing → Markdown ate the `=` line

**Cause.** Not TFormula. An agent renders its own Markdown *before* the text
reaches the terminal, and Markdown has a setext heading rule: a line containing
only `=` turns the paragraph above it into a level-1 heading and is consumed. So a
display block written like this

```
$$
P(\mathrm{overflow}\mid\mathrm{NaN})
=
\frac{17}{17}
=
1
$$
```

reaches the screen as a heading with the `=` lines *deleted*. TFormula then
faithfully renders the mutilated LaTeX. Recorded in `tformula history` as:

```
P(\mathrm{overflow}\mid\mathrm{NaN})\n\n\frac{17}{17}\n\n1
```

The tell is in the cells: the affected lines carry `ESC[1m ESC[4m` (bold +
underline, i.e. heading styling) and a `# ` prefix, and the `=` lines are blank.
`-` has the same problem — it is the level-2 setext underline.

**Why it does not reproduce in a bare shell.** `cat`ing the same block through
`hrmath` renders it perfectly, because there is no Markdown renderer in the path.
Multi-line bodies, nested-looking sub-formulas, and slow streaming were all tested
this way and all came back intact. The corruption needs an agent's Markdown stage.

**Fix.** A source-formatting rule, so it lives in the agents' instruction files:
keep the formula body on a single line and use `\\` for breaks inside the
formula. It lives in the shared agent instructions (agents module, private overlay).

## 2. Scrolled-back formulas show as raw TeX → the images were dropped, not corrupted

**This is the one most likely to look like a bug and not be one.** The raw TeX
always stays in the cell layer underneath the image, so when an image is dropped
the source reappears, intact. Nothing is lost; nothing is broken.

What decides whether an image survives, measured from the debug log:

```
[tformula] rendered explicit formula at normal:0:0 (1476x114px, fit 1.000)
[tformula] terminal text clear retained normal scrollback formula images   <- pushed 60 lines up
[tformula] terminal clear forgot normal formula images                     <- ran `clear`
```

- **Plain shell, normal buffer:** scrollback **keeps** the images. Scroll up and the
  rendered formula is still there. herdr cooperates — it clips placements against
  the scrollback offset.
- **An explicit `clear`:** images are forgotten.
- **Alternate screen:** forgotten on clear too —
  `alternate-screen clear forgot alternate formula images`.

Agent TUIs are the alternate-screen case, and they repaint their region on every
turn and repaint everything when you scroll. So in an agent conversation, expect
**only the freshest formula to be an image**; older ones revert to source. What
looks like the newest ones rendering and the older ones failing is one mechanism,
not two.

**Who actually drops it.** Not the agent, and not TFormula either. The agent only
emits the escape — `ED 2`/`ED 3`, or an alternate-screen switch (`DECSET 1049` on
entry, `1047` on exit). **Ghostty** is what deletes the pixels: its ED
implementation discards all Kitty image data for the active screen. TFormula
watches the same sequence go past and clears its own bookkeeping to match
(`screen.js:1433`), because a retained id would become a zombie whose later `a=p`
fails with `ENOENT`. Hence the log says `forgot`, not `deleted` — it is reconciling
with a deletion someone else performed.

That is also why this is the opposite of caveat 9's stale overlay: here a clear
happened and the image is gone; there no clear happened, so the image stayed while
the text beneath it changed.

**Fix.** None, and none is needed. Image lifetime is tied to a screen the TUI owns.
Confirm it is this and not real corruption by checking the source text: if the
delimiters and every character are present (no `# ` prefix, no missing `=`; compare
caveat 1), it simply has not been re-rendered.

**Not isolated:** exactly which repaints or clears codex and Claude Code issue, and
when. The observed pattern is consistent with the log lines above, but the precise
trigger was never pinned down.

## 3. Formulas turn blue again → the TFormula colour patch is gone

**Cause.** The formula image inherits the colour of the source *cells*. A
syntax-highlighted LaTeX block in an agent TUI therefore paints the formula in the
highlighter's colour — dark blue on a dark background, effectively invisible.
`modules/latex/files/patch-tformula.sh` normalizes it to the terminal's default
foreground in the source checkout (`~/.local/src/tformula/src/screen.ts`), and the
build carries it into `dist/screen.js`:

```js
renderColors = { ...renderColors, foreground: this.#capabilities.foreground };
```

Ways to lose it:
- `npm install -g tformula` / `npm update -g tformula` replaces the `npm link` of the
  patched checkout with the registry package, unpatched. (herdr-setup patched that
  registry package's `dist/` in place, so every update reverted it silently.)
- `git checkout .` / `git reset --hard` in the checkout, then a rebuild.

**Fix.** `setup install latex`: re-patches by anchor, rebuilds, re-links, clears the
formula cache (renders keyed under the old colours would be reused). `setup verify latex`
names the missing patch. If upstream moved the anchor, the patch script stops and says so;
patch `src/screen.ts` by hand where `renderColors` is assigned before the fingerprint.

**What an upstream fix would look like.** Render proxy-path formulas in the terminal
default foreground, or expose an option. The reader path already does the right thing;
only the proxy path takes the source colour.

## 4. Formulas render but the pane is missing from the sidebar → argv[0] detection changed

**Cause.** herdr identifies a pane's agent from the foreground process's
**`argv[0]`**, not `comm` — measured: `exec -a claude sleep 300` is detected as
Claude. It enumerates only the pane's foreground process group and does not
descend into TFormula's inner pty. `hrmath` depends on that:

```sh
exec -a "$kind" node "$TFORMULA_CLI" --min-readable-scale "$MIN_SCALE" "$kind" "$@"
```

Without the spoof the pane reads as `node .../tformula` and never appears in
`herdr agent list`, which costs the sidebar entry, `hrname`, working/idle state,
`herdr agent prompt/wait`, and notifications.

**This is observed behavior, not a documented herdr contract.** If herdr starts
matching `comm` or the executable path, it breaks.

**Fix.** Drop `exec -a` from `hrmath` — and accept that detection under a PTY
proxy is then unrecoverable, because both alternatives were measured and neither
works:

- Manifest `aliases` are *kind* aliases used for manifest lookup, not process
  names, and the kind list is compiled into the binary. Local overrides do load
  from `~/.config/herdr/agent-detection/<id>.toml`, but they freeze remote rule
  updates for that agent and cannot help here.
- `herdr pane report-agent` registers a pane well enough for `agent list`, the
  sidebar, `rename`, `get`/`wait`/`focus` — but `agent prompt` and `send-keys`
  re-verify the foreground process and fail with `agent_not_ready`. Driving the
  lifecycle from agent hooks cannot restore the input path.

Filing a herdr feature request is not currently possible: it has no public issue
tracker.

## 5. Formulas stop rendering entirely from Windows → ConPTY is back in the path

**Cause.** `wezterm → wsl.exe → ssh` routes through **ConPTY**, which is not a
pipe but a terminal emulator: it parses the stream, keeps its own screen buffer,
and re-serializes. Unknown APC sequences are dropped and DA/DSR queries are
answered by ConPTY itself, so the capability probe never reaches WezTerm.
`enable_kitty_graphics` changes nothing, because the sequences never arrive.

**How to recognize it in one command.** `kittyprobe.py` (latex module) prints the raw
replies:

| | Primary DA | OSC 10/11 | kitty `a=q` |
|---|---|---|---|
| through ConPTY | `ESC[?61;6;7;22;23;24;28;32;42c` | no reply | no reply |
| real WezTerm | `ESC[?65;4;6;18;22c` | answers | `OK` |

**Fix.** Use WezTerm's built-in SSH client (the `latex` module README; herdr-setup's LATEX.md step 1 has the `.wezterm.lua`), which bypasses both
WSL and ConPTY.

## 6. Formulas stay as raw TeX → fitted scale below the floor

**Cause.** TFormula keeps a formula as raw TeX when it would render below
`--min-readable-scale` (default 0.4) of natural size. On a 4K screen a cell is
~18x38px and an ordinary one-line formula lands at ~0.398 — just under. The log
line is explicit:

```
[tformula] kept raw TeX at normal:0:0: fitted scale 0.398 is below 0.400
```

**Fix.** `hrmath` already defaults it to 0.3. Override per run with
`HRMATH_MIN_SCALE`.

**Not to be confused with caveat 2**, which has the same symptom. This one never
rendered — the log says `kept raw TeX`. That one rendered and the image was later
dropped, so the log has a matching `rendered` line.

## 7. Display formulas look too small → the image is bounded by the source's cell rectangle

**Cause.** TFormula bounds the rendered image to the cell rectangle the source
text occupies, so a one-line `$$...$$` gets a single row of height and the glyphs
end up smaller than the terminal's own text. Measured (cell 18x38px):

| source | rendered |
|---|---|
| `$$E = mc^2$$` on one line | `1836x38px` (1 row) |
| `$$` / `E = mc^2` / `$$` on three lines | `1836x114px` (3 rows) |

`--scale` cannot fix it — the box is unchanged and only the fitted ratio drops.
It is also capped at 2:

```
scale 1.0 -> 1836x38px, fit 1.000
scale 1.5 -> 1836x38px, fit 0.732
scale 2.0 -> 1836x38px, fit 0.549
```

**Fix.** A source-formatting rule, which is why it lives in the agents'
instruction files: display delimiters go on their own lines. See
the shared agent instructions (agents module).

**What an upstream fix would look like.** Let a display formula claim more rows
than its source occupies, or expose a minimum row count.

## 8. An inline formula "does not render" → several `$...$` on one line got merged

**Cause.** TFormula joins several dollar-delimited spans on a single line into one
formula and wraps the text between them in `\text{}`. MathJax has no CJK glyphs,
so the result renders broken. Observed — this source line:

```
인라인 테스트: $E = mc^2$, 그리고 ( \gamma = 1/\sqrt{1 - v^2/c^2} ).
```

was recorded in `tformula history` as a *single* inline formula:

```
E = mc^2\text{, 그리고 }\gamma = 1/\sqrt{1 - v^2/c^2}
```

So there is no standalone `E = mc^2` image, and the merged blob has unrenderable
glyphs in the middle. Relevant code: `dollarDelimiterPositions()`
(`detect.js:550`) and `dollarDelimitedSegments()` (`detect.js:564`).

**Fix.** At most one inline `$...$` per line, and never mixed with CJK prose — put
formulas in separate display blocks. Encoded in the agents' instruction files.

## 9. A tiny formula image sitting on top of unrelated text

**Cause, part one: over-eager inference.** TFormula infers inline math from text
that was never meant as math. Anything shaped like a fraction or an expression
qualifies. Recorded from ordinary agent output:

```
display=False | conf=inferred | 2/3
display=False | conf=inferred | 1/3
display=False | conf=inferred | study_root / "control.json", {"mode": "run", ...}
display=False | conf=inferred | \mathbf{r},t\text{ =}
display=False | conf=inferred | ↓
```

**Part two: the placement goes stale.** No clear happens, so neither Ghostty nor
TFormula drops the image (contrast caveat 2, where a clear *does* happen and the
image is correctly discarded). The text underneath is then replaced by something
else and the image stays put. Observed: a typeset `2/3` sitting over the middle of

```
MCP startup interrupted. The following servers were not initialized: serena
```

covering the `ed. T`, so the line read `...tup interrupt` `[2/3]` `he following`.
`#placementIsVisible` tracks whether a placement is still in the viewport, but not
whether the characters it was anchored to are still the same characters.

Narrow panes make it worse: a wrapped display formula gives the inference engine
more fragments to chew on.

**Fix.** Nothing configurable — there is no flag to require explicit delimiters and
skip inferred math, which is what would actually solve it. Wider panes help; so does
scrolling or clearing the pane to flush a stray that is already stuck.

## 10. Formulas look chewed or partially erased in WezTerm

**Cause.** WezTerm implements the Kitty graphics protocol only partially: it maps
an image to cells at placement time, so text later drawn over those cells punches
through it. An agent TUI redraws constantly, so formulas get eaten. kitty and
Ghostty do not behave this way. Upstream:
[wezterm#3817](https://github.com/wezterm/wezterm/issues/3817).

**Fix.** None on our side. This is why local Ghostty is the recommended setup and
WezTerm is only the remote route.

## 11. A render check reports `math=false` on a working setup → stdout was redirected

**Cause.** TFormula gates on `isTTY` and needs the terminal to answer the
cell-size query, so running a render check with output redirected or piped (as
`setup verify` does) makes it fail in a way that looks exactly like a broken
terminal. That is why `setup verify latex` does not render; the latex README's
"Render check" is done by hand.

**Fix.** Run it bare, from a herdr pane.

## 12. One pane's background is oddly tinted — root cause unidentified

**Cause.** An app inside that pane set a default background via OSC 11 and never
reset it. herdr tracks that per pane and carries it to the client
(`has_transient_default_color_override`, `parse_default_color_events`,
`write_host_default_color`), which is why it is invisible to
`herdr pane read --format ansi` — that shows only cell SGR — and why it is
unrelated to agent state. Verified both directions in a scratch pane:

```
printf '\033]11;#3a3a2a\033\\'  -> pane answers  ]11;rgb:3a3a/3a3a/2a2a\
printf '\033]111\033\\'         -> no reply, back to baseline
```

**Still unknown:** which app set it. Not every codex pane was tinted, so it was
most likely a leftover from something that set the background and exited without
resetting, rather than codex itself. It has not recurred since being cleared.

**Fix.** Reset it with `printf '\033]111\033\\'`. If an agent is running in that
pane, write to the pty **slave** instead — that appears as app output and never
reaches the agent's stdin:

```sh
herdr pane process-info --pane <pane_id>   # -> foreground pid
ls -l /proc/<pid>/fd/0                     # -> /dev/pts/N
printf '\033]111\033\\' > /dev/pts/N
```

No config key disables the behavior; `[theme.custom]` only affects herdr's own UI
colors.

---

---

# herdr layer

Entries 1-12 are the LaTeX chain. These are about the herdr layer itself, and
they share the same quiet-failure property: nothing errors, a copy just stops
matching its source.

## H1. An agent follows an old herdr API → the skill copy went stale

**Symptom.** An agent calls a flag that no longer exists, or misses one that
does. `herdr --version` moved; the skill file in its skills directory did not.

**Cause.** `herdr --skill` is shipped inside the binary, so `herdr update`
changes it. A hand-made copy under `~/.claude/skills/` or `~/.codex/skills/`
does not follow, and `herdr integration status` will not warn you — it tracks
the state hooks only and never looks at the skill.

**Fix.** `hrskill` after every `herdr update`; `hrskill --check` in a script
(exit 1 when stale). The install stores the file once at
`~/.local/share/herdr/SKILL.md` and symlinks both agents at it, so there is
nothing left to sync by hand.

**Do not** hand-edit the skill to trim or extend it — `hrskill` overwrites it,
and maintaining a fork of vendor text costs more than it saves. Put local rules
in `~/.config/agent-global/instructions.md`.

## H2. Only one agent obeys a rule you just added → the symlink was replaced

**Symptom.** Claude follows a new instruction, Codex ignores it (or the reverse).

**Cause.** `~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md` and
`~/.config/agent-global/instructions.md` are symlinks to one repo file (agents module,
private overlay). An editor or tool that saves by writing
a temp file and renaming it over the target replaces the symlink with a regular
file, and from then on that agent reads its own private copy.

**Fix.** `setup status agents` shows the path as `differs` instead of `ok`. Merge
anything worth keeping into the repo file (`setup adopt agents --take-live` copies the
live one in), or `setup adopt agents --replace` to relink. See also A1.

Appending is safe: `cat >> ~/.claude/CLAUDE.md` follows the link and writes
through to the canonical file. It is only atomic-replace saves that break it.

## H3. Splits open in the wrong directory → a keys.command lost its key

**Symptom.** `prefix %` splits into the pane's cwd instead of the workspace's.

**Cause.** herdr's built-in action always wins over a `[[keys.command]]` on the
same key, so `config.toml` releases `split_vertical`/`split_horizontal` to `""`
and rebinds them to `hrdir`. Restoring a default or letting a config merge put
the built-in binding back silently takes the key away from `hrdir`.

**Fix.** `setup verify herdr` checks for the `hrdir` bindings. The `alt`
variants (`prefix alt+v`, `prefix alt+-`) are the intentional pane-cwd escape
hatch — use those when you want the old behavior.

---

## H4. The sidebar state lags or a hook errors after `herdr update` → integrations outdated

**Symptom.** `herdr integration status` says `outdated (v7 < v10)`. Observed on the
source machine on 2026-11-12 for claude, codex and kimi after herdr moved to 0.9.3,
together with a stale stored skill (H1): `herdr update` refreshes neither.

**Fix.** `setup install herdr` (runs `herdr integration install <kind>` for each
outdated one and `hrskill`). `herdr integration install claude` edits
`~/.claude/settings.json`; that file is a link into the private repo, so the edit
shows up there as a git diff (A2).

---

# Linked configs (agents module)

## A1. A linked config became a regular file → the tool saved by replacing it

**Symptom.** `setup status` shows `~/.claude/settings.json`, `~/.codex/config.toml`,
`~/.codex/rules` or a `CLAUDE.md`/`AGENTS.md` as `differs` instead of `ok`; edits
stop reaching the repo.

**Cause.** A program that saves by writing a temp file and renaming it over the
path replaces the symlink with a regular file. Claude Code and Codex both rewrite
their configs at runtime (plugin toggles, trusted projects, approved commands).
Tested 2026-11-12 with a throwaway home: Claude Code 2.1.322 (`claude plugin
marketplace add` + `claude plugin install --scope user`) and Codex 0.167 (`codex mcp
add`, with `CODEX_HOME`) both **write through** the symlink; the link survived and the
repo file received the change. If a later version starts replacing the file, this
entry's symptom appears.

**Fix.** `setup adopt agents --take-live` copies the live content into the repo and
relinks. If one tool keeps replacing its file, split that file (repo base + a
machine-local file the tool owns) instead of linking it.

## A2. A git diff in the private repo nobody typed → a tool wrote through a link

**Expected, not a bug.** `herdr integration install claude` rewrites its SessionStart
entry in `settings.json`; `claude plugin install` writes `enabledPlugins`; Codex adds
trusted projects and rules. `setup status` lists them as local edits. Review and
commit, or `git checkout` the file to drop them. Nothing auto-commits.

## A3. `setup install agents` stops at `settings.json exists and differs` on a fresh machine

**Cause.** Something created `~/.claude/settings.json` before the agents module linked
it: a first `claude` start, or herdr's integration install run by hand before
`setup install agents`. The module refuses to overwrite a live file.

**Fix.** Look at the diff `setup` prints; usually it is a default file worth nothing:
`setup adopt agents --replace` (the live file is kept under `~/.local/state/setup-backups/`). Order is
why the herdr module depends on agents, and why Claude plugins are installed only
after the link (the private install.sh).

---

# LaTeX layer, added

## 13. hrmath runs, formulas never appear → herdr's kitty_graphics is off

**Cause.** herdr re-emits a pane's Kitty images to the client only with
`[experimental] kitty_graphics = true`. The source machine has it `false` (and
`HRMATH_AGENTS=0` in the shell): TFormula is installed but dormant on purpose.
TFormula itself still says `math=true`, because herdr's pane terminal answers the
graphics query; the images just never leave the server.

**Fix.** Set it `true` in `~/.config/herdr/config.toml` (the herdr module's file),
`herdr server reload-config`. `setup verify latex` prints the current state.

---

## Scope limits, not bugs

- **The `claude`/`codex` wrappers are zsh.** They are the `shell` module's fragment;
  bash and fish users port them by hand.
- **The outer terminal is never configured by the latex module.** It is a human choice
  and the one link that silently kills everything; the latex README says what is
  required.
- **The Ghostty config** (palette, quick terminal) is the `terminal` module's, not
  this layer's.
- **herdr's `kitty_graphics` is flagged experimental** by herdr itself. A herdr
  update could change its behavior.
