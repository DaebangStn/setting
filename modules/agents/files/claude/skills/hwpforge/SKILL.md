---
name: hwpforge
description: Read, edit, convert or create Korean Hangul word-processor documents (.hwp / .hwpx) with the `hwpforge` CLI — inspect structure, read text or tables, fill 누름틀 fields, edit table cells, insert/delete paragraphs, Markdown <-> HWPX, HWP -> HWPX, HWPX/HWP -> PDF. Use whenever a task touches a .hwp or .hwpx file.
---

# hwpforge (HWP / HWPX)

CLI: `hwpforge` (v0.19.1, `~/.cargo/bin/hwpforge`, built from https://github.com/ai-screams/HwpForge).
Update: `cargo install --locked --git https://github.com/ai-screams/HwpForge hwpforge-bindings-cli --force`.

## Rules

- Add `--json` to every command and read the JSON (`code` field on errors).
- Never overwrite the source. Write edits to a new `.hwpx` (`-o`); `.hwp` output is impossible.
- After every edit: `hwpforge diff <base> <out> --json` (only the intended delta?) and `hwpforge validate <out> --json`
  (exit 0 valid, 3 invalid verdict, 1/2 errors).
- Edits on a `.hwp` source: convert first (`convert-hwp5`) and edit the `.hwpx`; editing the `.hwp` directly needs
  `--accept-conversion-loss`, and HWP5 conversion can drop content — check `audit-hwp5` or the convert warnings.
- Korean file names copied from macOS / sshfs may be NFD: a typed path gives FILE_NOT_FOUND. Pass the path by glob
  (`for f in *.hwp; do hwpforge outline "$f"; done`) or from `ls` output.
- `{section, para}` indices go stale after structural edits: re-run `outline` after each insert/delete.

## Workflow

```bash
hwpforge convert-hwp5 in.hwp -o in.hwpx --json      # .hwp -> .hwpx (keeps line layout cache for to-pdf)
hwpforge outline in.hwpx --json                      # headings, tables (ordinal + grid dims), fields, bookmarks
hwpforge to-md in.hwpx -o <dir> --mode lossy         # readable whole-document text
hwpforge read in.hwpx --table 2 --json               # one table as grid; or --section 0 --paras 3..9; or --field NAME
hwpforge fields in.hwpx --json                       # 누름틀 names and fillability
```

## Edits (all-or-nothing, untouched bytes preserved)

```bash
hwpforge fill in.hwpx --set 성명=홍길동 --set 날짜=2026-11-04 -o out.hwpx --json
hwpforge set-cell in.hwpx --table 2 --at 3,1 --text "..." -o out.hwpx --json      # or --right-of LABEL / --below LABEL
hwpforge set-cell in.hwpx --table 2 --map cells.json -o out.hwpx --json           # batch (JSON array of CellSpec)
hwpforge insert-para in.hwpx --section 0 --anchor 12 --text "line 1" --text "line 2" -o out.hwpx --json   # --before
hwpforge delete-para in.hwpx --section 0 --index 12 --index 13 -o out.hwpx --json
```

- Placeholders without fields (checkboxes, `(   )`, date blanks): `stamp-plan --json` -> give every candidate an action
  (`{"field":{"name":"…"}}` or `"ignore"`) in a map -> `stamp --map map.json -o out.hwpx` -> `fill`.
- Larger rewrites: `to-json -o doc.json` -> edit -> `from-json doc.json --base in.hwpx -o out.hwpx`
  (or `patch base.hwpx section.json --section N -o out.hwpx`). `hwpforge schema` prints the JSON schema.

## Create / export

```bash
hwpforge convert doc.md -o doc.hwpx --preset default --json    # Markdown -> HWPX (`templates` lists presets)
hwpforge to-pdf doc.hwpx -o doc.pdf --json                     # fonts: --font-dir DIR or --discovery platform; --degraded
```

Open a produced PDF (or render pages to PNG) yourself before reporting what the document looks like.
