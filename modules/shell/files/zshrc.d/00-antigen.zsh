# antigen + oh-my-zsh (robbyrussell), bundles and theme.
source $HOME/.antigen.zsh

# antigen rebuilds its bundle cache only when a file listed here is newer than its .zwc.
# List this fragment too, or a bundle edited below would not load until `antigen reset`.
ANTIGEN_CHECK_FILES=("${ZDOTDIR:-$HOME}/.zshrc" "${ZDOTDIR:-$HOME}/.zshrc.d/00-antigen.zsh")

antigen use oh-my-zsh

# Bundles from the default repo (robbyrussell's oh-my-zsh).
antigen bundle git
antigen bundle heroku
antigen bundle pip
antigen bundle lein
antigen bundle command-not-found

# Syntax highlighting bundle.
antigen bundle zsh-users/zsh-syntax-highlighting
antigen bundle zsh-users/zsh-completions
antigen bundle zsh-users/zsh-autosuggestions

# Load the theme.
antigen theme robbyrussell

# Prevent overriding title for the Windows Terminal
DISABLE_AUTO_TITLE="true"

antigen apply

# Set title for the Windows Terminal
precmd() {
    echo -ne "\033]0;$(hostname)\007"
}
