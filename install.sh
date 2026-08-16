#!/usr/bin/env bash
# ---------------------------------------------------------------------------
#  dotfiles installer
#
#  Fresh machine:
#      git clone <repo-url> ~/dotfiles && bash ~/dotfiles/install.sh
#
#  Installs zsh + oh-my-zsh + powerlevel10k + plugins + CLI tools, then
#  symlinks the config. Idempotent: safe to re-run any time.
#
#  Flags:
#      --minimal    skip the optional/heavy CLI tools
#      --no-sudo    never call the package manager (symlinks + git-cloned bits only)
#      --no-chsh    don't change the login shell
#      --unattended never prompt (implied when stdin is not a tty)
#      --dry-run    print what would happen, change nothing
# ---------------------------------------------------------------------------
set -uo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_DIR="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
MINIMAL=0; NO_SUDO=0; NO_CHSH=0; UNATTENDED=0; DRY_RUN=0
[[ -t 0 ]] || UNATTENDED=1

for arg in "$@"; do
  case "$arg" in
    --minimal)    MINIMAL=1 ;;
    --no-sudo)    NO_SUDO=1 ;;
    --no-chsh)    NO_CHSH=1 ;;
    --unattended) UNATTENDED=1 ;;
    --dry-run)    DRY_RUN=1 ;;
    -h|--help)    sed -n '2,20p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "unknown flag: $arg (try --help)"; exit 1 ;;
  esac
done

# --- output ----------------------------------------------------------------
if [[ -t 1 ]]; then
  R=$'\e[31m'; G=$'\e[32m'; Y=$'\e[33m'; B=$'\e[34m'; M=$'\e[35m'; D=$'\e[2m'; N=$'\e[0m'
else
  R= G= Y= B= M= D= N=
fi
info()  { printf '%s→%s %s\n'  "$B" "$N" "$*"; }
ok()    { printf '%s✔%s %s\n'  "$G" "$N" "$*"; }
warn()  { printf '%s!%s %s\n'  "$Y" "$N" "$*"; }
err()   { printf '%s✘%s %s\n'  "$R" "$N" "$*" >&2; }
step()  { printf '\n%s━━ %s %s%s\n' "$M" "$*" "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━" "$N"; }
run()   { if (( DRY_RUN )); then printf '%s  [dry-run] %s%s\n' "$D" "$*" "$N"; else "$@"; fi }

FAILED=()
# `hash -r` clears bash's command-location cache, so a binary installed earlier
# in this same run is actually found rather than reported missing.
have() { hash -r 2>/dev/null; command -v "$1" >/dev/null 2>&1; }

# --- privilege / package manager -------------------------------------------
SUDO=""
if (( ! NO_SUDO )); then
  if [[ $EUID -eq 0 ]]; then SUDO=""
  elif have sudo; then SUDO="sudo"
  else warn "no sudo available — skipping system packages"; NO_SUDO=1; fi
fi

PM=""
detect_pm() {
  if   have apt-get; then PM=apt
  elif have dnf;     then PM=dnf
  elif have yum;     then PM=yum
  elif have pacman;  then PM=pacman
  elif have zypper;  then PM=zypper
  elif have apk;     then PM=apk
  elif have brew;    then PM=brew
  else PM=none; fi
}
detect_pm

PKG_UPDATED=0
pm_update() {
  (( PKG_UPDATED )) && return 0
  case "$PM" in
    apt)    run $SUDO apt-get update -qq ;;
    pacman) run $SUDO pacman -Sy --noconfirm ;;
    apk)    run $SUDO apk update ;;
    brew)   run brew update ;;
  esac
  PKG_UPDATED=1
}

# install packages; per-distro name differences handled by the caller
pm_install() {
  (( NO_SUDO )) && { warn "skip (no sudo): $*"; return 0; }
  [[ $PM == none ]] && { warn "no package manager: $*"; return 0; }
  pm_update
  case "$PM" in
    apt)    run $SUDO env DEBIAN_FRONTEND=noninteractive apt-get install -y -qq --no-install-recommends "$@" ;;
    dnf)    run $SUDO dnf install -y "$@" ;;
    yum)    run $SUDO yum install -y "$@" ;;
    pacman) run $SUDO pacman -S --noconfirm --needed "$@" ;;
    zypper) run $SUDO zypper install -y "$@" ;;
    apk)    run $SUDO apk add "$@" ;;
    brew)   run brew install "$@" ;;
  esac
}

# name of a package that differs between distros: pkgname <apt> <dnf> <pacman>
pkgname() {
  case "$PM" in
    apt|apk)      echo "$1" ;;
    dnf|yum|zypper) echo "${2:-$1}" ;;
    pacman|brew)  echo "${3:-${2:-$1}}" ;;
    *)            echo "$1" ;;
  esac
}

# --- 0. sanity -------------------------------------------------------------
step "environment"
info "dotfiles : $DOTFILES"
info "os       : $( [[ -f /etc/os-release ]] && . /etc/os-release && echo "$PRETTY_NAME" || uname -s )"
info "pkg mgr  : $PM"
(( DRY_RUN )) && warn "DRY RUN — nothing will be changed"

# --- 1. base packages ------------------------------------------------------
step "base packages"
BASE=(zsh git curl wget)
MISSING=()
for p in "${BASE[@]}"; do have "$p" || MISSING+=("$p"); done
if ((${#MISSING[@]})); then
  info "installing: ${MISSING[*]}"
  pm_install "${MISSING[@]}" || FAILED+=("base:${MISSING[*]}")
else
  ok "zsh, git, curl, wget already present"
fi
have zsh || { err "zsh could not be installed — cannot continue"; exit 1; }

# tools that make the config shine. Guarded so a missing one never aborts.
if (( ! MINIMAL )); then
  step "cli tools"
  # apt-name  dnf-name  pacman-name
  TOOLS=(
    "fzf|fzf|fzf"
    "ripgrep|ripgrep|ripgrep"
    "fd-find|fd-find|fd"
    "bat|bat|bat"
    "jq|jq|jq"
    "tmux|tmux|tmux"
    "htop|htop|htop"
    "tree|tree|tree"
    "unzip|unzip|unzip"
    "dnsutils|bind-utils|bind-tools"
    "iputils-ping|iputils|iputils"
    "net-tools|net-tools|net-tools"
    "traceroute|traceroute|traceroute"
    "mtr-tiny|mtr|mtr"
    "nmap|nmap|nmap"
    "tcpdump|tcpdump|tcpdump"
    "socat|socat|socat"
    "openssl|openssl|openssl"
    "ncdu|ncdu|ncdu"
    "python3-pip|python3-pip|python-pip"
  )
  WANT=()
  for t in "${TOOLS[@]}"; do
    IFS='|' read -r a d p <<<"$t"
    WANT+=("$(pkgname "$a" "$d" "$p")")
  done
  info "installing ${#WANT[@]} tools (failures are non-fatal)"
  # install one-by-one: a single unavailable package must not sink the batch
  for w in "${WANT[@]}"; do
    pm_install "$w" >/dev/null 2>&1 || warn "could not install $w"
  done
  ok "cli tools done"

  # --- eza / zoxide / bat / delta -----------------------------------------
  # These are the ones distros lag on. Debian 12 for example has no eza at all
  # and only zoxide 0.4 (too old for `zoxide init --cmd cd`). So: try the
  # package manager, sanity-check the version, and fall back to cargo.
  #
  # cargo install fails when a crate's MSRV exceeds the local rustc. Cargo
  # prints the newest compatible version in that message, so retry with it
  # rather than giving up (this is how eza behaves on rustc < 1.90).
  # cargo drops binaries in ~/.cargo/bin, which may not be on PATH yet in this
  # process — add it so the `have` checks below see what we just built.
  [[ -d "$HOME/.cargo/bin" ]] && case ":$PATH:" in
    *":$HOME/.cargo/bin:"*) ;; *) PATH="$HOME/.cargo/bin:$PATH" ;;
  esac
  [[ -f "$HOME/.cargo/env" ]] && . "$HOME/.cargo/env"

  cargo_install() {
    local crate="$1" ver
    have cargo || { warn "$crate: no cargo to build it with"; return 1; }
    info "building $crate from source (this takes a few minutes)"
    if run cargo install --locked "$crate" 2>/tmp/cargo-$crate.err; then
      return 0
    fi
    ver=$(grep -oE "\`$crate [0-9.]+\` supports rustc" /tmp/cargo-$crate.err \
          | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
    if [[ -n $ver ]]; then
      warn "$crate needs a newer rustc — pinning to $ver"
      run cargo install --locked "$crate@$ver" && return 0
    fi
    warn "$crate build failed (optional): $(tail -1 /tmp/cargo-$crate.err)"
    return 1
  }

  # min_ver <cmd> <minimum> — true if installed version >= minimum
  min_ver() {
    local cur; cur=$("$1" --version 2>/dev/null | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)
    [[ -n $cur ]] && [[ "$(printf '%s\n%s\n' "$2" "$cur" | sort -V | head -1)" == "$2" ]]
  }

  if ! have eza; then
    pm_install eza >/dev/null 2>&1
    have eza || cargo_install eza
  fi
  have eza && ok "eza $(eza --version | grep -oE 'v[0-9.]+' | head -1)"

  # zoxide < 0.9 lacks `init --cmd`, which the config relies on
  if ! have zoxide || ! min_ver zoxide 0.9.0; then
    have zoxide && warn "zoxide $(zoxide --version) is too old — need >= 0.9"
    pm_install zoxide >/dev/null 2>&1
    min_ver zoxide 0.9.0 || cargo_install zoxide
  fi
  have zoxide && ok "zoxide $(zoxide --version | grep -oE '[0-9.]+')"

  if ! have bat && ! have batcat; then
    pm_install bat >/dev/null 2>&1
    { have bat || have batcat; } || cargo_install bat
  fi
  { have bat || have batcat; } && ok "bat installed"

  have delta || pm_install git-delta >/dev/null 2>&1 || true
fi

# --- 2. oh-my-zsh ----------------------------------------------------------
step "oh-my-zsh"
export ZSH="${ZSH:-$HOME/.oh-my-zsh}"
if [[ -d "$ZSH/.git" ]]; then
  ok "already installed"
elif [[ -d "$ZSH" ]]; then
  warn "$ZSH exists but is not a git checkout — leaving it alone"
else
  info "cloning oh-my-zsh"
  run git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$ZSH" \
    || FAILED+=("oh-my-zsh")
fi

ZSH_CUSTOM="${ZSH_CUSTOM:-$ZSH/custom}"

# clone-or-update a plugin/theme repo
clone_or_pull() {
  local url="$1" dest="$2" name="${2##*/}"
  if [[ -d "$dest/.git" ]]; then
    info "updating $name"
    run git -C "$dest" pull --quiet --ff-only || warn "could not update $name"
  elif [[ -d "$dest" ]]; then
    warn "$name present (not a git checkout) — skipping"
  else
    info "installing $name"
    run git clone --depth=1 "$url" "$dest" || { warn "failed: $name"; FAILED+=("$name"); }
  fi
}

step "theme & plugins"
clone_or_pull https://github.com/romkatv/powerlevel10k.git      "$ZSH_CUSTOM/themes/powerlevel10k"
clone_or_pull https://github.com/zsh-users/zsh-autosuggestions.git "$ZSH_CUSTOM/plugins/zsh-autosuggestions"
clone_or_pull https://github.com/zsh-users/zsh-syntax-highlighting.git "$ZSH_CUSTOM/plugins/zsh-syntax-highlighting"
clone_or_pull https://github.com/zsh-users/zsh-completions.git  "$ZSH_CUSTOM/plugins/zsh-completions"
clone_or_pull https://github.com/zsh-users/zsh-history-substring-search.git "$ZSH_CUSTOM/plugins/zsh-history-substring-search"

# --- 3. nerd font ----------------------------------------------------------
step "nerd font"
FONT_DIR="$HOME/.local/share/fonts"
if fc-list 2>/dev/null | grep -qi "MesloLGS NF"; then
  ok "MesloLGS NF already installed"
elif (( MINIMAL )); then
  warn "skipped (--minimal)"
else
  info "downloading MesloLGS NF (needed for prompt icons)"
  run mkdir -p "$FONT_DIR"
  base="https://github.com/romkatv/powerlevel10k-media/raw/master"
  for f in "MesloLGS%20NF%20Regular.ttf" "MesloLGS%20NF%20Bold.ttf" \
           "MesloLGS%20NF%20Italic.ttf"  "MesloLGS%20NF%20Bold%20Italic.ttf"; do
    out="$FONT_DIR/$(printf '%b' "${f//%/\\x}")"
    [[ -f "$out" ]] && continue
    run curl -fsSL -o "$out" "$base/$f" || warn "font download failed: $f"
  done
  have fc-cache && run fc-cache -f "$FONT_DIR" >/dev/null 2>&1
  ok "font installed — set your terminal to 'MesloLGS NF'"
fi

# --- 4. symlinks -----------------------------------------------------------
step "linking config"
link() {
  local src="$1" dst="$2"
  [[ -e "$src" ]] || { warn "missing source: $src"; return 0; }
  if [[ -L "$dst" && "$(readlink -f "$dst")" == "$(readlink -f "$src")" ]]; then
    ok "${dst/#$HOME/~}"
    return 0
  fi
  if [[ -e "$dst" || -L "$dst" ]]; then
    run mkdir -p "$BACKUP_DIR"
    run mv "$dst" "$BACKUP_DIR/$(basename "$dst")"
    warn "backed up existing ${dst/#$HOME/~} → ${BACKUP_DIR/#$HOME/~}/"
  fi
  run mkdir -p "$(dirname "$dst")"
  run ln -sfn "$src" "$dst"
  ok "${dst/#$HOME/~} → ${src/#$HOME/~}"
}

link "$DOTFILES/zsh/zshrc"               "$HOME/.zshrc"
link "$DOTFILES/config/tmux.conf"        "$HOME/.tmux.conf"
link "$DOTFILES/config/gitignore_global" "$HOME/.gitignore_global"

# p10k.zsh is sourced from $DOTFILES by zshrc; link it too so `p10k configure`
# has somewhere familiar to write, and stays inside the repo.
link "$DOTFILES/zsh/p10k.zsh"            "$HOME/.p10k.zsh"

# --- 5. git config ---------------------------------------------------------
step "git"
GITLOCAL="$HOME/.gitconfig.local"
if ! grep -qs "dotfiles/config/gitconfig" "$HOME/.gitconfig" 2>/dev/null; then
  run git config --global --add include.path "$DOTFILES/config/gitconfig"
  ok "included $DOTFILES/config/gitconfig from ~/.gitconfig"
else
  ok "gitconfig already included"
fi
if ! git config --global user.email >/dev/null 2>&1; then
  if (( UNATTENDED )); then
    warn "git identity not set — run: git config --global user.name/user.email"
  else
    printf '  git user.name : '; read -r gn
    printf '  git user.email: '; read -r ge
    [[ -n ${gn:-} ]] && run git config --global user.name  "$gn"
    [[ -n ${ge:-} ]] && run git config --global user.email "$ge"
  fi
else
  ok "git identity: $(git config --global user.name) <$(git config --global user.email)>"
fi
# delta is the pager in gitconfig — fall back gracefully if it's absent
if ! have delta; then
  run git config --global core.pager "less"
  run git config --global --unset interactive.diffFilter 2>/dev/null
  warn "delta not installed — using less as git pager (install delta for nicer diffs)"
fi

# --- 6. local override stub ------------------------------------------------
if [[ ! -f "$HOME/.zshrc.local" ]] && (( ! DRY_RUN )); then
  cat > "$HOME/.zshrc.local" <<'EOF'
# Machine-specific zsh config. Not tracked by the dotfiles repo.
# Put API keys, host-specific PATH entries and one-off aliases here.

# export OPENAI_API_KEY="..."
# export PROJECTS="$HOME/work"
EOF
  ok "created ~/.zshrc.local for machine-specific settings"
fi

# --- 7. default shell ------------------------------------------------------
step "default shell"
ZSH_BIN="$(command -v zsh)"
if [[ "${SHELL:-}" == "$ZSH_BIN" ]]; then
  ok "zsh is already your login shell"
elif (( NO_CHSH )); then
  warn "skipped (--no-chsh)"
else
  grep -qx "$ZSH_BIN" /etc/shells 2>/dev/null || \
    { (( ! NO_SUDO )) && run bash -c "echo '$ZSH_BIN' | $SUDO tee -a /etc/shells >/dev/null"; }
  if (( UNATTENDED )); then
    if run chsh -s "$ZSH_BIN" "$USER" 2>/dev/null; then ok "login shell → zsh"
    else warn "could not chsh automatically — run: chsh -s $ZSH_BIN"; fi
  else
    printf '  make zsh your login shell? [Y/n] '; read -r a
    if [[ ! ${a:-y} =~ ^[Nn] ]]; then
      run chsh -s "$ZSH_BIN" || warn "chsh failed — run it manually: chsh -s $ZSH_BIN"
    fi
  fi
fi

# --- 8. verify -------------------------------------------------------------
step "verify"
if (( ! DRY_RUN )); then
  if zsh -i -c 'exit' 2>/tmp/dotfiles-zsh-check.log; then
    ok "zsh starts cleanly"
  else
    err "zsh reported errors on startup:"
    sed 's/^/    /' /tmp/dotfiles-zsh-check.log | head -20
    FAILED+=("zsh-startup")
  fi
  # startup time
  t0=$( { TIMEFORMAT=%R; time zsh -i -c exit; } 2>&1 | tail -1 )
  info "startup: ${t0}s"
fi

# --- done ------------------------------------------------------------------
step "done"
if ((${#FAILED[@]})); then
  warn "completed with issues: ${FAILED[*]}"
else
  ok "everything installed"
fi
cat <<EOF

  ${G}next steps${N}
    1. set your terminal font to  ${B}MesloLGS NF${N}
    2. start a new shell:         ${B}exec zsh${N}
    3. see everything available:  ${B}cheat${N}   (or ${B}cheatf${N} to search)
    4. machine-specific config:   ${B}~/.zshrc.local${N}
$( [[ -d "$BACKUP_DIR" ]] && echo "
  your previous configs were backed up to:
    ${BACKUP_DIR/#$HOME/~}" )
EOF
