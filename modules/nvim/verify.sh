#!/usr/bin/env bash
# nvim: starts headless without errors; clipboard provider present (GUI hosts, also with a
# stale DISPLAY); the mouse-drag / double-click copy mappings are defined.
. "$SETUP_ROOT/lib/common.sh"

if ! have nvim; then fail "nvim not on PATH"; verify_done; fi
check "nvim runs" nvim --version

# Headless start of the real config. VeryLazy (where LazyVim loads keymaps.lua) never fires
# without a UI, so it is fired by hand before reading the mappings.
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT
probe='lua io.stdout:write(string.format("clipboard=%d drag=%s dbl=%s\n", vim.fn.has("clipboard"), vim.fn.maparg("<LeftRelease>", "v"), vim.fn.maparg("<2-LeftRelease>", "v")))'
if out=$(timeout 90 nvim --headless -i NONE -c 'silent! doautocmd User VeryLazy' -c "$probe" -c 'qa!' 2>"$tmp"); then
  errs=$(grep -iE 'error|E[0-9]+:' "$tmp" | head -n1)
  if [ -z "$errs" ]; then ok "headless startup: no errors"; else fail "headless startup: $errs"; fi
else
  fail "headless startup exited non-zero: $(head -n1 "$tmp")"
fi
out=$(printf '%s' "$out" | tr -d '\r' | grep -E '^clipboard=' | tail -n1)

case "$out" in
  *'drag="+y'*'dbl="+y'*) ok "mouse copy mappings: visual <LeftRelease> and <2-LeftRelease> -> \"+y" ;;
  *) fail "mouse copy mappings missing (got: ${out:-nothing})" ;;
esac

if gui; then
  case "$out" in
    clipboard=1*) ok "clipboard provider present (DISPLAY=${DISPLAY:-unset} in this shell)" ;;
    *) cb=${out%% *}; fail "clipboard provider missing: has('clipboard') = ${cb#clipboard=}" ;;
  esac
else
  vskip "clipboard provider: no GUI session"
fi

# Mouse behaviour (drag/double-click -> clipboard, click moves, wheel scrolls) needs a real
# terminal sending mouse events; headless nvim cannot take them. Not automated: check by hand
# in a terminal (drag over text in visual mode, then paste elsewhere).
vskip "mouse drag/click/wheel in a live terminal: manual check"

verify_done
