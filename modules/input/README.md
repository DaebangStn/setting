# input

Korean input and CJK fonts. Needs a GUI session.

## What it installs

- apt `fcitx5`, `fcitx5-hangul`, the GTK3 / GTK4 / Qt5 frontends, `fcitx5-config-qt`,
  `im-config`, and the fonts `fonts-nanum`, `fonts-noto-cjk`, `fonts-noto-cjk-extra`.
- `im-config -n fcitx5` (writes `~/.xinputrc`); takes effect at the next login.
- Seeds (copied once, then owned by fcitx5) of the fcitx5 files worth carrying:
  - `~/.config/fcitx5/profile`: one group, keyboard-us + hangul, hangul as the default IM;
  - `~/.config/fcitx5/config`: hotkeys (trigger Hangul or Ctrl+Space, Shift_L as the
    alternative trigger, Super+Space group switch), behaviour defaults;
  - `~/.config/fcitx5/conf/hangul.conf`: Dubeolsik layout, Hanja on Hangul_Hanja / F9.

## Why it is shaped this way

- `conf/cached_layouts` (an 80 KB cache) and `conf/notifications.conf` (empty) are not
  carried. The GNOME input source stays plain `us` (extras' `input-sources` dconf group);
  Korean switching is fcitx5's.
- fcitx5 rewrites its files by replacing them: on the reference machine a symlinked
  `conf/hangul.conf` became a plain file within minutes (2026-11-12). So the files are seeded,
  not linked; to carry a later change back, copy the live file into `files/fcitx5/`.
