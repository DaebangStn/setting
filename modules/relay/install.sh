#!/usr/bin/env bash
# herdr-relay from its Git checkout: build with cargo, install the binary to ~/.local/bin, enable the user unit.
# Host keys ([module.relay]): repo (clone URL), dir (checkout, default ~/herdr-relay),
# role = "adapter" (the desktop running herdr) or "mic" (a laptop), adapter (ws URL, role mic).
. "$SETUP_ROOT/lib/common.sh"

dir=$(cfg_get dir "$HOME/herdr-relay"); dir=${dir/#\~/$HOME}
repo=$(cfg_get repo)
role=$(cfg_get role adapter)
case "$role" in
  adapter) pkg=herdr-relayd; unit=herdr-relayd.service ;;
  mic)     pkg=relay-mic;    unit=relay-mic.service ;;
  *) die "[module.relay] role must be adapter or mic, not $role" ;;
esac

if [ -d "$dir/.git" ]; then
  keep "checkout $dir"
else
  [ -n "$repo" ] || die "no checkout at $dir and no [module.relay] repo to clone"
  run git clone "$repo" "$dir" && add "clone $repo -> $dir"
fi

have cargo || export PATH="$HOME/.cargo/bin:$PATH"
have cargo || die "cargo missing (toolchains module)"
run cargo build --release --quiet --manifest-path "$dir/Cargo.toml" -p "$pkg"
new="$dir/target/release/$pkg"; cur="$HOME/.local/bin/$pkg"
if [ -x "$cur" ] && cmp -s "$new" "$cur"; then
  keep "$pkg in ~/.local/bin"
  changed=0
else
  run install -D -m755 "$new" "$cur" && add "$pkg -> ~/.local/bin"
  changed=1
fi

if [ "$role" = mic ]; then
  url=$(cfg_get adapter)
  [ -n "$url" ] || die "[module.relay] adapter (ws://HOST:7381/relay) missing for role mic"
  env="$HOME/.config/herdr-relay/mic.env"
  if [ "$(cat "$env" 2>/dev/null)" != "RELAY_ADAPTER=$url" ]; then
    dry || { mkdir -p "$(dirname "$env")"; printf 'RELAY_ADAPTER=%s\n' "$url" > "$env"; }
    add "$env"; changed=1
  fi
fi

if [ ! -e "$HOME/.config/systemd/user/$unit" ]; then
  warn "$unit not linked yet (links come after install.sh): run setup install relay again"
  exit 0
fi
run systemctl --user daemon-reload
if systemctl --user is-active --quiet "$unit"; then
  if [ "$changed" = 1 ]; then run systemctl --user restart "$unit" && add "restart $unit"; else keep "$unit running"; fi
else
  run systemctl --user enable --now "$unit" && add "enable --now $unit"
fi
exit 0
