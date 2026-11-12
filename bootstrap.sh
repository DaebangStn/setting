#!/usr/bin/env bash
# Fresh-machine entry point. Run as the normal user (not root):
#   bash -c "$(curl -fsSL https://raw.githubusercontent.com/DaebangStn/setting/main/bootstrap.sh)"
# It installs git/gh, clones the public repo, logs in to GitHub (device code, no token typed),
# clones the private overlay repo, installs Claude Code, and tells you what to say to it.
# Env: SETUP_DIR (default ~/setting), SETUP_PRIVATE (default ~/setting-private),
#      SETUP_PUBLIC_ONLY=1 to skip the GitHub login and the private repo.
set -euo pipefail

PUB_URL=https://github.com/DaebangStn/setting.git
PRIV_REPO=DaebangStn/setting-private
SETUP_DIR=${SETUP_DIR:-$HOME/setting}
SETUP_PRIVATE=${SETUP_PRIVATE:-$HOME/setting-private}

say()  { printf '\n==> %s\n' "$*"; }
note() { printf '    %s\n' "$*"; }

[ "$(id -u)" != 0 ] || { echo "run bootstrap.sh as your normal user, not root"; exit 1; }
if ! grep -q '^ID=ubuntu' /etc/os-release 2>/dev/null; then
  echo "bootstrap.sh targets Ubuntu (24.04); this is: $(. /etc/os-release; echo "$PRETTY_NAME")"
  exit 1
fi

say "1/5 git, git-lfs, gh, curl (sudo asks for your password once here)"
missing=()
for p in git git-lfs gh curl; do
  dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q 'install ok installed' || missing+=("$p")
done
if [ ${#missing[@]} -gt 0 ]; then
  sudo apt-get update -qq
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${missing[@]}"
fi
git lfs install >/dev/null
note "ok"

say "2/5 public repo -> $SETUP_DIR"
if [ -d "$SETUP_DIR/.git" ]; then note "already there"
else git clone -q "$PUB_URL" "$SETUP_DIR"; note "cloned"; fi

private_ok=0
if [ "${SETUP_PUBLIC_ONLY:-0}" != 1 ]; then
  say "3/5 GitHub login (needed for the private repo)"
  if gh auth status >/dev/null 2>&1; then
    note "already logged in"
  else
    note "A one-time code is printed next. Enter it at https://github.com/login/device"
    note "in any browser (this machine, or your phone)."
    gh auth login --hostname github.com --web --git-protocol https \
      --scopes repo,read:org,gist,workflow || note "login did not finish"
  fi
  if gh auth status >/dev/null 2>&1; then
    gh auth setup-git
    say "4/5 private repo -> $SETUP_PRIVATE"
    if [ -d "$SETUP_PRIVATE/.git" ]; then note "already there"; private_ok=1
    elif GIT_LFS_SKIP_SMUDGE=1 gh repo clone "$PRIV_REPO" "$SETUP_PRIVATE" -- -q; then
      note "cloned (large files stay as pointers until a module needs them)"; private_ok=1
    else note "clone failed"; fi
    if [ "$private_ok" = 1 ]; then
      # keep big LFS files (the Hancom deb) out of ordinary pulls; modules fetch them explicitly
      git -C "$SETUP_PRIVATE" config lfs.fetchexclude 'modules/desktop-apps/debs/*'
    fi
  fi
fi
if [ "$private_ok" != 1 ]; then
  note "continuing in public-only mode; add the private repo later with: $SETUP_DIR/setup private"
fi

say "5/5 Claude Code"
if command -v claude >/dev/null 2>&1 || [ -x "$HOME/.local/bin/claude" ]; then note "already installed"
else curl -fsSL https://claude.ai/install.sh | bash; fi

say "next"
note "1. Open a new terminal (so ~/.local/bin is on PATH) and run:  claude"
note "   Log in when it asks."
note "2. Say to it:"
note "   Set this machine up, following $SETUP_DIR/AGENTS.md"
[ "$private_ok" = 1 ] || note "   (public-only mode: no private repo; it will say what that skips)"
