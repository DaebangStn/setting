#!/usr/bin/env bash
. "$SETUP_ROOT/lib/common.sh"

apt_install zsh || die "apt install zsh failed"

# Login shell (host key login_shell = false leaves it alone)
if [ "$(cfg_get login_shell true)" = False ]; then
  skip "login shell (host file: login_shell = false)"
else
  zsh_path=$(command -v zsh || echo /usr/bin/zsh)
  cur=$(getent passwd "$USER" | cut -d: -f7)
  if [ "$cur" = "$zsh_path" ]; then keep "login shell $cur"
  else sudo_run chsh -s "$zsh_path" "$USER" && add "login shell $zsh_path (takes effect at next login)"; fi
fi

# antigen: the single-file plugin manager, latest from upstream. Its bundles (oh-my-zsh and the
# zsh-users plugins listed in 00-antigen.zsh) are cloned by antigen itself on the first
# interactive zsh start.
if [ -s "$HOME/.antigen.zsh" ]; then keep "$HOME/.antigen.zsh"
else
  download https://raw.githubusercontent.com/zsh-users/antigen/master/bin/antigen.zsh "$HOME/.antigen.zsh" \
    && add "$HOME/.antigen.zsh"
fi

