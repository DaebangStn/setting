# terminal

Ghostty as the terminal, its font, and the GNOME keys around it. Needs a GUI session.

## What it installs

- **Ghostty** from the `mkasberg/ghostty-ubuntu` PPA (`add-apt-repository`, which writes the
  deb822 `.sources` file with the PPA key embedded; Ubuntu has no ghostty package). Latest
  package of the PPA.
- **`~/.config/ghostty/config`** (link): font size 11, theme "12-bit Rainbow" with two palette
  overrides (ANSI blue 4 and 12 lightened), small padding, and the quick terminal (top, 60 %)
  on `global:f4`. Ghostty is chosen for the Kitty graphics protocol that herdr's LaTeX layer
  uses.
- **JetBrainsMono Nerd Font**: the latest nerd-fonts release's `JetBrainsMono.tar.xz`,
  unpacked into `~/.local/share/fonts` (all six families: regular, Mono, Propo, each with and
  without ligatures), then `fc-cache`.
- **GNOME custom keys** (gsettings), host key `keys = ["hrdrop", "ksnip"]` (default both):
  - F4 → `$HOME/.local/bin/hrdrop` (the herdr drop-down; `hrdrop` is installed by the herdr
    module). GNOME 46 on X11 has no GlobalShortcuts portal, so Ghostty's own `global:f4`
    does not fire there; the GNOME key does.
  - Print → `$HOME/.local/bin/ksnip-last-rect`, and GNOME's `show-screenshot-ui` is unbound
    from Print so the custom key receives it.
  Existing slots are matched by binding + command; a slot with the same binding but another
  command is repointed; otherwise the first free `customN` slot is used.
- **`~/.local/bin/ksnip-last-rect`** (link): captures ksnip's last rectangle (read from
  `~/.config/ksnip/ksnip.conf`) with `maim` and opens it in ksnip, bypassing ksnip's
  dual-monitor stride bug. apt `maim`, `ksnip`, `libnotify-bin` come with it.
- **`~/.config/autostart/hrdrop.desktop`**: preloads the hidden drop-down 5 s after login so F4
  is instant. Desktop files cannot expand `$HOME`, so it is rendered from
  `files/hrdrop.desktop.in` with this user's home, not linked; an existing file that differs
  is reported and left alone.

## Why it is shaped this way

- No `depends = ["herdr"]`: the keys and the autostart only store the path of `hrdrop`, so
  the install order does not matter and a host without herdr can still take Ghostty.
  `verify.sh` fails while `hrdrop` is missing, and `install.sh` warns.
- Paths in gsettings are written with this user's `$HOME` at install time.

## Caveats

- A Wayland session (Ubuntu 26.04) has no `maim` capture and needs a different Print tool;
  this module targets GNOME on X11 (Ubuntu 24.04).
