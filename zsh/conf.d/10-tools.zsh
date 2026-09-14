# Modern CLI tools — every block is guarded, so a missing binary is a no-op.

# --- eza / exa (ls) --------------------------------------------------------
if (( $+commands[eza] )); then
  alias ls='eza --group-directories-first --icons=auto'
  alias ll='eza -lg --group-directories-first --icons=auto --git --time-style=long-iso'
  alias la='eza -lag --group-directories-first --icons=auto --git'
  alias lt='eza --tree --level=2 --icons=auto --group-directories-first'
  alias ltt='eza --tree --level=4 --icons=auto -I ".git|node_modules|__pycache__|.venv"'
  alias lsize='eza -lag --sort=size --reverse --total-size'
  alias lnew='eza -lag --sort=modified --reverse'
else
  alias ls='ls --color=auto --group-directories-first'
  alias ll='ls -lh'
  alias la='ls -lah'
fi

# --- bat (cat) -------------------------------------------------------------
if (( $+commands[batcat] )) && ! (( $+commands[bat] )); then
  alias bat='batcat'                       # so you can still type `bat` on debian
fi
# Debian/Ubuntu ship the binary as `batcat`; cargo/brew install it as `bat`.
# Resolve it once so aliases and functions don't depend on alias expansion.
BAT_BIN=${commands[bat]:-$commands[batcat]}
if [[ -n $BAT_BIN ]]; then
  export BAT_THEME="${BAT_THEME:-ansi}"
  alias cat="$BAT_BIN --paging=never --style=plain"
  alias catn="$BAT_BIN --paging=never"     # with line numbers + git gutter
  # colorized --help  (`h ls` instead of `ls --help`)
  h() { "$@" --help 2>&1 | $BAT_BIN --plain --language=help --paging=never; }
  # use bat to colorize man pages when nvim isn't the pager
  export MANROFFOPT='-c'
fi

# --- fd --------------------------------------------------------------------
(( $+commands[fdfind] )) && ! (( $+commands[fd] )) && alias fd='fdfind'

# --- ripgrep ---------------------------------------------------------------
if (( $+commands[rg] )); then
  alias rg='rg --smart-case --hidden --glob "!.git"'
  alias rgf='rg --files'                                 # list files rg would search
  export RIPGREP_CONFIG_PATH="$DOTFILES/config/ripgreprc"
fi

# --- zoxide (smarter cd) ---------------------------------------------------
if (( $+commands[zoxide] )); then
  # --cmd cd replaces cd properly: bare `cd`, `cd -`, `cd ~` and `cd ../x` all
  # keep working, and `cd partial-name` jumps by frecency. An `alias cd=z`
  # would break the first three.
  # This also defines `cdi` — the interactive fzf picker.
  eval "$(zoxide init zsh --cmd cd)"
fi

# --- fzf -------------------------------------------------------------------
# Prefer a newer fzf shipped with a plugin manager over the distro one: Debian
# ships 0.38, too old for `fzf --zsh` and stricter about colour names.
for _p in "$HOME/.local/share/nvim/lazy/fzf/bin"; do
  [[ -x "$_p/fzf" ]] && path=("$_p" $path) && break
done
unset _p
hash -r

if (( $+commands[fzf] )); then
  # keybindings/completion — path differs per distro
  for _p in /usr/share/doc/fzf/examples /usr/share/fzf "$HOME/.fzf/shell" \
            "$HOME/.local/share/nvim/lazy/fzf/shell"; do
    [[ -f "$_p/key-bindings.zsh" ]] && source "$_p/key-bindings.zsh"
    [[ -f "$_p/completion.zsh"   ]] && source "$_p/completion.zsh"
  done
  unset _p

  export FZF_DEFAULT_OPTS="
    --height=60% --layout=reverse --border=rounded --info=inline
    --prompt='❯ ' --pointer='▶' --marker='✓'
    --bind='ctrl-/:toggle-preview,ctrl-a:select-all,ctrl-y:execute-silent(echo {} | ${${commands[wl-copy]:-$commands[xclip]}:-cat})'
    --color=fg:-1,bg:-1,hl:cyan,fg+:white,bg+:#2a2a37,hl+:bright-cyan
    --color=info:blue,prompt:magenta,pointer:magenta,marker:green,spinner:blue,header:grey
  "
  if (( $+commands[fd] || $+commands[fdfind] )); then
    _FD=${commands[fd]:-$commands[fdfind]}
    export FZF_DEFAULT_COMMAND="$_FD --type f --hidden --follow --exclude .git"
    export FZF_ALT_C_COMMAND="$_FD --type d --hidden --follow --exclude .git"
    unset _FD
  fi
  export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
  # previews run in a subshell — no aliases there, so use resolved paths
  export FZF_CTRL_T_OPTS="--preview '${BAT_BIN:-cat} --color=always --style=numbers {} 2>/dev/null || cat {}'"
  export FZF_ALT_C_OPTS="--preview 'eza --tree --level=2 --color=always {} 2>/dev/null || ls {}'"
  export FZF_CTRL_R_OPTS="--preview 'echo {}' --preview-window=down:3:hidden:wrap --bind='?:toggle-preview'"
fi

# --- delta / diff ----------------------------------------------------------
(( $+commands[delta] )) && export GIT_PAGER='delta'
(( $+commands[difft]  )) && alias dft='difft'

# --- misc quality of life --------------------------------------------------
(( $+commands[btop] ))   && alias top='btop'
(( $+commands[duf]  ))   && alias df='duf'
(( $+commands[dust] ))   && alias du='dust'
(( $+commands[procs] ))  && alias ps='procs'
(( $+commands[tldr] ))   && alias tl='tldr'
(( $+commands[nvim] ))   && alias vim='nvim' && alias v='nvim'

# --- direnv (per-project env, huge for ML repos) ---------------------------
(( $+commands[direnv] )) && eval "$(direnv hook zsh)"
