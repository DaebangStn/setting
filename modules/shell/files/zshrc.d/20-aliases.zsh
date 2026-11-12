# =============== Aliases ===============

alias ccp='xsel -i -b'
alias ur='uv run'
pr() { pixi run "$@"; }

# Git commands
alias gitrst='git restore . && git clean -fd && git fetch --all && git pull'
alias gitconfigpush='git add . && git commit -m "config" && git push'
alias gitrebase='git fetch && git rebase'
