# shellcheck shell=bash
# GNOME custom keybindings, for the modules that own one (terminal, regionshot). Source after lib/common.sh.
KB_SCHEMA=org.gnome.settings-daemon.plugins.media-keys
KB_BASE=/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings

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

# kb_set LABEL COMMAND BINDING: keeps the slot if it is there, repoints one with the same binding, else adds a slot
kb_set() {
  local label=$1 cmd=$2 binding=$3 p n list; local -a paths
  if p=$(kb_find "$binding" "$cmd"); then keep "key $binding -> $cmd ($p)"; return; fi
  if p=$(kb_find "$binding"); then
    run gsettings set "$KB_SCHEMA.custom-keybinding:$p" command "$cmd"
    run gsettings set "$KB_SCHEMA.custom-keybinding:$p" name "$label"
    add "key $binding -> $cmd ($p, repointed)"; return
  fi
  # a new slot: first free customN
  mapfile -t paths < <(kb_paths)
  n=0; while printf '%s\n' "${paths[@]}" | grep -qx "$KB_BASE/custom$n/"; do n=$((n + 1)); done
  p="$KB_BASE/custom$n/"
  list=$(printf '%s\n' "${paths[@]}" "$p" | sed '/^$/d' | python3 -c 'import sys; print(repr([l.strip() for l in sys.stdin]))')
  run gsettings set "$KB_SCHEMA.custom-keybinding:$p" name "$label"
  run gsettings set "$KB_SCHEMA.custom-keybinding:$p" command "$cmd"
  run gsettings set "$KB_SCHEMA.custom-keybinding:$p" binding "$binding"
  run gsettings set "$KB_SCHEMA" custom-keybindings "$list"
  add "key $binding -> $cmd ($p)"
}
