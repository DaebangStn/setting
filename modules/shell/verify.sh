#!/usr/bin/env bash
. "$SETUP_ROOT/lib/common.sh"

check "zsh" zsh --version
if [ "$(cfg_get login_shell true)" = False ]; then vskip "login shell (host file: login_shell = false)"
else
  cur=$(getent passwd "$USER" | cut -d: -f7)
  case "$cur" in */zsh) ok "login shell $cur" ;; *) fail "login shell is $cur, not zsh" ;; esac
fi
if [ -s "$HOME/.antigen.zsh" ]; then ok "antigen present: $HOME/.antigen.zsh"
else fail "antigen missing: $HOME/.antigen.zsh"; fi

frags=$(find "$HOME/.zshrc.d" -maxdepth 1 -name '*.zsh' 2>/dev/null | sort | xargs -r -n1 basename | tr '\n' ' ')
ok "fragments in $HOME/.zshrc.d: ${frags:-none}"

# Behaviour: an interactive zsh defines what the fragments promise (slow on a fresh machine:
# antigen clones its bundles on the first start).
if quick; then vskip "interactive zsh load (quick)"
else
  probe='for f in claude codex ccdays _hrmath_should_wrap pr precmd; do (( $+functions[$f] )) || print -r -- "missing function $f"; done
for a in ccp ur gitrst; do (( $+aliases[$a] )) || print -r -- "missing alias $a"; done
[[ $HRMATH_AGENTS == 0 ]] || print -r -- "HRMATH_AGENTS=$HRMATH_AGENTS"
[[ :$PATH: == *:$HOME/.local/bin:* ]] || print -r -- "PATH lacks ~/.local/bin"
(( $+functions[omz] || $+functions[git_prompt_info] )) || print -r -- "oh-my-zsh not loaded"'
  # antigen prints "Installing <bundle>!..." while cloning on a fresh machine's first start;
  # that is progress, not a problem: only the probe's own lines count
  if out=$(cd "$HOME" && timeout 300 zsh -i -c "$probe" 2>&1 </dev/null) \
     && out=$(printf '%s\n' "$out" | grep -v -E '^Installing .*!\.\.\.$' || true) && [ -z "$out" ]; then
    ok "interactive zsh: claude/codex/ccdays wrappers, aliases, HRMATH_AGENTS=0, ~/.local/bin on PATH, oh-my-zsh loaded"
  else
    fail "interactive zsh: $(printf '%s' "$out" | tr '\n' ';' | cut -c1-300)"
  fi
fi
verify_done
