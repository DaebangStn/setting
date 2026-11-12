#!/usr/bin/env bash
# desktop-apps: GUI applications, each from its vendor's current release (deb, apt repo, PPA or
# snap). The host file picks a subset ([module.desktop-apps] apps = [...]; default: all).
. "$SETUP_ROOT/lib/common.sh"

ALL_APPS="chrome edge slack zoom obsidian code chatgpt obs-studio vlc remmina rustdesk filezilla
ksnip gromit-mpx pdfarranger hoffice-hwp gimp firefox scrcpy zotero strata"
mapfile -t want < <(cfg_list apps)
# shellcheck disable=SC2206
[ ${#want[@]} -eq 0 ] && want=($ALL_APPS)

[ "$(dpkg --print-architecture)" = amd64 ] || warn "desktop-apps: most vendor debs here are amd64-only; others will fail"

# deb_install PKG URL: download a vendor .deb and install it with apt (dependencies resolved).
# Vendor debs for chrome, edge, code, chatgpt and slack register their own apt repo, so later
# `apt upgrade` keeps them current.
deb_install() {
  local pkg=$1 url=$2 tmp
  if pkg_installed "$pkg"; then keep "apt $pkg"; return 0; fi
  if dry; then printf '  .  would install %s from %s\n' "$pkg" "$url"; return 0; fi
  tmp=$(mktemp -d)
  chmod 0755 "$tmp"
  download "$url" "$tmp/$pkg.deb" || { rm -rf "$tmp"; warn "$pkg: download failed: $url"; return 1; }
  chmod 0644 "$tmp/$pkg.deb"
  apt_update
  sudo_run env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "$tmp/$pkg.deb" && add "apt $pkg (from $url)"
  local rc=$?
  rm -rf "$tmp"
  return $rc
}
# index_deb_url BASE SUITE COMPONENT PKG: URL of the newest PKG in an apt repo's Packages index
# (used before the repo's signing key is on the machine; the vendor deb then installs the key).
index_deb_url() {
  local base=$1 suite=$2 comp=$3 pkg=$4 arch
  arch=$(dpkg --print-architecture)
  curl -fsSL --retry 3 "$base/dists/$suite/$comp/binary-$arch/Packages" | awk -v p="$pkg" '
    /^Package: /{cur=$2} /^Version: /{v=$2} /^Filename: /{if (cur==p) print v, $2}' \
    | sort -V -k1,1 | tail -n1 | awk -v b="$base" '{print b "/" $2}'
}
# ppa OWNER/PPA: add a Launchpad PPA once
ppa() {
  local owner=${1%%/*} name=${1##*/}
  if compgen -G "/etc/apt/sources.list.d/${owner}-ubuntu-${name}-*" >/dev/null; then keep "apt source ppa:$1"; return 0; fi
  apt_install software-properties-common
  sudo_run add-apt-repository -y "ppa:$1" >/dev/null && add "apt source ppa:$1"
  _APT_UPDATED=0
}
from_index() {  # from_index PKG BASE SUITE COMPONENT
  local pkg=$1 url
  if pkg_installed "$pkg"; then keep "apt $pkg"; return 0; fi
  url=$(index_deb_url "$2" "$3" "$4" "$pkg")
  [ -n "$url" ] || { warn "$pkg: not found in $2 ($3/$4)"; return 1; }
  deb_install "$pkg" "$url"
}
from_github() {  # from_github PKG OWNER/REPO ASSET_REGEX
  local pkg=$1 url
  if pkg_installed "$pkg"; then keep "apt $pkg"; return 0; fi
  url=$(gh_latest_asset "$2" "$3") || { warn "$pkg: no release asset matching $3 in $2"; return 1; }
  deb_install "$pkg" "$url"
}

app_hoffice_hwp() {
  if pkg_installed hoffice-hwp; then keep "apt hoffice-hwp"; return 0; fi
  local dir=${SETUP_PRIVATE_MODULE_DIR:-} deb=""
  [ -n "$dir" ] && deb=$(compgen -G "$dir/debs/hoffice*_amd64.deb" | head -n1)
  if [ -z "$deb" ]; then
    skip "hoffice-hwp: the Hancom deb lives only in the private overlay (modules/desktop-apps/debs/), which is absent"
    return 0
  fi
  # a Git LFS pointer is a small text file; fetch the real object first
  if [ "$(stat -c %s "$deb")" -lt 1048576 ] && head -c 100 "$deb" | grep -q 'git-lfs'; then
    run git -C "$SETUP_PRIVATE" lfs pull --include "modules/desktop-apps/debs/*" || { warn "hoffice-hwp: git lfs pull failed"; return 1; }
    if dry; then printf '  .  would install hoffice-hwp from %s (after the LFS pull)\n' "$deb"; return 0; fi
  fi
  if dry; then printf '  .  would install hoffice-hwp from %s\n' "$deb"; return 0; fi
  apt_update
  sudo_run env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "$deb" && add "apt hoffice-hwp (from $deb)"
}

# desktop_entry FILE CONTENT: write a user desktop entry unless it already exists
desktop_entry() {
  local f=$1 content=$2
  if [ -f "$f" ]; then keep "$f"; return 0; fi
  if dry; then printf '  .  would write %s\n' "$f"; return 0; fi
  mkdir -p "$(dirname "$f")" && printf '%s\n' "$content" > "$f" && add "$f"
  have update-desktop-database && update-desktop-database "$(dirname "$f")" 2>/dev/null || true
}

# Zotero: the official Linux tarball, unpacked into ~/.local/share/zotero (user-local, as the
# Zotero docs describe), linked as ~/.local/bin/zotero; Zotero updates itself in place.
app_zotero() {
  local dir=$HOME/.local/share/zotero bin=$HOME/.local/bin/zotero
  local url='https://www.zotero.org/download/client/dl?channel=release&platform=linux-x86_64'
  if [ -x "$dir/zotero" ]; then keep "zotero $dir"
  elif dry; then printf '  .  would install Zotero (latest release tarball, %s) into %s\n' "$url" "$dir"
  else
    local tmp; tmp=$(mktemp -d)
    download "$url" "$tmp/zotero.tar.xz" && tar -xJf "$tmp/zotero.tar.xz" -C "$tmp" || { rm -rf "$tmp"; warn "zotero: download failed"; return 1; }
    local top; top=$(find "$tmp" -mindepth 1 -maxdepth 1 -type d | head -n1)
    rm -rf "$dir" && mkdir -p "$(dirname "$dir")" && mv "$top" "$dir" && add "zotero in $dir"
    rm -rf "$tmp"
  fi
  if [ -L "$bin" ] || [ -e "$bin" ]; then keep "link $bin"
  else run mkdir -p "$(dirname "$bin")" && run ln -s "$dir/zotero" "$bin" && { dry || add "link $bin -> $dir/zotero"; }; fi
  desktop_entry "$HOME/.local/share/applications/zotero.desktop" "[Desktop Entry]
Name=Zotero
Comment=Open-source reference manager
Exec=$dir/zotero %u
Icon=$dir/icons/icon128.png
Type=Application
Categories=Office;Education;Science;
MimeType=x-scheme-handler/zotero;application/x-research-info-systems;text/x-research-info-systems;text/ris;application/x-endnote-refer;application/x-inst-for-scientific-info;application/mods+xml;application/rdf+xml;application/x-bibtex;text/x-bibtex;application/marc;application/vnd.citationstyles.style+xml;
StartupWMClass=Zotero"
}

# Strata (github.com/lgse/strata, a GTK4 file manager): the latest release tarball's binary into
# ~/.local/bin, plus its desktop entry and icon. Its own install.sh only knows pacman, so the
# tarball is unpacked here; no folder association (the default folder handler is left alone).
app_strata() {
  local bin=$HOME/.local/bin/strata app=io.github.lgse.Strata
  local share=${XDG_DATA_HOME:-$HOME/.local/share}
  apt_install libgtk-4-1 libgtksourceview-5-0 libgstreamer1.0-0 libgstreamer-plugins-base1.0-0
  if [ -x "$bin" ] && [ -f "$share/applications/$app.desktop" ]; then keep "strata $bin"; return 0; fi
  local t=x86_64; [ "$(uname -m)" = aarch64 ] && t=aarch64
  local url; url=$(gh_latest_asset lgse/strata "^strata-[0-9.]+-${t}-unknown-linux-gnu\.tar\.gz$") || { warn "strata: no release asset"; return 1; }
  if dry; then printf '  .  would install strata from %s into %s (+ desktop entry, icon)\n' "$url" "$bin"; return 0; fi
  local tmp; tmp=$(mktemp -d)
  download "$url" "$tmp/s.tgz" && tar -xzf "$tmp/s.tgz" -C "$tmp" || { rm -rf "$tmp"; warn "strata: download failed"; return 1; }
  local d; d=$(find "$tmp" -mindepth 1 -maxdepth 1 -type d | head -n1)
  mkdir -p "$(dirname "$bin")" && install -m 0755 "$d/strata" "$bin"
  install -Dm644 "$d/$app.svg" "$share/icons/hicolor/scalable/apps/$app.svg"
  sed "s|^Exec=strata |Exec=$bin |" "$d/$app.desktop" > "$tmp/$app.desktop"
  install -Dm644 "$tmp/$app.desktop" "$share/applications/$app.desktop"
  rm -rf "$tmp"
  add "strata in $bin (+ $share/applications/$app.desktop)"
}

install_app() {
  case "$1" in
    chrome) deb_install google-chrome-stable https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb ;;
    edge) from_index microsoft-edge-stable https://packages.microsoft.com/repos/edge stable main ;;
    slack) from_index slack-desktop https://packagecloud.io/slacktechnologies/slack/debian jessie main ;;
    zoom) deb_install zoom https://zoom.us/client/latest/zoom_amd64.deb ;;
    obsidian) from_github obsidian obsidianmd/obsidian-releases '_amd64\.deb$' ;;
    code) deb_install code 'https://code.visualstudio.com/sha/download?build=stable&os=linux-deb-x64' ;;
    chatgpt) from_index chatgpt https://persistent.oaistatic.com/codex-app-prod/linux/deb stable main ;;
    obs-studio)
      if pkg_installed obs-studio; then keep "apt obs-studio"; else ppa obsproject/obs-studio && apt_install obs-studio; fi ;;
    rustdesk) from_github rustdesk rustdesk/rustdesk '^rustdesk-[0-9.]+-x86_64\.deb$' ;;
    vlc | remmina | filezilla | ksnip | gromit-mpx | pdfarranger) apt_install "$1" ;;
    hoffice-hwp) app_hoffice_hwp ;;
    gimp | firefox | scrcpy) snap_install "$1" ;;
    zotero) app_zotero ;;
    strata) app_strata ;;
    *) warn "desktop-apps: unknown app '$1' (known: $(echo $ALL_APPS))"; return 1 ;;
  esac
}

rc=0
for a in "${want[@]}"; do install_app "$a" || rc=1; done
exit $rc
