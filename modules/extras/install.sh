#!/usr/bin/env bash
. "$SETUP_ROOT/lib/common.sh"
. "$SETUP_MODULE_DIR/lib.sh"

# ---- VS Code: extensions (settings.json / keybindings.json are links) --------
if ! want vscode; then skip "vscode (not in host key items)"
elif ! have code; then skip "vscode extensions: code not installed (desktop-apps installs it)"
else
  installed=$(code --list-extensions 2>/dev/null | tr 'A-Z' 'a-z')
  while IFS= read -r ext; do
    [ -n "$ext" ] || continue
    if printf '%s\n' "$installed" | grep -qx "$(printf '%s' "$ext" | tr 'A-Z' 'a-z')"; then keep "vscode extension $ext"
    else run code --install-extension "$ext" --force >/dev/null && add "vscode extension $ext"; fi
  done < "$(module_file files/vscode/extensions.txt)"
fi

# ---- GNOME settings: curated dconf groups ------------------------------------
if ! want dconf; then skip "dconf (not in host key items)"
elif ! gui; then skip "dconf (no GUI session)"
else
  while IFS= read -r g; do
    f=$(module_file "files/dconf/$g.ini")
    [ -f "$f" ] || { warn "dconf group $g: no $f"; continue; }
    changed=0
    while IFS=$'\t' read -r path value; do
      [ "$(dconf read "$path")" = "$value" ] && continue
      run dconf write "$path" "$value" || die "dconf write $path failed"
      changed=$((changed + 1))
    done < <(dconf_entries "$f")
    if [ "$changed" -eq 0 ]; then keep "dconf $g"; else add "dconf $g ($changed keys)"; fi
  done < <(dconf_groups)
fi

# ---- small tools -------------------------------------------------------------
# adb-unlock: the script is a link; it drives adb
if want adb-unlock; then apt_install adb || die "apt install adb failed"; else skip "adb-unlock (not in host key items)"; fi

# claude-cred-switch: a link only (python3 stdlib)
want claude-cred-switch || skip "claude-cred-switch (not in host key items)"

# transcribe: a link only; a uv inline script (faster-whisper, pyannote.audio), uv builds its env on first run
if ! want transcribe; then skip "transcribe (not in host key items)"
elif ! have uv; then warn "transcribe: uv missing (toolchains module installs it)"
else keep "transcribe (uv script)"; fi

# ccswap: Claude account switcher, a PyPI package installed as a uv tool
if ! want ccswap; then skip "ccswap (not in host key items)"
elif uv tool list 2>/dev/null | grep -q '^ccswap '; then keep "uv tool ccswap"
elif ! have uv; then warn "ccswap: uv missing (toolchains module installs it); skipped"
else run uv tool install ccswap && add "uv tool ccswap"; fi

# qr: terminal QR codes (python3-qrcode ships /usr/bin/qr)
if ! want qr; then skip "qr (not in host key items)"
elif have qr; then keep "qr ($(command -v qr))"
else apt_install python3-qrcode || die "apt install python3-qrcode failed"; fi

# github-mcp-server: latest release binary into ~/.local/bin
if ! want github-mcp-server; then skip "github-mcp-server (not in host key items)"
elif have github-mcp-server || [ -x "$HOME/.local/bin/github-mcp-server" ]; then keep "github-mcp-server"
elif dry; then printf '  .  would install the latest github/github-mcp-server Linux_%s release into %s\n' "$(uname -m)" "$HOME/.local/bin"
else
  url=$(gh_latest_asset github/github-mcp-server "_Linux_$(uname -m)\\.tar\\.gz\$") || die "github-mcp-server: no Linux_$(uname -m) asset in the latest release"
  tmp=$(mktemp -d)
  download "$url" "$tmp/gms.tar.gz" || die "download failed: $url"
  tar -xzf "$tmp/gms.tar.gz" -C "$tmp" github-mcp-server
  install -m 0755 "$tmp/github-mcp-server" "$HOME/.local/bin/github-mcp-server"
  rm -rf "$tmp"
  add "$HOME/.local/bin/github-mcp-server"
fi

# kiro-cli: the official installer; --no-modify-path because ~/.local/bin is on PATH already
# (10-path.zsh) and ~/.zshrc is a link into the setting repo
if ! want kiro-cli; then skip "kiro-cli (not in host key items)"
elif have kiro-cli || [ -x "$HOME/.local/bin/kiro-cli" ]; then keep "kiro-cli"
else
  tmp=$(mktemp -d)
  download https://cli.kiro.dev/install "$tmp/install.sh" || die "kiro-cli installer download failed"
  run bash "$tmp/install.sh" --no-modify-path && add "kiro-cli"
  rm -rf "$tmp"
fi

# kimi-code: the official installer into ~/.kimi-code; PATH comes from 30-toolchains.zsh
if ! want kimi-code; then skip "kimi-code (not in host key items)"
elif [ -x "$(kimi_bin)" ]; then keep "kimi-code ($(kimi_bin))"
else
  tmp=$(mktemp -d)
  download https://code.kimi.com/kimi-code/install.sh "$tmp/install.sh" || die "kimi-code installer download failed"
  run env KIMI_NO_MODIFY_PATH=1 bash "$tmp/install.sh" && add "kimi-code ($(kimi_bin))"
  rm -rf "$tmp"
fi
