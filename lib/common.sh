# shellcheck shell=bash
# Shared helpers for module install.sh / verify.sh. Source with:
#   . "$SETUP_ROOT/lib/common.sh"
# Environment set by `setup`: SETUP_ROOT SETUP_PRIVATE SETUP_MODULE SETUP_MODULE_DIR
# SETUP_PRIVATE_MODULE_DIR SETUP_HOST SETUP_HOST_FILE SETUP_CFG(json) SETUP_DRY_RUN
# SETUP_QUICK SETUP_GUI. See docs/module-contract.md.

set -u
: "${SETUP_DRY_RUN:=0}" "${SETUP_QUICK:=0}" "${SETUP_GUI:=0}" "${SETUP_CFG:={\}}"
# USER is unset in some contexts (docker exec, cron, systemd units); derive it, never assume it
: "${USER:=$(id -un)}"; export USER

# ---- output (install) -------------------------------------------------------
add()  { printf '  +  %s\n' "$*"; }
keep() { printf '  =  %s\n' "$*"; }
warn() { printf '  !  %s\n' "$*"; }
skip() { printf '  -  %s\n' "$*"; }
die()  { printf '  !  %s\n' "$*" >&2; exit 1; }

# ---- output (verify) --------------------------------------------------------
_VERIFY_FAILS=0
ok()    { printf '  ok   %s\n' "$*"; }
fail()  { printf '  FAIL %s\n' "$*"; _VERIFY_FAILS=$((_VERIFY_FAILS + 1)); }
vskip() { printf '  skip %s\n' "$*"; }
# check NAME CMD...: ok with the command's first output line as evidence, else FAIL
check() {
  local name=$1; shift
  local outp
  if outp=$("$@" 2>&1); then ok "$name: $(printf '%s' "$outp" | head -n1)"
  else fail "$name: $(printf '%s' "$outp" | head -n1)"; fi
}
verify_done() { exit $((_VERIFY_FAILS > 0)); }

# ---- predicates -------------------------------------------------------------
have()     { command -v "$1" >/dev/null 2>&1; }
dry()      { [ "$SETUP_DRY_RUN" = 1 ]; }
gui()      { [ "$SETUP_GUI" = 1 ]; }
quick()    { [ "$SETUP_QUICK" = 1 ]; }
pkg_installed() { dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q '^install ok installed$'; }

# ---- actions (all dry-run aware) --------------------------------------------
# run CMD...: execute, or print it under --dry-run
run() {
  if dry; then printf '  .  would run: %s\n' "$*"; return 0; fi
  "$@"
}
sudo_run() { if [ "$(id -u)" = 0 ]; then run "$@"; else run sudo "$@"; fi; }

_APT_UPDATED=0
apt_update() {
  [ "$_APT_UPDATED" = 1 ] && return 0
  sudo_run env DEBIAN_FRONTEND=noninteractive apt-get update -qq && _APT_UPDATED=1
}
# apt_install PKG...: installs only the missing ones; latest available version
apt_install() {
  local p missing=()
  for p in "$@"; do
    if pkg_installed "$p"; then keep "apt $p"; else missing+=("$p"); fi
  done
  [ ${#missing[@]} -eq 0 ] && return 0
  apt_update
  sudo_run env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${missing[@]}" \
    && add "apt ${missing[*]}"
}
# apt_source NAME KEY_URL "deb [signed-by=/etc/apt/keyrings/NAME.gpg] URL SUITE COMPONENTS"
# Writes /etc/apt/keyrings/NAME.gpg and /etc/apt/sources.list.d/NAME.list once.
apt_source() {
  local name=$1 key_url=$2 line=$3
  local list=/etc/apt/sources.list.d/$name.list key=/etc/apt/keyrings/$name.gpg
  if [ -f "$list" ] && [ -f "$key" ]; then keep "apt source $name"; return 0; fi
  if dry; then printf '  .  would add apt source %s (%s)\n' "$name" "$key_url"; return 0; fi
  sudo install -d -m 0755 /etc/apt/keyrings
  curl -fsSL "$key_url" | gpg --dearmor | sudo tee "$key" >/dev/null
  sudo chmod 0644 "$key"
  printf '%s\n' "$line" | sudo tee "$list" >/dev/null
  _APT_UPDATED=0
  add "apt source $name"
}
# snap_install NAME [--classic]
snap_install() {
  if snap list "$1" >/dev/null 2>&1; then keep "snap $1"; return 0; fi
  sudo_run snap install "$@" && add "snap $1"
}
# download URL DEST
download() {
  if dry; then printf '  .  would download %s -> %s\n' "$1" "$2"; return 0; fi
  mkdir -p "$(dirname "$2")"
  curl -fsSL --retry 3 -o "$2" "$1"
}
# gh_latest_asset OWNER/REPO REGEX: prints the download URL of the latest release asset whose
# name matches REGEX (uses gh when logged in, else the public API).
gh_latest_asset() {
  local repo=$1 re=$2 json
  if have gh && gh auth status >/dev/null 2>&1; then
    json=$(gh api "repos/$repo/releases/latest")
  else
    json=$(curl -fsSL "https://api.github.com/repos/$repo/releases/latest")
  fi
  printf '%s' "$json" | python3 -c '
import json, re, sys
rx = re.compile(sys.argv[1])
for a in json.load(sys.stdin).get("assets", []):
    if rx.search(a["name"]):
        print(a["browser_download_url"]); break
else:
    sys.exit(1)' "$re"
}
# gh_latest_tag OWNER/REPO
gh_latest_tag() {
  local repo=$1
  if have gh && gh auth status >/dev/null 2>&1; then
    gh api "repos/$repo/releases/latest" --jq .tag_name
  else
    curl -fsSL "https://api.github.com/repos/$repo/releases/latest" \
      | python3 -c 'import json,sys; print(json.load(sys.stdin)["tag_name"])'
  fi
}

# ---- host config (the [module.<name>] table of hosts/<host>.toml, as JSON) ----
# cfg_get KEY [DEFAULT]; cfg_list KEY (one item per line); cfg_has_item KEY ITEM
cfg_get() {
  python3 -c 'import json,sys; v=json.loads(sys.argv[1]).get(sys.argv[2], sys.argv[3] if len(sys.argv)>3 else ""); print(v if not isinstance(v,(list,dict)) else json.dumps(v))' \
    "$SETUP_CFG" "$@"
}
cfg_list() {
  python3 -c 'import json,sys; [print(x) for x in json.loads(sys.argv[1]).get(sys.argv[2], [])]' "$SETUP_CFG" "$1"
}
cfg_has_item() { cfg_list "$1" | grep -qx -- "$2"; }

# ---- files ------------------------------------------------------------------
# module_file REL: path of REL in the private overlay if it exists there, else in the public module
module_file() {
  if [ -n "${SETUP_PRIVATE_MODULE_DIR:-}" ] && [ -e "$SETUP_PRIVATE_MODULE_DIR/$1" ]; then
    printf '%s\n' "$SETUP_PRIVATE_MODULE_DIR/$1"
  else
    printf '%s\n' "$SETUP_MODULE_DIR/$1"
  fi
}
# managed_block FILE TAG CONTENT_FILE [sudo]: keep the text of CONTENT_FILE between
# "# >>> setup:TAG >>>" and "# <<< setup:TAG <<<" in FILE; idempotent.
managed_block() {
  local file=$1 tag=$2 content=$3 use_sudo=${4:-}
  local begin="# >>> setup:$tag >>>" end="# <<< setup:$tag <<<" tmp
  tmp=$(mktemp)
  if [ -f "$file" ]; then
    awk -v b="$begin" -v e="$end" '$0==b{skip=1;next} $0==e{skip=0;next} !skip' "$file" > "$tmp"
  fi
  { printf '%s\n' "$begin"; cat "$content"; printf '%s\n' "$end"; } >> "$tmp"
  if [ -f "$file" ] && cmp -s "$tmp" "$file"; then rm -f "$tmp"; keep "$file block $tag"; return 0; fi
  if dry; then rm -f "$tmp"; printf '  .  would update block %s in %s\n' "$tag" "$file"; return 0; fi
  if [ -n "$use_sudo" ]; then sudo cp "$tmp" "$file"; else cp "$tmp" "$file"; fi
  rm -f "$tmp"
  add "$file block $tag"
}
