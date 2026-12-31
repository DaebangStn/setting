#!/usr/bin/env bash
# regionshot from its Git checkout: build, install to ~/.local, autostart, GNOME keys.
# Host keys ([module.regionshot]): repo (clone URL), dir (checkout, default ~/regionshot).
. "$SETUP_ROOT/lib/common.sh"
. "$SETUP_ROOT/lib/gnome-keys.sh"

apt_install git make gcc pkg-config libx11-dev libxrender-dev libxrandr-dev libxcomposite-dev libgl-dev zlib1g-dev libgtk-3-dev || die "apt install failed"

dir=$(cfg_get dir "$HOME/regionshot"); dir=${dir/#\~/$HOME}
repo=$(cfg_get repo)
if [ -d "$dir/.git" ]; then
  keep "checkout $dir"
else
  [ -n "$repo" ] || die "no checkout at $dir and no [module.regionshot] repo to clone"
  run git clone --quiet "$repo" "$dir" && add "clone $repo -> $dir"
fi

run make --silent -C "$dir" || die "regionshot does not build"
bin="$HOME/.local/bin"
if cmp -s "$dir/build/regionshot" "$bin/regionshot" && cmp -s "$dir/build/regionshot-edit" "$bin/regionshot-edit"; then
  keep "regionshot and regionshot-edit in $bin"
else
  run make --silent -C "$dir" install && add "regionshot and regionshot-edit -> $bin"
  # not restarted here: the tray program may hold marks that are not saved
  if pgrep -u "$(id -u)" -x regionshot >/dev/null; then warn "the old version still runs: quit it from its tray icon, then press Print"; fi
fi

# Desktop files cannot expand $HOME, so this one is rendered, not linked.
dst="$HOME/.config/autostart/regionshot.desktop"
tmp=$(mktemp)
printf '[Desktop Entry]\nType=Application\nName=regionshot\nExec=%s --resident\nComment=Screen capture, waiting for Print\nIcon=applets-screenshooter\n' "$bin/regionshot" > "$tmp"
if cmp -s "$tmp" "$dst"; then keep "$dst"
else run mkdir -p "$(dirname "$dst")"; run install -m 0644 "$tmp" "$dst" && add "$dst"; fi
rm -f "$tmp"

kb_set "regionshot" "$bin/regionshot" Print
kb_set "regionshot (Ctrl+Alt+S)" "$bin/regionshot" "<Control><Alt>s"
# Print must not be grabbed by GNOME's own screenshot UI, or the custom key never fires.
if [ "$(gsettings get org.gnome.shell.keybindings show-screenshot-ui 2>/dev/null)" = "@as []" ]; then
  keep "GNOME screenshot UI unbound from Print"
else
  run gsettings set org.gnome.shell.keybindings show-screenshot-ui "[]" && add "GNOME screenshot UI unbound from Print"
fi
exit 0
