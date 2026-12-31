# regionshot

The user's own capture program, in place of ksnip (user, 2026-12-31): it freezes the screen, then takes a region, a
window, one monitor or all of them, puts it on the clipboard and in `~/Pictures`, and opens it in a small editor
that stays in the tray. What it does and why it is fast is in its own repo (README and the comment at the top of
`src/regionshot.c`); this module only builds it from the checkout and wires it into GNOME.

- **Build**: apt headers (X11, Xrender, Xrandr, Xcomposite, GL, zlib, GTK 3), then `make install` to `~/.local`.
- **Keys**: Print and Ctrl+Alt+S, the two ksnip had, both start `regionshot`; GNOME's `show-screenshot-ui` is
  unbound from Print so that the custom key receives it. The helpers are `lib/gnome-keys.sh`.
- **Autostart**: `~/.config/autostart/regionshot.desktop` runs `regionshot --resident`, which also starts the tray icon.
- **Update**: `git -C ~/regionshot pull`, then `./setup install regionshot`. A running copy is not restarted, because
  the editor may hold marks that are not saved: quit it from the tray, then press Print.
- X11 only. A Wayland session needs another tool.

## Host keys (`[module.regionshot]`)

| key | default | meaning |
|---|---|---|
| `repo` | — | clone URL, used when `dir` has no checkout (a private repo: `gh auth login` first) |
| `dir` | `~/regionshot` | the checkout |
