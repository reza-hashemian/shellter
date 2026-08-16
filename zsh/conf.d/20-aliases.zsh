# General aliases. Tool-specific ones live in their own conf.d file.

# navigation
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias -- -='cd -'
alias d='dirs -v | head -10'

# safety nets on destructive commands
alias rm='rm -I --preserve-root'
alias cp='cp -i'
alias mv='mv -i'
alias ln='ln -i'
alias chown='chown --preserve-root'
alias chmod='chmod --preserve-root'
alias mkdir='mkdir -pv'

# system
alias please='sudo'
alias fuck='sudo $(fc -ln -1)'          # rerun last command as root
alias path='echo -e ${PATH//:/\\n}'
alias reload='exec zsh'
alias zshrc='$EDITOR $DOTFILES/zsh/zshrc'
alias dots='cd $DOTFILES'
alias now='date +"%Y-%m-%d %H:%M:%S"'
alias week='date +%V'
alias timestamp='date +%s'

# disk / process
alias dfh='df -hT -x tmpfs -x devtmpfs'
alias duh='du -sh * 2>/dev/null | sort -rh | head -20'
alias psg='ps aux | grep -v grep | grep -i'
alias mem='free -h'
alias cpu='lscpu | head -20'
alias watchmem='watch -n1 free -h'

# text
alias grep='grep --color=auto'
alias egrep='egrep --color=auto'
alias sortu='sort -u'
alias count='sort | uniq -c | sort -rn'
alias trim="sed 's/^[ \t]*//;s/[ \t]*$//'"

# archives
alias targz='tar -czvf'
alias untar='tar -xvf'

# clipboard (wayland/x11 agnostic)
if (( $+commands[wl-copy] )); then
  alias pbcopy='wl-copy'; alias pbpaste='wl-paste'
elif (( $+commands[xclip] )); then
  alias pbcopy='xclip -selection clipboard'; alias pbpaste='xclip -selection clipboard -o'
fi

# tmux
alias t='tmux'
alias ta='tmux attach -t'
alias tn='tmux new -s'
alias tls='tmux ls'
alias tk='tmux kill-session -t'

# quick http server in cwd
alias serve='python3 -m http.server'

# global aliases — pipe shortcuts (zsh-only sugar, used a lot once you learn them)
alias -g G='| grep -i'
alias -g L='| less'
alias -g H='| head -20'
alias -g T='| tail -20'
alias -g C='| wc -l'
alias -g J='| jq .'
alias -g NE='2>/dev/null'
alias -g NUL='>/dev/null 2>&1'

# suffix aliases — `foo.py` runs it, `notes.md` opens the editor
alias -s {py}=python3
alias -s {md,txt,json,yaml,yml,toml,conf,cfg,ini}="$EDITOR"
alias -s {jpg,jpeg,png,gif,pdf}='xdg-open'
