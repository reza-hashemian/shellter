# Completion tuning. oh-my-zsh already ran compinit; we just restyle it.

zmodload zsh/complist

zstyle ':completion:*' menu select                       # arrow-key menu
zstyle ':completion:*' matcher-list \
  'm:{a-zA-Z}={A-Za-z}' \
  'r:|[._-]=* r:|=*' \
  'l:|=* r:|=*'                                          # fuzzy-ish, case-insensitive
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' group-name ''
zstyle ':completion:*:descriptions' format '%F{yellow}-- %d --%f'
zstyle ':completion:*:warnings'     format '%F{red}no matches%f'
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/compcache"
zstyle ':completion:*' special-dirs true                  # complete ../
zstyle ':completion:*' squeeze-slashes true

# processes: show a real ps line when completing kill
zstyle ':completion:*:*:kill:*:processes' list-colors '=(#b) #([0-9]#)*=0=01;31'
zstyle ':completion:*:*:kill:*' command 'ps -u $USER -o pid,%cpu,tty,cputime,cmd'

# ssh/scp hosts from known_hosts + ssh config, no useless localhost noise
zstyle ':completion:*:(ssh|scp|sftp|rsync|ping|mosh):*' tag-order 'hosts:-host:host hosts:-domain:domain'
zstyle ':completion:*:(ssh|scp|sftp|rsync):*:hosts-host' ignored-patterns \
  '*(.|:)*' loopback localhost broadcasthost

# don't offer files already on the line
zstyle ':completion:*:(rm|cp|mv|kill|diff):*' ignore-line other

# menu navigation with vim keys
bindkey -M menuselect 'h' vi-backward-char
bindkey -M menuselect 'k' vi-up-line-or-history
bindkey -M menuselect 'l' vi-forward-char
bindkey -M menuselect 'j' vi-down-line-or-history
bindkey -M menuselect '^[[Z' reverse-menu-complete        # shift+tab

# autosuggestions: history first, then completion; don't choke on huge buffers
ZSH_AUTOSUGGEST_STRATEGY=(history completion)
ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=20
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'
