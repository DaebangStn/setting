# nvim

Neovim with the user's LazyVim config. Independent of herdr.

## What it installs

- **nvim binary**: the latest stable release tarball from github.com/neovim/neovim, unpacked
  into `~/.local/opt/nvim` and linked as `~/.local/bin/nvim`. When the `nvim` already on
  `PATH` is as new or newer (a `-dev` build counts as its base version), it is kept. No
  version is pinned.
- **clipboard tool** (GUI hosts): `xsel` (X11), plus `wl-clipboard` on a Wayland session.
- **plugins**: LazyVim and its plugins at their latest commits. `lazy-lock.json` is not
  tracked (`files/nvim/.gitignore`), so a new machine resolves the newest commits. The install
  syncs them once with `nvim --headless "+Lazy! sync" +qa` when `LazyVim` is not yet in
  `~/.local/share/nvim/lazy`.
- **config**: `files/nvim` is linked as `~/.config/nvim` (the LazyVim starter layout, without
  the starter's `.git`).

## `plugin/mouse-clipboard.lua`

The only behaviour added to the starter besides the Ctrl+/ comment mappings in
`lua/config/keymaps.lua`:

1. **Live display probe.** A long-lived terminal server (herdr, tmux, ...) hands its panes the
   `DISPLAY` / `XAUTHORITY` it started with. After a re-login the X server can come back under
   another display number and the clipboard provider finds no display. The probe takes the
   first display where `xsel` answers: the current `DISPLAY`, then the `systemctl --user
   show-environment` session's `DISPLAY` / `XAUTHORITY`, then every `/tmp/.X11-unix/X<n>`
   socket the user owns. No display number is assumed. On Wayland (`WAYLAND_DISPLAY` set and
   `wl-copy` present) it does nothing, since the wl-clipboard provider needs no X display.
2. **Mouse copy.** Visual-mode `<LeftRelease>` and `<2-LeftRelease>` run `"+y`: releasing a
   drag or a double-click selection copies it to the system clipboard; nvim keeps the mouse
   (click moves the cursor, the wheel scrolls).

Load order: `init.lua` starts lazy.nvim, which sources the config's `plugin/` files during
startup. Neovim loads its clipboard provider lazily and caches the verdict in
`g:loaded_clipboard_provider`; if anything loaded it before the probe ran, the probe reloads it
after fixing the display (`unlet g:loaded_clipboard_provider | runtime
autoload/provider/clipboard.vim`), so the order cannot break the clipboard.

## Verify

`verify.sh`: `nvim` runs; a headless start of the real config prints no errors; the two mouse
copy mappings are defined (VeryLazy is fired by hand, because it never fires headless);
`has('clipboard')` is 1 on GUI hosts, which also holds when the shell's `DISPLAY` is stale.
The mouse itself (drag, double-click, click, wheel) needs a terminal that sends mouse events;
it is a manual check (`skip` line).

## Caveats

- The first start on a new machine clones lazy.nvim and the plugins (network).
- The starter's `lazyvim.json` is kept (LazyVim records its news/version state there).
