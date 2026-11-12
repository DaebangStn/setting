#!/usr/bin/env bash
# toolchains: every selected tool runs (found on PATH or in its installer's home).
. "$SETUP_ROOT/lib/common.sh"

ALL_TOOLS="node bun pixi uv micromamba rust just gh lazygit rclone cloudflared hq cf ccusage"
mapfile -t want < <(cfg_list tools)
[ ${#want[@]} -eq 0 ] && read -r -a want <<<"$ALL_TOOLS"

# make tools reachable even when this shell's PATH predates the shell module's init lines
export NVM_DIR=$HOME/.nvm
# shellcheck disable=SC1091
[ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh" >/dev/null 2>&1
PATH=$HOME/.local/bin:$HOME/.bun/bin:$HOME/.pixi/bin:$HOME/.cargo/bin:$PATH

for t in "${want[@]}"; do
  case "$t" in
    node) check "node (nvm default)" node -e 'console.log("node " + process.version + " at " + process.execPath)' ;;
    bun) check bun bun --version ;;
    pixi) check pixi pixi --version ;;
    uv) check uv uv --version ;;
    micromamba) check micromamba micromamba --version ;;
    rust) check "cargo (rustup default toolchain)" cargo --version ;;
    just) check just just --version ;;
    gh) check gh gh --version ;;
    lazygit) check lazygit lazygit --version ;;
    rclone) check rclone rclone version ;;
    cloudflared) check cloudflared cloudflared --version ;;
    hq) check "hq (hyperqueue)" hq --version ;;
    cf) check "cf (Cloudflare CLI)" cf --version ;;
    ccusage) if npm ls -g --depth=0 ccusage >/dev/null 2>&1; then ok "ccusage: npm -g package present ($(command -v ccusage))"; else fail "ccusage: not in npm -g"; fi ;;
    *) fail "unknown tool '$t'" ;;
  esac
done

# Installers must not have appended to ~/.zshrc. Once adopted it is a link into the shell
# module (a short loader); before that the live file legitimately carries these lines.
rc_file=$HOME/.zshrc
if [ -L "$rc_file" ]; then
  markers='BUN_INSTALL|# bun completions|NVM_DIR|\.pixi/bin|mamba initialize|micromamba shell init|\.cargo/env|\.local/bin/env'
  if hit=$(grep -nE "$markers" "$(readlink -f "$rc_file")" 2>/dev/null | grep -vE '^[0-9]+:[[:space:]]*#' | head -n1) && [ -n "$hit" ]; then
    fail "$rc_file carries an installer line (belongs in ~/.zshrc.d): $hit"
  else
    ok "$rc_file has no installer-appended lines"
  fi
else
  vskip "$rc_file installer-line check: it is not yet the shell module's link"
fi
verify_done
