# Developer workflow: git extras, project navigation, docker, generic dev.

# --- git (on top of omz's git plugin) --------------------------------------
alias gs='git status -sb'
alias gl="git log --graph --abbrev-commit --decorate --format=format:'%C(bold blue)%h%C(reset) %C(bold green)(%ar)%C(reset) %C(white)%s%C(reset) %C(dim white)— %an%C(reset)%C(auto)%d%C(reset)' --all"
alias gll='git log --oneline --graph --decorate -20'
alias gundo='git reset --soft HEAD~1'          # undo last commit, keep changes
alias gunstage='git restore --staged'
alias gwip='git add -A && git commit -m "wip: $(date +%F\ %T)" --no-verify'
alias gamend='git commit --amend --no-edit'
alias gcleanb='git branch --merged | grep -vE "^\*|master|main|dev" | xargs -r git branch -d'
alias gbig='git rev-list --objects --all | git cat-file --batch-check="%(objecttype) %(objectname) %(objectsize) %(rest)" | awk "/^blob/ {print substr(\$0, 6)}" | sort -k2 -rn | head -20'

# fzf-powered git helpers
# omz's git plugin defines `gco` as an alias — a function of the same name is a
# parse error unless we drop the alias first.
if (( $+commands[fzf] )); then
  # Alias expansion is off while conf.d loads (see zshrc), so these definitions
  # parse fine — but an alias of the same name would still win at lookup time,
  # so drop the omz ones we're replacing.
  unalias gco 2>/dev/null
  # gco — checkout a branch interactively
  gco() {
    local b
    b=$(git branch -a --sort=-committerdate --format='%(refname:short)' \
        | sed 's#^remotes/origin/##' | awk '!seen[$0]++' \
        | fzf --preview 'git log --oneline --color=always -20 {}') || return
    git checkout "$b"
  }
  # gshow — browse commits, enter shows the full diff
  gshow() {
    git log --oneline --color=always --all \
      | fzf --ansi --preview 'git show --color=always {1}' --preview-window=right:60% \
      | awk '{print $1}'
  }
  # gadd — stage files interactively
  gadd() {
    local files
    files=$(git status -s | fzf -m --preview 'git diff --color=always -- {2}' | awk '{print $2}')
    [[ -n $files ]] && echo "$files" | xargs git add && git status -s
  }
fi

# git root, and cd to it
groot() { cd "$(git rev-parse --show-toplevel 2>/dev/null || echo .)"; }

# --- project jumping -------------------------------------------------------
export PROJECTS="${PROJECTS:-$HOME/codes}"

p() {
  local dir
  if [[ -n $1 ]]; then
    dir=$(find "$PROJECTS" -maxdepth 2 -type d -name "*$1*" | head -1)
  else
    dir=$(find "$PROJECTS" -maxdepth 2 -mindepth 1 -type d | fzf --preview 'eza --tree --level=1 --color=always {} 2>/dev/null || ls {}')
  fi
  [[ -n $dir ]] && cd "$dir"
}

# --- docker ----------------------------------------------------------------
alias dps='docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"'
alias dpsa='docker ps -a --format "table {{.Names}}\t{{.Status}}\t{{.Image}}"'
alias dimg='docker images --format "table {{.Repository}}:{{.Tag}}\t{{.Size}}\t{{.CreatedSince}}"'
alias dclean='docker system prune -f'
alias dcleanall='docker system prune -af --volumes'
alias dc='docker compose'
alias dcu='docker compose up -d'
alias dcd='docker compose down'
alias dcl='docker compose logs -f --tail=100'
dsh()  { docker exec -it "$1" "${2:-bash}"; }              # shell into container
dip()  { docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$1"; }
dlog() { docker logs -f --tail=100 "$1"; }

# --- kubernetes ------------------------------------------------------------
if (( $+commands[kubectl] )); then
  alias k='kubectl'
  alias kgp='kubectl get pods -o wide'
  alias kgs='kubectl get svc'
  alias kgn='kubectl get nodes -o wide'
  alias kaf='kubectl apply -f'
  alias kdel='kubectl delete'
  klog() { kubectl logs -f "$1" "${@:2}"; }
  ksh()  { kubectl exec -it "$1" -- "${2:-bash}"; }
fi

# --- generic dev helpers ---------------------------------------------------
# mkcd — make a dir and enter it
mkcd() { mkdir -p "$1" && cd "$1"; }

# extract-anything is provided by the omz `extract` plugin as `x`

# backup a file with a timestamp
bak() { cp -a "$1" "$1.$(date +%Y%m%d-%H%M%S).bak"; }

# what's listening on a port
port() { sudo lsof -iTCP:"$1" -sTCP:LISTEN -n -P 2>/dev/null || sudo ss -tulpn | grep ":$1"; }

# kill whatever holds a port
killport() { sudo fuser -k "$1"/tcp; }

# scratch dir for throwaway experiments
scratch() {
  local d="/tmp/scratch-$(date +%Y%m%d-%H%M%S)"
  mkdir -p "$d" && cd "$d" && echo "→ $d"
}

# json pretty-print from clipboard or stdin
jsonp() { if [[ -t 0 ]]; then pbpaste | jq .; else jq .; fi }

# run a command until it succeeds
retry() {
  local n=0 max=${RETRY_MAX:-5}
  until "$@"; do
    (( ++n >= max )) && { echo "failed after $max attempts" >&2; return 1; }
    echo "retry $n/$max ..." >&2; sleep $(( n * 2 ))
  done
}

# time a command and notify when long jobs finish
alias timeit='/usr/bin/time -v'
