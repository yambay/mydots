#!/usr/bin/env bash
# Links the dotfiles from this repository into $HOME.
set -euo pipefail

dry_run=false
case "${1:-}" in
    --dry-run) dry_run=true; shift ;;
    -h|--help) echo "Usage: $0 [--dry-run]"; exit 0 ;;
esac
if (( $# )); then
    echo "Usage: $0 [--dry-run]" >&2
    exit 2
fi

DOTS_DIR="$(CDPATH='' cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Check the entire manifest, including files sourced by .zshrc, before any writes.
for file in .vimrc zsh/.zshenv zsh/.zshrc zsh/{aliases,completion,vcs_info}.zsh \
            ghostty/config.ghostty copilot/{copilot-instructions.md,settings.json}; do
    if [[ ! -f "$DOTS_DIR/$file" || ! -r "$DOTS_DIR/$file" ]]; then
        echo "Missing or unreadable source: $DOTS_DIR/$file" >&2
        exit 1
    fi
done

ensure_dir() {
    if [[ -d "$1" ]]; then return; fi
    if [[ -e "$1" || -L "$1" ]]; then
        echo "Expected a directory: $1" >&2
        return 1
    fi
    if "$dry_run"; then
        echo "Would create directory: $1"
    else
        mkdir -p "$1"
    fi
}

# Each operation has its own EXIT trap so it can undo an interrupted replacement.
link() (
    local src="$1" dest="$2" backup_dir backup
    if [[ "$(readlink "$dest" 2>/dev/null)" == "$src" ]]; then
        echo "Already linked: $dest"
        return
    fi
    if "$dry_run"; then
        if [[ -e "$dest" || -L "$dest" ]]; then echo "Would back up: $dest"; fi
        echo "Would link: $dest -> $src"
        return
    fi

    restore_backup() {
        if [[ ! -e "$backup" && ! -L "$backup" ]]; then
            rmdir "$backup_dir"
        elif [[ ! -e "$dest" && ! -L "$dest" ]] && mv "$backup" "$dest"; then
            echo "Restored: $dest" >&2
            rmdir "$backup_dir"
        else
            echo "Could not restore $dest. Backup retained at $backup" >&2
        fi
    }

    # Keep the backup on the destination filesystem, including for custom XDG paths.
    if [[ -e "$dest" || -L "$dest" ]]; then
        backup_dir=$(mktemp -d "$dest.bak.XXXXXXXX")
        backup="$backup_dir/${dest##*/}"
        trap restore_backup EXIT
        mv "$dest" "$backup"
        echo "Backup: $dest -> $backup"
    fi
    # Do not follow a directory symlink created by another installer.
    ln -sn "$src" "$dest"
    trap - EXIT
    echo "Linked: $dest -> $src"
)

# For files that the application rewrites itself: copy once, never overwrite local changes.
# A symlink into this repository from an older install is replaced by a copy.
copy_once() (
    local src="$1" dest="$2" tmp
    if [[ ( -e "$dest" || -L "$dest" ) && "$(readlink "$dest" 2>/dev/null)" != "$src" ]]; then
        echo "Exists, not overwritten: $dest"
        return
    fi
    if "$dry_run"; then
        echo "Would copy: $src -> $dest"
        return
    fi
    # Keep the old link intact until a complete local copy is ready.
    tmp=$(mktemp "$dest.tmp.XXXXXXXX")
    trap 'rm -f "$tmp"' EXIT
    cp "$src" "$tmp"
    mv -f "$tmp" "$dest"
    trap - EXIT
    echo "Copied: $src -> $dest"
)

link "$DOTS_DIR/.vimrc" "$HOME/.vimrc"
link "$DOTS_DIR/zsh/.zshenv" "$HOME/.zshenv"
link "$DOTS_DIR/zsh/.zshrc" "$HOME/.zshrc"

CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
ensure_dir "$CONFIG_HOME"
link "$DOTS_DIR/ghostty" "$CONFIG_HOME/ghostty"

COPILOT_DIR="${COPILOT_HOME:-$HOME/.copilot}"
ensure_dir "$COPILOT_DIR"
link "$DOTS_DIR/copilot/copilot-instructions.md" "$COPILOT_DIR/copilot-instructions.md"
copy_once "$DOTS_DIR/copilot/settings.json" "$COPILOT_DIR/settings.json"

if ! command -v zsh >/dev/null 2>&1; then
    echo "Note: zsh is not installed (Ubuntu: sudo apt install zsh vim git)."
elif [[ "$(basename "${SHELL:-}")" != "zsh" ]]; then
    echo "Note: your login shell is not zsh. Switch with: chsh -s \"$(command -v zsh)\""
fi
