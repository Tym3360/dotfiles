# ============================================
# Homebrew (first, so everything else resolves)
# ============================================
eval "$(/opt/homebrew/bin/brew shellenv)"

# ============================================
# Path
# ============================================
export PATH="$HOME/.local/bin:$PATH"
export PATH="$(brew --prefix)/opt/llvm/bin:$PATH"

# ============================================
# Editor
# ============================================
export EDITOR='nvim'
export VISUAL='nvim'

# ============================================
# Completions (Tab-driven by fzf-tab, fish-style menu)
# ============================================
FPATH="$(brew --prefix)/share/zsh/site-functions:${FPATH}"

autoload -Uz compinit
mkdir -p "$HOME/.cache/zsh"
if [[ -f "$HOME/.cache/zsh/zcompdump" ]]; then
  compinit -d "$HOME/.cache/zsh/zcompdump" -C   # cached fast path
else
  compinit -d "$HOME/.cache/zsh/zcompdump"      # first build of the cache
fi

# fzf-tab must be sourced AFTER compinit
source "$(brew --prefix)/opt/fzf-tab/share/fzf-tab/fzf-tab.zsh"

# case-insensitive matching, like fish
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}'
# keep the standard comp descriptors readable inside the fzf menu
zstyle ':completion:*:descriptions' format '[%d]'

# ============================================
# Zsh options & history (Atuin takes over storage)
# ============================================
setopt AUTO_CD               # cd by typing a directory name
setopt CORRECT               # spelling correction for commands
setopt SHARE_HISTORY         # share history between sessions
setopt INTERACTIVE_COMMENTS  # allow comments in interactive commands
setopt HIST_IGNORE_ALL_DUPS  # drop older duplicates, feed Atuin cleaner data
setopt HIST_IGNORE_SPACE     # commands starting with a space stay out of history
setopt HIST_REDUCE_BLANKS    # trim excess whitespace from history entries
setopt RM_STAR_WAIT          # pause 10s before `rm *` can do damage

# ============================================
# Shell integrations
# ============================================
eval "$(starship init zsh)"
eval "$(zoxide init zsh)"
eval "$(fzf --zsh)"

# Atuin: history replacement, binds Ctrl+R and Up
# Homebrew-managed binary (/opt/homebrew/bin/atuin) — no self-managed copy in PATH.
eval "$(atuin init zsh)"

# zsh-autosuggestions: fish-like ghost suggestions from history / completion
source "$(brew --prefix)/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'
ZSH_AUTOSUGGEST_STRATEGY=(history completion)

# Smart Tab — fish-style: accept the grey suggestion when one is visible,
# otherwise open the fzf-tab menu. Pressed twice: first accepts, second opens menu.
# Must be bound AFTER autosuggestions + fzf-tab, BEFORE syntax-highlighting (below).
_tab_smart() {
  if [[ -n "$POSTDISPLAY" ]]; then
    zle autosuggest-accept     # a ghost suggestion is showing -> take it
  else
    zle fzf-tab-complete       # no suggestion -> fuzzy completion menu
  fi
}
zle -N _tab_smart
bindkey '\t' _tab_smart

# zsh-syntax-highlighting: colorize commands as you type.
# Must be sourced LAST, after every other widget-binding tool above.
source "$(brew --prefix)/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"

# ============================================
# fzf
# ============================================
# fzf — Tokyo Night (night), same palette as starship.toml & atuin theme.
# fzf-tab inherits this, too, since it shells out to fzf with FZF_DEFAULT_OPTS.
export FZF_DEFAULT_OPTS="
--height 60%
--layout=reverse
--border
--inline-info
--preview-window right:60%:wrap
--bind 'ctrl-/:toggle-preview'
--bind 'ctrl-u:preview-page-up'
--bind 'ctrl-d:preview-page-down'
--color=bg+:#292e42,bg:#1a1b26,spinner:#e0af68,hl:#f7768e
--color=fg:#a9b1d6,header:#f7768e,info:#bb9af7,pointer:#7aa2f7
--color=marker:#7dcfff,fg+:#c0caf5,prompt:#bb9af7,hl+:#f7768e
--color=border:#7aa2f7
"

if command -v fd &> /dev/null; then
  export FZF_DEFAULT_COMMAND='fd --type f --hidden --follow --exclude .git --exclude node_modules'
  export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
  export FZF_ALT_C_COMMAND='fd --type d --hidden --follow --exclude .git --exclude node_modules'
fi

if command -v bat &> /dev/null; then
  export FZF_CTRL_T_OPTS="--preview 'bat --color=always --style=numbers --line-range=:500 {}'"
else
  export FZF_CTRL_T_OPTS="--preview 'cat {}'"
fi

# ============================================
# Aliases
# ============================================
# eza (ls replacement) — global defaults live in ~/.config/eza/{config.yml,theme.yml}
alias ls='eza'
alias ll='eza -l --header --icons --git'
alias la='eza -la --header --icons --git'
alias lt='eza -l --sort=oldest --header --icons --git'
alias tree='eza --tree --git-ignore'

# Git
alias lg='lazygit'
alias gcb='git checkout $(git branch -a | fzf | sed "s/remotes\/origin\///" | sed "s/^\* //" | xargs)'
alias gshow='git show $(git log --oneline | fzf | awk "{print \$1}")'
alias glog='git log --oneline --graph --decorate | fzf --preview "git show --color=always {1}" --bind "enter:execute(git show {1} | less -R)"'

# Interactive fzf helpers
alias fkill='kill -9 $(ps aux | fzf -m | awk "{print \$2}")'

# Docker helpers
alias dps='docker ps -a | fzf --header-lines=1 | awk "{print \$1}"'
alias dkill='docker kill $(docker ps -a | fzf --header-lines=1 | awk "{print \$1}")'
alias dlogs='docker logs -f $(docker ps -a | fzf --header-lines=1 | awk "{print \$1}")'

alias cb='nocorrect cb'

# ============================================
# Functions
# ============================================

# Interactive history search over the atuin DB — the same SQLite + fuzzy engine
# behind Ctrl+R and Up. The selection lands on the prompt line for editing
# before running (old fzf version executed immediately; Ctrl+R still does that).
fh() {
  local sel
  sel=$(atuin search "$@")
  [[ -n "$sel" ]] && print -z "${sel#__atuin_accept__:}"
}

# Search file contents and open in editor
fag() {
  local file
  file=$(rg --line-number --color=always "$1" 2>/dev/null | fzf --ansi --delimiter ':' --preview 'bat --color=always --highlight-line {2} {1}' --preview-window '+{2}/2' | cut -d':' -f1)
  [ -n "$file" ] && nvim "$file"
}

# Interactive git add
gaf() {
  git ls-files -m -o --exclude-standard | fzf -m --preview 'git diff --color=always {} | head -200' | xargs git add
}

# Find and replace in multiple files
frep() {
  if [ $# -ne 2 ]; then
    echo "Usage: frep <search> <replace>"
    return 1
  fi
  rg -l "$1" 2>/dev/null | fzf -m --preview "rg --color=always -C 3 '$1' {}" | xargs sed -i '' "s/$1/$2/g"
}

# yazi: quit with cd-on-quit support
function y() {
  local tmp cwd; tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
  command yazi "$@" --cwd-file="$tmp"
  IFS= read -r -d '' cwd < "$tmp"
  [ "$cwd" != "$PWD" ] && [ -d "$cwd" ] && builtin cd -- "$cwd" || builtin true
  command rm -f -- "$tmp"
}

# ============================================
# Startup
# ============================================
fastfetch
