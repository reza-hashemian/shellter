# Small comforts: terminal titles, dir colors, notifications, help.

# --- terminal title = current command / cwd --------------------------------
autoload -Uz add-zsh-hook
_set_title_precmd() { print -Pn "\e]0;%~\a"; }
_set_title_preexec() { print -Pn "\e]0;%~ ❯ ${1%% *}\a"; }
add-zsh-hook precmd  _set_title_precmd
add-zsh-hook preexec _set_title_preexec

# --- LS_COLORS -------------------------------------------------------------
if (( $+commands[dircolors] )); then
  if [[ -f "$DOTFILES/config/dircolors" ]]; then
    eval "$(dircolors -b "$DOTFILES/config/dircolors")"
  else
    eval "$(dircolors -b)"
  fi
fi

# --- notify when a long command finishes -----------------------------------
# Anything over 30s pops a desktop notification, so you can walk away from a
# training run or a big build.
_LONG_CMD_THRESHOLD=${_LONG_CMD_THRESHOLD:-30}
_notify_preexec() { _cmd_start=$SECONDS; _cmd_name=$1; }
_notify_precmd() {
  local rc=$?
  if [[ -n $_cmd_start ]]; then
    local dur=$(( SECONDS - _cmd_start ))
    if (( dur >= _LONG_CMD_THRESHOLD )) && (( $+commands[notify-send] )); then
      notify-send -u low \
        "$([[ $rc -eq 0 ]] && echo '✔' || echo '✘') ${_cmd_name%% *} — ${dur}s" \
        "${_cmd_name:0:120}"
    fi
    unset _cmd_start _cmd_name
  fi
}
add-zsh-hook preexec _notify_preexec
add-zsh-hook precmd  _notify_precmd

# --- auto-ls after cd, but only for small dirs -----------------------------
_auto_ls() {
  local n; n=$(ls -1A 2>/dev/null | wc -l)
  (( n > 0 && n <= 40 )) && ls
}
add-zsh-hook chpwd _auto_ls

# --- man pages with color (belt & braces alongside colored-man-pages) ------
export LESS_TERMCAP_mb=$'\e[1;32m' LESS_TERMCAP_md=$'\e[1;36m'
export LESS_TERMCAP_me=$'\e[0m'    LESS_TERMCAP_so=$'\e[01;33m'
export LESS_TERMCAP_se=$'\e[0m'    LESS_TERMCAP_us=$'\e[1;4;31m'
export LESS_TERMCAP_ue=$'\e[0m'

# --- a cheatsheet for everything defined in this config --------------------
cheat() {
  local f
  for f in "$DOTFILES"/zsh/conf.d/*.zsh; do
    printf '\n\033[1;35m── %s ──\033[0m\n' "${f:t:r}"
    grep -E '^(alias [a-zA-Z0-9_-]+=|[a-zA-Z0-9_-]+\(\) *\{)' "$f" \
      | sed -E 's/^alias ([^=]+)=.*/  \1/; s/^([a-zA-Z0-9_-]+)\(\).*/  \1()/' \
      | column -c "${COLUMNS:-100}"
  done
}
# same, but searchable
if (( $+commands[fzf] )); then
  cheatf() { cheat | fzf --ansi --prompt='cheat ❯ ' --height=80%; }
fi

# --- what's slow? measure shell startup ------------------------------------
zbench() { for i in {1..10}; do /usr/bin/time -f%e zsh -i -c exit; done 2>&1 | sort -n | awk '{s+=$1} END {print "avg " s/NR "s"}'; }
zprof_on() { echo "add 'zmodload zsh/zprof' to the top of zshrc, then run: zprof"; }
