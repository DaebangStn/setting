# shellcheck shell=bash
# Shared by install.sh and verify.sh.
# want ITEM: host key items = [...] picks items (default: all). Items: vscode dconf adb-unlock
# claude-cred-switch ccswap qr github-mcp-server kiro-cli kimi-code
want() {
  if [ "$(cfg_get items __unset__)" = __unset__ ]; then return 0; fi
  cfg_has_item items "$1"
}

# dconf_groups: the selected group files (host key dconf = [...], default: every files/dconf/*.ini)
dconf_groups() {
  local g
  if [ "$(cfg_get dconf __unset__)" = __unset__ ]; then
    for g in "$SETUP_MODULE_DIR"/files/dconf/*.ini; do basename "$g" .ini; done
  else
    cfg_list dconf
  fi
}

# dconf_entries FILE: one "path<TAB>value" line per key of a dconf-dump-style file
dconf_entries() {
  python3 - "$1" <<'PY'
import sys
MARK = "  # privacy-scan: allow"
sec = None
for line in open(sys.argv[1], encoding="utf-8"):
    line = line.rstrip("\n")
    # a value may carry the public repo's privacy-scan marker (e.g. extension ids with "@")
    if line.endswith(MARK):
        line = line[: -len(MARK)]
    if not line.strip() or line.lstrip().startswith("#"):
        continue
    if line.startswith("[") and line.endswith("]"):
        sec = line[1:-1].strip("/")
        continue
    k, v = line.split("=", 1)
    print(f"/{sec}/{k}\t{v}")
PY
}

kimi_bin() { printf '%s\n' "$HOME/.kimi-code/bin/kimi"; }
