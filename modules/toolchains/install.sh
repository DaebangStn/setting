#!/usr/bin/env bash
# toolchains: language toolchains and CLI tools, each from its official installer or release,
# at the latest version. A tool already on PATH is kept. Shell init lines (PATH, nvm, mamba
# hooks) belong to the shell module; installers here are told not to edit shell rc files.
. "$SETUP_ROOT/lib/common.sh"

ALL_TOOLS="node bun pixi uv micromamba rust just gh lazygit rclone cloudflared hq cf ccusage"
mapfile -t want < <(cfg_list tools)
[ ${#want[@]} -eq 0 ] && read -r -a want <<<"$ALL_TOOLS"

BIN=$HOME/.local/bin
case "$(uname -m)" in
  x86_64) ARCH=amd64 ;;
  aarch64 | arm64) ARCH=arm64 ;;
  *) die "toolchains: unsupported architecture $(uname -m)" ;;
esac

# on_path NAME [EXTRA_DIR...]: found on PATH or in one of the extra dirs (installers' homes,
# which the shell module puts on PATH)
on_path() {
  local n=$1 d; shift
  have "$n" && return 0
  for d in "$@"; do [ -x "$d/$n" ] && return 0; done
  return 1
}
# pipe_installer NAME URL [ENV=VAL...] [-- ARGS...]: curl URL | env ENV... bash -s -- ARGS
pipe_installer() {
  local name=$1 url=$2; shift 2
  local envs=() args=()
  while [ $# -gt 0 ]; do
    if [ "$1" = -- ]; then shift; args=("$@"); break; fi
    envs+=("$1"); shift
  done
  if dry; then printf '  .  would run the %s installer: curl %s | %s bash -s -- %s\n' "$name" "$url" "${envs[*]}" "${args[*]}"; return 0; fi
  curl -fsSL --retry 3 "$url" | env "${envs[@]}" bash -s -- "${args[@]}"
}
# install_bin NAME URL [MEMBER]: a single binary (or MEMBER of a .tar.gz / .zip) into ~/.local/bin
install_bin() {
  local name=$1 url=$2 member=${3:-} tmp
  if dry; then printf '  .  would install %s from %s into %s\n' "$name" "$url" "$BIN/$name"; return 0; fi
  tmp=$(mktemp -d)
  mkdir -p "$BIN"
  case "$url" in
    *.tar.gz | *.tgz) download "$url" "$tmp/a.tgz" && tar -xzf "$tmp/a.tgz" -C "$tmp" ;;
    *.zip) download "$url" "$tmp/a.zip" && python3 -c 'import sys,zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])' "$tmp/a.zip" "$tmp" ;;
    *) download "$url" "$tmp/$name" ;;
  esac
  local src
  if [ -n "$member" ]; then src=$(find "$tmp" -type f -name "$member" | head -n1); else src=$tmp/$name; fi
  [ -f "$src" ] || { rm -rf "$tmp"; warn "$name: $member not found in $url"; return 1; }
  install -m 0755 "$src" "$BIN/$name"
  rm -rf "$tmp"
  add "$name in $BIN/$name"
}

nvm_load() { export NVM_DIR=$HOME/.nvm; [ -s "$NVM_DIR/nvm.sh" ] && . "$NVM_DIR/nvm.sh" >/dev/null 2>&1; }

t_node() {
  if [ -s "$HOME/.nvm/nvm.sh" ]; then keep "nvm $HOME/.nvm"
  else
    local tag; tag=$(gh_latest_tag nvm-sh/nvm) || { warn "nvm: could not read the latest release"; return 1; }
    pipe_installer nvm "https://raw.githubusercontent.com/nvm-sh/nvm/$tag/install.sh" PROFILE=/dev/null || return 1
    dry || add "nvm $tag in $HOME/.nvm"
  fi
  if dry && [ ! -s "$HOME/.nvm/nvm.sh" ]; then
    printf '  .  would run: nvm install --lts && nvm alias default lts/*\n'; return 0
  fi
  nvm_load || { warn "nvm did not load"; return 1; }
  if nvm which default >/dev/null 2>&1; then keep "node $(nvm which default) (nvm default)"
  else
    run nvm install --lts >/dev/null && run nvm alias default 'lts/*' >/dev/null && add "node LTS via nvm (default lts/*)"
  fi
}

t_npm_global() {  # t_npm_global PKG
  local pkg=$1
  if dry && [ ! -s "$HOME/.nvm/nvm.sh" ]; then printf '  .  would run: npm install -g %s\n' "$pkg"; return 0; fi
  nvm_load
  have npm || { warn "npm $pkg: no npm (install node first)"; return 1; }
  if npm ls -g --depth=0 "$pkg" >/dev/null 2>&1; then keep "npm -g $pkg"
  else run npm install -g "$pkg" >/dev/null && add "npm -g $pkg"; fi
}

t_bun() {
  # bun's install script has no switch to leave shell rc files alone (it edits the rc file of
  # $SHELL), so the same official release zip it downloads is unpacked here directly.
  if on_path bun "$HOME/.bun/bin"; then keep "bun $(command -v bun || echo "$HOME/.bun/bin/bun")"
  else
    local a=x64; [ "$ARCH" = arm64 ] && a=aarch64
    local url; url=$(gh_latest_asset oven-sh/bun "^bun-linux-${a}\.zip$") || { warn "bun: no release asset"; return 1; }
    if dry; then printf '  .  would install bun from %s into %s\n' "$url" "$HOME/.bun/bin"
    else
      local tmp; tmp=$(mktemp -d)
      download "$url" "$tmp/bun.zip" \
        && python3 -c 'import sys,zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])' "$tmp/bun.zip" "$tmp" \
        && mkdir -p "$HOME/.bun/bin" && install -m 0755 "$(find "$tmp" -type f -name bun | head -n1)" "$HOME/.bun/bin/bun" \
        && ln -sfn bun "$HOME/.bun/bin/bunx" && add "bun in $HOME/.bun/bin (from $url)"
      rm -rf "$tmp"
    fi
  fi
  local b
  for b in bun bunx; do
    if [ -e "$BIN/$b" ] || [ -L "$BIN/$b" ]; then keep "link $BIN/$b"
    elif dry; then printf '  .  would link %s -> %s\n' "$BIN/$b" "$HOME/.bun/bin/$b"
    elif [ -x "$HOME/.bun/bin/$b" ]; then mkdir -p "$BIN" && ln -s "$HOME/.bun/bin/$b" "$BIN/$b" && add "link $BIN/$b -> $HOME/.bun/bin/$b"
    fi
  done
}

t_pixi() {
  if on_path pixi "$HOME/.pixi/bin"; then keep "pixi $(command -v pixi || echo "$HOME/.pixi/bin/pixi")"
  else pipe_installer pixi https://pixi.sh/install.sh PIXI_NO_PATH_UPDATE=1 && { dry || add "pixi in $HOME/.pixi/bin"; }
  fi
}

t_uv() {
  if on_path uv "$BIN"; then keep "uv $(command -v uv || echo "$BIN/uv")"
  else pipe_installer uv https://astral.sh/uv/install.sh UV_NO_MODIFY_PATH=1 && { dry || add "uv in $BIN"; }
  fi
}

t_micromamba() {
  if on_path micromamba "$BIN"; then keep "micromamba $(command -v micromamba || echo "$BIN/micromamba")"; return 0; fi
  local plat=linux-64; [ "$ARCH" = arm64 ] && plat=linux-aarch64
  if dry; then printf '  .  would install micromamba (latest, %s) into %s\n' "$plat" "$BIN/micromamba"; return 0; fi
  local tmp; tmp=$(mktemp -d)
  curl -fsSL --retry 3 "https://micro.mamba.pm/api/micromamba/$plat/latest" | tar -xj -C "$tmp" bin/micromamba \
    && mkdir -p "$BIN" && install -m 0755 "$tmp/bin/micromamba" "$BIN/micromamba" && add "micromamba in $BIN/micromamba"
  rm -rf "$tmp"
}

t_rust() {
  if on_path rustup "$HOME/.cargo/bin"; then keep "rustup $(command -v rustup || echo "$HOME/.cargo/bin/rustup")"
  else pipe_installer rustup https://sh.rustup.rs -- -y --no-modify-path && { dry || add "rustup + stable toolchain in $HOME/.cargo"; }
  fi
}

t_just() {
  if on_path just "$BIN"; then keep "just $(command -v just || echo "$BIN/just")"
  else pipe_installer just https://just.systems/install.sh -- --to "$BIN" && { dry || add "just in $BIN/just"; }
  fi
}

t_gh() {
  if pkg_installed gh; then keep "apt gh"; return 0; fi
  apt_source github-cli https://cli.github.com/packages/githubcli-archive-keyring.gpg \
    "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/github-cli.gpg] https://cli.github.com/packages stable main"
  apt_install gh
}

t_lazygit() {
  if on_path lazygit "$BIN"; then keep "lazygit $(command -v lazygit || echo "$BIN/lazygit")"; return 0; fi
  local a=x86_64; [ "$ARCH" = arm64 ] && a=arm64
  local url; url=$(gh_latest_asset jesseduffield/lazygit "_linux_${a}\.tar\.gz$") || { warn "lazygit: no release asset"; return 1; }
  install_bin lazygit "$url" lazygit
}

t_rclone() {
  if on_path rclone "$BIN"; then keep "rclone $(command -v rclone || echo "$BIN/rclone")"; return 0; fi
  install_bin rclone "https://downloads.rclone.org/rclone-current-linux-$ARCH.zip" rclone
}

t_cloudflared() {
  if on_path cloudflared "$BIN"; then keep "cloudflared $(command -v cloudflared || echo "$BIN/cloudflared")"; return 0; fi
  local url; url=$(gh_latest_asset cloudflare/cloudflared "^cloudflared-linux-${ARCH}$") || { warn "cloudflared: no release asset"; return 1; }
  install_bin cloudflared "$url"
}

t_hq() {
  if on_path hq "$BIN"; then keep "hq $(command -v hq || echo "$BIN/hq")"; return 0; fi
  [ "$ARCH" = amd64 ] || { warn "hq: no release build for $ARCH"; return 1; }
  local tag url; tag=$(gh_latest_tag It4innovations/hyperqueue) || { warn "hq: could not read the latest release"; return 1; }
  url=$(gh_latest_asset It4innovations/hyperqueue "linux-x64\.tar\.gz$") || { warn "hq: no release asset"; return 1; }
  local ver=${tag#v} root=$HOME/.local/opt/hq
  if dry; then printf '  .  would install hq %s into %s/versions/%s, link %s/bin/hq and %s/hq\n' "$ver" "$root" "$ver" "$root" "$BIN"; return 0; fi
  local tmp; tmp=$(mktemp -d)
  download "$url" "$tmp/hq.tgz" && tar -xzf "$tmp/hq.tgz" -C "$tmp"
  mkdir -p "$root/versions/$ver" "$root/bin" "$BIN"
  install -m 0755 "$(find "$tmp" -type f -name hq | head -n1)" "$root/versions/$ver/hq"
  ln -sfn "../versions/$ver/hq" "$root/bin/hq"
  ln -sfn "$root/bin/hq" "$BIN/hq"
  rm -rf "$tmp"
  add "hq $ver in $root (linked $BIN/hq)"
}

rc=0
for t in "${want[@]}"; do
  case " $ALL_TOOLS " in *" $t "*) ;; *) warn "toolchains: unknown tool '$t' (known: $ALL_TOOLS)"; rc=1 ;; esac
done
# install in ALL_TOOLS order (node before the npm globals), whatever order the host file lists
for t in $ALL_TOOLS; do
  printf '%s\n' "${want[@]}" | grep -qx -- "$t" || continue
  case "$t" in
    node) t_node || rc=1 ;;
    cf | ccusage) t_npm_global "$t" || rc=1 ;;
    rust) t_rust || rc=1 ;;
    *) "t_$t" || rc=1 ;;
  esac
done

# human step: the Cloudflare CLI login (declared as login:cf)
if printf '%s\n' "${want[@]}" | grep -qx cf; then
  nvm_load || true
  if ! have cf; then :
  elif timeout 20 cf auth whoami >/dev/null 2>&1; then keep "cf login"
  else warn "cf: not logged in; run: cf auth login"
  fi
fi
exit $rc
