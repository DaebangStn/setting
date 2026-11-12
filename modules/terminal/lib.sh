# shellcheck shell=bash
# Shared by install.sh and verify.sh: the GNOME custom keybindings this module owns.
# Host key keys = ["hrdrop", "ksnip"] picks them (default: both).
KB_SCHEMA=org.gnome.settings-daemon.plugins.media-keys
# shellcheck disable=SC2034  # used by install.sh
KB_BASE=/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings

# want_key NAME: is this key selected by the host file (default: all)?
want_key() {
  if [ "$(cfg_get keys __unset__)" = __unset__ ]; then return 0; fi
  cfg_has_item keys "$1"
}

# key_spec NAME: prints "label|command|binding"
key_spec() {
  case "$1" in
    hrdrop) printf '%s|%s|%s\n' "herdr drop-down" "$HOME/.local/bin/hrdrop" "F4" ;;
    ksnip)  printf '%s|%s|%s\n' "ksnip last rect" "$HOME/.local/bin/ksnip-last-rect" "Print" ;;
  esac
}

kb_paths() {
  gsettings get "$KB_SCHEMA" custom-keybindings 2>/dev/null \
    | python3 -c 'import ast,sys; s=sys.stdin.read().strip().removeprefix("@as "); [print(p) for p in ast.literal_eval(s or "[]")]'
}
kb_get() { gsettings get "$KB_SCHEMA.custom-keybinding:$1" "$2" 2>/dev/null | sed "s/^'//; s/'\$//"; }

# kb_find BINDING COMMAND: prints the path of a slot with this binding (and command, if given)
kb_find() {
  local p
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    if [ "$(kb_get "$p" binding)" = "$1" ] && { [ -z "${2:-}" ] || [ "$(kb_get "$p" command)" = "$2" ]; }; then
      printf '%s\n' "$p"; return 0
    fi
  done < <(kb_paths)
  return 1
}
