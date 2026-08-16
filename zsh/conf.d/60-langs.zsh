# Language runtimes. nvm/pyenv/rbenv are lazy-loaded — sourcing them eagerly
# adds ~500ms+ to every single shell.

# --- node / nvm ------------------------------------------------------------
export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
if [[ -s "$NVM_DIR/nvm.sh" ]]; then
  # put the default version on PATH immediately so `node`/`npm` work with no delay
  if [[ -d "$NVM_DIR/alias" && -s "$NVM_DIR/alias/default" ]]; then
    _nvm_default=$(<"$NVM_DIR/alias/default")
    _nvm_bin=$(echo "$NVM_DIR/versions/node/v${_nvm_default#v}"*/bin(N[-1]))
    [[ -d $_nvm_bin ]] && path=("$_nvm_bin" $path)
    unset _nvm_default _nvm_bin
  fi
  # full nvm only when you actually call it
  _load_nvm() {
    unfunction nvm 2>/dev/null
    source "$NVM_DIR/nvm.sh"
    [[ -s "$NVM_DIR/bash_completion" ]] && source "$NVM_DIR/bash_completion"
  }
  nvm() { _load_nvm; nvm "$@"; }
fi

alias ni='npm install'
alias nrd='npm run dev'
alias nrb='npm run build'
alias nrt='npm run test'
alias nrs='npm run start'
(( $+commands[pnpm] )) && alias pn='pnpm'
(( $+commands[bun]  )) && alias b='bun'

# --- pyenv (lazy) ----------------------------------------------------------
export PYENV_ROOT="${PYENV_ROOT:-$HOME/.pyenv}"
if [[ -d $PYENV_ROOT/bin ]]; then
  path=("$PYENV_ROOT/bin" $path)
  pyenv() { unfunction pyenv; eval "$(command pyenv init -)"; pyenv "$@"; }
fi

# --- rust ------------------------------------------------------------------
[[ -f "$HOME/.cargo/env" ]] && source "$HOME/.cargo/env"
alias cr='cargo run'
alias cb='cargo build --release'
alias ct='cargo test'
alias cc='cargo clippy -- -W clippy::pedantic'

# --- go --------------------------------------------------------------------
if (( $+commands[go] )); then
  export GOPATH="${GOPATH:-$HOME/go}"
  path=("$GOPATH/bin" $path)
fi

# --- rest ------------------------------------------------------------------
[[ -f "$HOME/.local/bin/env" ]] && source "$HOME/.local/bin/env"   # uv/pipx shim
[[ -f "$HOME/.jetbrains.vmoptions.sh" ]] && source "$HOME/.jetbrains.vmoptions.sh"
[[ -d "$HOME/.gapcode/bin" ]] && path=("$HOME/.gapcode/bin" $path)
[[ -d "$HOME/.bun/bin" ]] && path=("$HOME/.bun/bin" $path)
