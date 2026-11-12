#!/usr/bin/env bash
. "$SETUP_ROOT/lib/common.sh"

apt_install fcitx5 fcitx5-hangul fcitx5-config-qt fcitx5-frontend-gtk3 fcitx5-frontend-gtk4 \
  fcitx5-frontend-qt5 im-config fonts-nanum fonts-noto-cjk fonts-noto-cjk-extra \
  || die "apt install failed"

# im-config writes ~/.xinputrc (per user, no sudo); the session picks it up at the next login.
if grep -qx 'run_im fcitx5' "$HOME/.xinputrc" 2>/dev/null; then
  keep "input method fcitx5 ($HOME/.xinputrc)"
else
  run im-config -n fcitx5 && add "input method fcitx5 ($HOME/.xinputrc)"
  warn "log out and back in for fcitx5 to become the session's input method"
fi

# fcitx5 saves its files by replacing them (a link became a plain file within minutes on the
# reference machine), so they are seeded, not linked: copied when absent, left alone after.
for rel in profile config conf/hangul.conf; do
  src=$(module_file "files/fcitx5/$rel"); dst="$HOME/.config/fcitx5/$rel"
  if [ -L "$dst" ]; then
    run cp --remove-destination "$(readlink -f "$dst")" "$dst" && add "$dst link turned into a plain file"
  elif [ ! -e "$dst" ]; then
    run install -D -m 0644 "$src" "$dst" && add "$dst seeded from the repo"
  elif cmp -s "$src" "$dst"; then keep "$dst"
  else keep "$dst (differs from the repo copy; fcitx5 owns it now)"; fi
done
