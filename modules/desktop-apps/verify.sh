#!/usr/bin/env bash
# desktop-apps: each selected app is installed and its launcher command / desktop entry exists.
. "$SETUP_ROOT/lib/common.sh"

ALL_APPS="chrome edge slack zoom obsidian code chatgpt obs-studio vlc remmina rustdesk filezilla
ksnip gromit-mpx pdfarranger hoffice-hwp gimp firefox scrcpy zotero strata"
mapfile -t want < <(cfg_list apps)
# shellcheck disable=SC2206
[ ${#want[@]} -eq 0 ] && want=($ALL_APPS)

if ! gui; then vskip "desktop apps: no GUI session"; verify_done; fi

# app -> "package command" (package "snap:" = a snap)
spec() {
  case "$1" in
    chrome) echo "google-chrome-stable google-chrome-stable" ;;
    edge) echo "microsoft-edge-stable microsoft-edge-stable" ;;
    slack) echo "slack-desktop slack" ;;
    zoom) echo "zoom zoom" ;;
    obsidian) echo "obsidian obsidian" ;;
    code) echo "code code" ;;
    chatgpt) echo "chatgpt chatgpt" ;;
    obs-studio) echo "obs-studio obs" ;;
    rustdesk) echo "rustdesk rustdesk" ;;
    vlc | remmina | filezilla | ksnip | gromit-mpx | pdfarranger) echo "$1 $1" ;;
    hoffice-hwp) echo "hoffice-hwp -" ;;
    gimp | firefox | scrcpy) echo "snap:$1 $1" ;;
    zotero | strata) echo "local:$1 $1" ;;
  esac
}

for a in "${want[@]}"; do
  s=$(spec "$a")
  if [ -z "$s" ]; then fail "unknown app '$a'"; continue; fi
  pkg=${s% *} cmd=${s#* }
  case "$pkg" in
    snap:*)
      if snap list "${pkg#snap:}" >/dev/null 2>&1; then ok "$a: snap installed ($(command -v "$cmd" || echo "/snap/bin/$cmd"))"
      else fail "$a: snap ${pkg#snap:} not installed"; fi ;;
    local:*)
      p=$HOME/.local/bin/$cmd
      if [ -x "$p" ] && "$p" --version >/dev/null 2>&1; then ok "$a: $p runs ($("$p" --version 2>/dev/null | head -n1))"
      elif [ -x "$p" ]; then ok "$a: $p present"
      else fail "$a: $p missing"; fi ;;
    hoffice-hwp)
      if ! pkg_installed hoffice-hwp; then
        if [ -z "$(compgen -G "${SETUP_PRIVATE_MODULE_DIR:-/nonexistent}/debs/hoffice*_amd64.deb")" ]; then
          vskip "hoffice-hwp: not installed and the private deb is absent (public-only mode)"
        else fail "hoffice-hwp: package not installed"; fi
      elif desk=$(dpkg -L hoffice-hwp 2>/dev/null | grep -m1 '/applications/.*\.desktop$'); then ok "hoffice-hwp: installed ($desk)"
      else fail "hoffice-hwp: installed but no desktop entry"; fi ;;
    *)
      if ! pkg_installed "$pkg"; then fail "$a: package $pkg not installed"
      elif have "$cmd"; then ok "$a: $pkg installed ($(command -v "$cmd"))"
      else fail "$a: $pkg installed but '$cmd' not on PATH"; fi ;;
  esac
done
verify_done
