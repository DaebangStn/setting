#!/usr/bin/env bash
. "$SETUP_ROOT/lib/common.sh"

for p in fcitx5 fcitx5-hangul fonts-nanum fonts-noto-cjk fonts-noto-cjk-extra; do
  pkg_installed "$p" || fail "apt $p missing"
done
check "fcitx5" fcitx5 --version
if [ -f /usr/share/fcitx5/addon/hangul.conf ]; then ok "fcitx5 hangul addon present"
else fail "fcitx5 hangul addon missing (/usr/share/fcitx5/addon/hangul.conf)"; fi
if grep -qx 'run_im fcitx5' "$HOME/.xinputrc" 2>/dev/null; then ok "im-config selects fcitx5 ($HOME/.xinputrc)"
else fail "im-config does not select fcitx5 (run: im-config -n fcitx5)"; fi
if grep -q '^Name=hangul' "$HOME/.config/fcitx5/profile" 2>/dev/null; then ok "fcitx5 profile has the hangul input method"
else fail "fcitx5 profile lacks hangul"; fi
n=$(fc-list :lang=ko family 2>/dev/null | grep -c -E 'Nanum|Noto Sans CJK|Noto Serif CJK')
if [ "$n" -gt 0 ]; then ok "Korean fonts: $n Nanum / Noto CJK families"; else fail "no Nanum / Noto CJK fonts for Korean"; fi

if ! gui; then vskip "fcitx5 running (no GUI session)"
elif pgrep -u "$USER" -x fcitx5 >/dev/null; then ok "fcitx5 running (pid $(pgrep -u "$USER" -x fcitx5 | head -n1))"
else fail "fcitx5 not running in this session (log in again after im-config)"; fi
verify_done
