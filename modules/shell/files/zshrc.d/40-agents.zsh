# herdr helpers (hr, hrwho, hrname, hrdir) are executables in ~/.local/bin,
# not functions here: zsh only reads this file for interactive shells, so
# agents running `zsh -c ...` could not see a function. Run `hr` for the list.

# Run agents under TFormula by default so LaTeX renders as Kitty-graphics images.
# Safe as the default because hrmath spoofs argv[0] to the agent kind, and that is
# what herdr identifies a pane's agent by -- so the sidebar entry, hrname,
# working/idle state and `herdr agent prompt` keep working. `hrclaude`/`hrcodex`
# in ~/.local/bin do the same thing explicitly.
#
# Guards: HERDR_ENV (images only survive herdr's Ghostty core), TFORMULA_ACTIVE
# (tformula sets it in the child env -- prevents nesting), a TTY on both ends, and
# the headless subcommands, which must stay a clean pipe.
# Escape hatch: HRMATH_AGENTS=0, or `command claude ...`.
#
# 2026-09-21: turned off. The proxy scans the rendered screen and pairs `$`
# tokens across it, so in agent turns full of shell-command echoes the real
# display blocks lose their pairing and prose gets rendered instead -- and it
# costs latency on every turn. Set this back to 1 to re-enable; it only
# affects newly started agents.
export HRMATH_AGENTS=0
_hrmath_should_wrap() {
  [[ ${HRMATH_AGENTS:-1} == 1 && ${HERDR_ENV:-} == 1 && ${TFORMULA_ACTIVE:-} != 1 ]] \
    && [[ -t 0 && -t 1 ]] && (( $+commands[hrmath] ))
}

claude() {
  if _hrmath_should_wrap; then
    local arg
    for arg in "$@"; do
      case $arg in
        -p|--print) command claude "$@"; return $? ;;
      esac
    done
    hrmath claude "$@"
    return $?
  fi
  command claude "$@"
}

codex() {
  # Headless execution does not need the terminal wrapper.
  if [[ ${1:-} == exec ]]; then
    command codex "$@"
    return $?
  fi
  # The shared daemon retains another pane's HERDR_* environment. Keep
  # interactive sessions local so hrname and session hooks identify this pane.
  if _hrmath_should_wrap; then
    hrmath codex "$@"
    return $?
  fi
  command codex --no-daemon "$@"
}

# ccusage daily for the last N days including today; no argument = today only.
# Extra arguments pass through: ccdays 7 --compact, ccdays --json
ccdays() {
  local n=1
  if [[ ${1:-} == <1-> ]]; then n=$1; shift; fi
  ccusage daily --since "$(date -d "$(( n - 1 )) days ago" +%Y%m%d)" "$@"
}
