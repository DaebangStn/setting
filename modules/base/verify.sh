#!/usr/bin/env bash
. "$SETUP_ROOT/lib/common.sh"

if [ "$(cfg_get sudoers true)" = False ]; then
  vskip "passwordless sudo (host file: sudoers = false)"
elif sudo -n -l 2>/dev/null | grep -q 'NOPASSWD: ALL'; then
  ok "passwordless sudo: sudo -n -l lists NOPASSWD: ALL for $USER"
else
  fail "passwordless sudo: sudo -n -l does not list NOPASSWD: ALL (run: setup install base)"
fi

# apt: the core packages a later module or the user relies on
missing=()
for p in build-essential git git-lfs curl jq xsel cmake ninja-build clangd pkg-config sqlite3 ffmpeg pandoc python3-pip; do
  pkg_installed "$p" || missing+=("$p")
done
while IFS= read -r p; do [ -n "$p" ] && { pkg_installed "$p" || missing+=("$p"); }; done < <(cfg_list apt_extra)
if [ ${#missing[@]} -eq 0 ]; then ok "apt essentials installed (build-essential, git, git-lfs, cmake, clangd, ffmpeg, ... + apt_extra)"
else fail "apt packages missing: ${missing[*]}"; fi

check "python3 venv" python3 -m venv --help
check "git lfs" git lfs version
check "C compiler" cc --version

# ~/.gitconfig behaviour: identity (private overlay) and the gh credential helper
if name=$(git config --global user.name) && git config --global user.email >/dev/null; then
  ok "git identity set (user.name $name)"
elif [ -z "${SETUP_PRIVATE_MODULE_DIR:-}" ]; then
  vskip "git identity: no private overlay; set it with git config --global user.name/user.email"
else
  fail "git identity: user.name or user.email missing from ~/.gitconfig"
fi
if git config --global --get-all credential.https://github.com.helper | grep -q 'gh auth git-credential'; then
  ok "git uses gh as credential helper for github.com"
else
  fail "git credential helper for github.com is not gh (run: gh auth setup-git)"
fi
if git config --global filter.lfs.process >/dev/null; then ok "git-lfs filter configured"
else fail "git-lfs filter missing from ~/.gitconfig"; fi

tz=$(cfg_get timezone "")
if [ -n "$tz" ]; then
  cur=$(timedatectl show -p Timezone --value 2>/dev/null)
  if [ "$cur" = "$tz" ]; then ok "timezone $cur"; else fail "timezone is $cur, host file wants $tz"; fi
fi

verify_done
