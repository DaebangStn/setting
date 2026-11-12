#!/usr/bin/env bash
# nvim: the latest stable Neovim release (unless the nvim on PATH is already as new), the
# clipboard tool its provider needs, and the LazyVim plugins at their latest commits.
. "$SETUP_ROOT/lib/common.sh"

# ---- clipboard tool (the provider shells out to it) ----
if gui; then
  if [ -n "${WAYLAND_DISPLAY:-}" ] || [ "${XDG_SESSION_TYPE:-}" = wayland ]; then
    apt_install wl-clipboard
  fi
  apt_install xsel
else
  skip "clipboard tool: no GUI session"
fi

# ---- nvim binary ----
case "$(uname -m)" in
  x86_64) arch=x86_64 ;;
  aarch64 | arm64) arch=arm64 ;;
  *) die "nvim: unsupported architecture $(uname -m)" ;;
esac

# version of an nvim binary as "X.Y.Z" (a -dev build counts as its base version)
nvim_ver() { "$1" --version 2>/dev/null | head -n1 | sed -E 's/^NVIM v([0-9]+\.[0-9]+\.[0-9]+).*/\1/'; }
# ver_ge A B: A >= B
ver_ge() { [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -n1)" = "$1" ]; }

opt=$HOME/.local/opt/nvim
bin_link=$HOME/.local/bin/nvim
latest=$(gh_latest_tag neovim/neovim 2>/dev/null) || latest=""
latest=${latest#v}
current_bin=$(command -v nvim || true)
current=""
[ -n "$current_bin" ] && current=$(nvim_ver "$current_bin")

if [ -z "$latest" ]; then
  if [ -n "$current" ]; then warn "nvim: could not read the latest release; keeping $current_bin ($current)"
  else die "nvim: could not read the latest release from github.com/neovim/neovim"; fi
elif [ -n "$current" ] && ver_ge "$current" "$latest"; then
  keep "nvim $current_bin ($current; latest stable $latest)"
else
  url=$(gh_latest_asset neovim/neovim "^nvim-linux-${arch}\.tar\.gz$") \
    || die "nvim: no nvim-linux-${arch}.tar.gz in the latest release"
  if dry; then
    printf '  .  would install nvim %s from %s into %s, link %s\n' "$latest" "$url" "$opt" "$bin_link"
  else
    tmp=$(mktemp -d)
    download "$url" "$tmp/nvim.tar.gz"
    tar -xzf "$tmp/nvim.tar.gz" -C "$tmp"
    mkdir -p "$(dirname "$opt")"
    rm -rf "$opt.new" && mv "$tmp/nvim-linux-${arch}" "$opt.new"
    rm -rf "$opt" && mv "$opt.new" "$opt"
    rm -rf "$tmp"
    mkdir -p "$(dirname "$bin_link")"
    ln -sfn "$opt/bin/nvim" "$bin_link"
    add "nvim $latest in $opt (linked $bin_link; was ${current:-absent})"
  fi
  resolved=$(command -v nvim || true)
  if [ -n "$resolved" ] && [ "$resolved" != "$bin_link" ] && ! dry; then
    warn "nvim on PATH is $resolved, not $bin_link: put ~/.local/bin earlier on PATH or remove the old one"
  fi
fi

# ---- plugins (LazyVim + its plugins at their latest commits; no lazy-lock.json is tracked) ----
data=${XDG_DATA_HOME:-$HOME/.local/share}/nvim/lazy
if [ -d "$data/LazyVim" ] && [ -d "$data/lazy.nvim" ]; then
  keep "LazyVim plugins in $data"
elif dry; then
  printf '  .  would install the LazyVim plugins into %s (nvim --headless "+Lazy! sync" +qa)\n' "$data"
else
  # The ~/.config/nvim link is made after this script; run against the repo copy directly.
  cfg_parent=$(dirname "$(module_file files/nvim)")
  if XDG_CONFIG_HOME=$cfg_parent nvim --headless "+Lazy! sync" +qa >/dev/null 2>&1; then
    add "LazyVim plugins in $data"
  else
    warn "LazyVim plugin sync failed; start nvim once to retry"
  fi
fi
