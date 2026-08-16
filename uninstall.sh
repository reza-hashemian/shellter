#!/usr/bin/env bash
# Removes the symlinks this repo created and restores the most recent backup.
# Does not uninstall packages or oh-my-zsh.
set -uo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LATEST="$(ls -1d "$HOME"/.dotfiles-backup/*/ 2>/dev/null | tail -1)"

for f in .zshrc .p10k.zsh .tmux.conf .gitignore_global; do
  t="$HOME/$f"
  if [[ -L "$t" && "$(readlink -f "$t")" == "$DOTFILES"* ]]; then
    rm -f "$t"; echo "removed ~/$f"
    if [[ -n "$LATEST" && -e "$LATEST$f" ]]; then
      cp -a "$LATEST$f" "$t"; echo "  restored from ${LATEST}"
    fi
  fi
done

git config --global --unset-all include.path "$DOTFILES/config/gitconfig" 2>/dev/null
echo "done. ~/.zshrc.local was left in place."
