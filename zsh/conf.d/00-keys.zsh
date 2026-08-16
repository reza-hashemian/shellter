# Keybindings — emacs base with the edits that actually matter day to day.
bindkey -e

# word-wise movement / deletion that respects paths
autoload -U select-word-style && select-word-style bash
bindkey '^[[1;5C' forward-word          # ctrl+right
bindkey '^[[1;5D' backward-word         # ctrl+left
bindkey '^H'      backward-kill-word    # ctrl+backspace
bindkey '^[[3;5~' kill-word             # ctrl+del
bindkey '^[[3~'   delete-char
bindkey '^[[H'    beginning-of-line
bindkey '^[[F'    end-of-line
bindkey '^U'      backward-kill-line    # bash-like, not kill-whole-line

# up/down search history by what you've already typed
bindkey '^[[A' history-substring-search-up
bindkey '^[[B' history-substring-search-down
bindkey '^P'   history-substring-search-up
bindkey '^N'   history-substring-search-down
HISTORY_SUBSTRING_SEARCH_HIGHLIGHT_FOUND='bg=cyan,fg=black,bold'

# ctrl+z toggles: suspend, then ctrl+z again resumes (no more `fg`)
_zsh_fg() { if [[ $#BUFFER -eq 0 ]]; then fg 2>/dev/null; zle redisplay; else zle push-input; fi }
zle -N _zsh_fg && bindkey '^Z' _zsh_fg

# alt+e: edit the current command line in $EDITOR
autoload -U edit-command-line && zle -N edit-command-line
bindkey '^[e' edit-command-line

# alt+. inserts last arg of previous command (repeatable)
bindkey '^[.' insert-last-word

# accept autosuggestion word-by-word with ctrl+f / whole with →
bindkey '^F' forward-word
