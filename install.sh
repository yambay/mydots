#!/usr/bin/env bash
# Links the dotfiles from this repository into $HOME.
set -euo pipefail

DOTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

link() {
    local src="$1" dest="$2"
    if [[ "$(readlink "$dest" 2>/dev/null)" == "$src" ]]; then
        echo "Already linked: $dest"
        return
    fi
    # Back up regular files and symlinks pointing elsewhere (also broken ones)
    if [[ -e "$dest" || -L "$dest" ]]; then
        local backup="$dest.bak.$(date +%Y%m%d-%H%M%S)"
        mv "$dest" "$backup"
        echo "Backup: $dest -> $backup"
    fi
    ln -sfn "$src" "$dest"
    echo "Linked: $dest -> $src"
}

# For files that the application rewrites itself: copy once, never overwrite local changes.
# A symlink into this repository from an older install is replaced by a copy.
copy_once() {
    local src="$1" dest="$2"
    if [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then
        rm "$dest"
    elif [[ -e "$dest" || -L "$dest" ]]; then
        echo "Exists, not overwritten: $dest"
        return
    fi
    cp "$src" "$dest"
    echo "Copied: $src -> $dest"
}

link "$DOTS_DIR/.vimrc" "$HOME/.vimrc"
link "$DOTS_DIR/zsh/.zshenv" "$HOME/.zshenv"
link "$DOTS_DIR/zsh/.zshrc" "$HOME/.zshrc"

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
mkdir -p "$CONFIG_HOME"
link "$DOTS_DIR/ghostty" "$CONFIG_HOME/ghostty"

COPILOT_DIR="${COPILOT_HOME:-$HOME/.copilot}"
mkdir -p "$COPILOT_DIR"
link "$DOTS_DIR/copilot/copilot-instructions.md" "$COPILOT_DIR/copilot-instructions.md"
copy_once "$DOTS_DIR/copilot/settings.json" "$COPILOT_DIR/settings.json"

if ! command -v zsh >/dev/null 2>&1; then
    echo "Note: zsh is not installed (Ubuntu: sudo apt install zsh vim git)."
elif [[ "$(basename "${SHELL:-}")" != "zsh" ]]; then
    echo "Note: your login shell is not zsh. Switch with: chsh -s \"$(command -v zsh)\""
fi
