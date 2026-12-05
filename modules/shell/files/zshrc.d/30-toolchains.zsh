# Toolchain hooks and PATH entries (the toolchains are installed by the toolchains module).
# Installers must not edit ~/.zshrc (a link into the setting repo); their lines live here.

# pixi
export PATH="$HOME/.pixi/bin:$PATH"

# nvm
export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"  # This loads nvm
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion

# bun completions
[ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"

# kimi-code
export PATH="$HOME/.kimi-code/bin:$PATH"
