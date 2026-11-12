#!/usr/bin/env bash
# herdr: the binary (official installer, latest), agent integrations, the
# agent skill stored once (hrskill), and the plugins the host file lists. Config and hr* helpers
# are links, made by `setup` after this script.
. "$SETUP_ROOT/lib/common.sh"

export PATH="$HOME/.local/bin:$HOME/.bun/bin:$PATH"
HERDR="$HOME/.local/bin/herdr"
# qrun CMD...: like run, but the real command's stdout is dropped (dry-run still prints the line)
qrun() { if dry; then run "$@"; else "$@" >/dev/null; fi; }
have herdr && HERDR=$(command -v herdr)

# ---- binary -------------------------------------------------------------------
if [ -x "$HERDR" ]; then
  keep "herdr $("$HERDR" --version 2>/dev/null | head -n1) at $HERDR (update: herdr update, then hrskill)"
else
  run sh -c 'curl -fsSL https://herdr.dev/install.sh | sh' && add "herdr installed to $HOME/.local/bin/herdr"
  dry && { skip "herdr not installed yet (dry run): later steps assume it"; exit 0; }
  HERDR="$HOME/.local/bin/herdr"
fi

# hrdrop's xdotool + wmctrl come from the base module's apt list (verify.sh checks them).

# ---- agent integrations (herdr-owned hook files; sidebar working/idle state) -----
status=$("$HERDR" integration status 2>/dev/null)
integrate() {   # $1 = kind, $2 = the agent's home dir
  local kind=$1 home=$2 line
  line=$(printf '%s\n' "$status" | grep -E "^$kind: " | head -n1)
  if [ ! -d "$home" ]; then skip "herdr integration $kind: $home absent (agent not installed)"; return 0; fi
  case "$line" in
    "$kind: current"*) keep "herdr integration $kind current" ;;
    *) qrun "$HERDR" integration install "$kind" \
         && add "herdr integration install $kind (was: ${line#"$kind: "})" ;;
  esac
}
integrate claude "$HOME/.claude"
integrate codex "$HOME/.codex"
integrate kimi "$HOME/.kimi-code"   # kimi-code's dir is ~/.kimi-code, not ~/.kimi

# ---- agent skill: stored once, symlinked into every agent's skills dir -----------
# Use the repo copy: the ~/.local/bin/hrskill link is created after this script.
hrskill=$(module_file files/bin/hrskill)
if out=$(sh "$hrskill" --check 2>&1); then
  keep "herdr skill current and linked ($HOME/.local/share/herdr/SKILL.md)"
else
  printf '%s\n' "$out" | sed 's/^/     /'
  qrun sh "$hrskill" && add "herdr skill stored and relinked (hrskill)"
fi

# ---- plugins (host file: [module.herdr] plugins = ["owner/repo", ...]) -----------
plugins=$(cfg_list plugins)
if [ -z "$plugins" ]; then
  skip "herdr plugins: none listed in the host file"
else
  installed=$("$HERDR" plugin list 2>/dev/null)
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    if printf '%s\n' "$installed" | grep -q "\[github:$p@"; then
      keep "herdr plugin $p"
      continue
    fi
    if [ "$p" = devswha/herdr-web-ui ] && ! have bun; then
      warn "herdr plugin $p needs bun (toolchains module) to build; skipped"
      continue
    fi
    run "$HERDR" plugin install --yes "$p" && add "herdr plugin $p"
    if [ "$p" = 0cv/herdr-mobile-relay ]; then
      warn "pair a phone (human step): herdr plugin action invoke setup --plugin herdr-mobile-relay.events"
    fi
  done <<< "$plugins"
fi

exit 0
