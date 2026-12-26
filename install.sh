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

DOTS_DIR="$(CDPATH='' cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
COPILOT_DIR="${COPILOT_HOME:-$HOME/.copilot}"

# Check the entire manifest, including files sourced by .zshrc, before any writes.
sources=(
    "$DOTS_DIR/.vimrc"
    "$DOTS_DIR"/zsh/{.zshenv,.zshrc,.zshrc.local.example,aliases.zsh,completion.zsh,vcs_info.zsh}
    "$DOTS_DIR"/zsh/modules/{java,colima}.zsh
    "$DOTS_DIR/ghostty/config.ghostty"
    "$DOTS_DIR"/copilot/{copilot-instructions.md,settings.json}
)
for src in "${sources[@]}"; do
    if [[ ! -f "$src" || ! -r "$src" ]]; then
        echo "Missing or unreadable source: $src" >&2
        exit 1
    fi
done

# Resolve existing symlinks without requiring every directory to exist.
# Record the paths traversed before following links too: the installer
# might replace one of those links before it reaches a later destination.
parents=()
resolve_parent() {
    local rest="$1/" part target links=0
    if [[ $rest == /* ]]; then resolved=/; else resolved=$(pwd -P); fi
    while [[ -n $rest ]]; do
        part=${rest%%/*}
        rest=${rest#*/}
        case "$part" in
            ''|.) continue ;;
            ..) resolved=${resolved%/*}; resolved=${resolved:-/}; continue ;;
        esac
        resolved="${resolved%/}/$part"
        parents+=("$resolved")
        if [[ -L "$resolved" ]]; then
            # cd -P would skip intermediate links that we may replace later.
            # Resolve a relative target from the link's containing directory.
            if (( ++links > 64 )) || [[ ! -d "$resolved" ]]; then
                echo "Invalid directory link: $resolved" >&2
                return 1
            fi
            target=$(readlink "$resolved")
            resolved=${resolved%/*}
            if [[ $target == /* ]]; then resolved=/; fi
            rest="$target/$rest"
        fi
    done
    parents+=("$resolved")
}

resolve_parent "$HOME"
home_dir=${resolved%/}
resolve_parent "$CONFIG_HOME"
config_dir=${resolved%/}
resolve_parent "$COPILOT_DIR"
copilot_dir=${resolved%/}

# A case-insensitive filesystem may resolve different spellings to the
# same directory. Check every existing ancestor before backing up a tree.
contains_source() {
    local entry=$1 ancestor=$2
    [[ ! -L "$entry" && -e "$entry" ]] || return 1
    while [[ -n "$ancestor" ]]; do
        [[ "$entry" -ef "$ancestor" ]] && return 0
        [[ -d "$entry" ]] || return 1
        ancestor=${ancestor%/*}
    done
    return 1
}

# Keep the final entries intact: an installed link may point at its source.
for entry in "$home_dir"/{.vimrc,.zshenv,.zshrc,.zshrc.local} "$config_dir/ghostty" \
             "$copilot_dir"/{copilot-instructions.md,settings.json}; do
    for parent in "${parents[@]}"; do
        if [[ "$parent" == "$entry" || "$parent" == "$entry/"* ||
              ( ! -L "$entry" && "$parent" -ef "$entry" ) ]]; then
            echo "Destination $entry overlaps installation directory $parent" >&2
            exit 1
        fi
    done
    # An alias of an already installed Ghostty link resolves into the checkout.
    if [[ "$entry" == "$DOTS_DIR/ghostty/"* ]]; then
        echo "Destination $entry overlaps source $DOTS_DIR/ghostty" >&2
        exit 1
    fi
    for src in "${sources[@]}"; do
        if [[ "$src" == "$entry" || "$src" == "$entry/"* ]] || contains_source "$entry" "$src"; then
            echo "Destination $entry overlaps source $src" >&2
            exit 1
        fi
    done
done

# Check both copy_once destinations before the first backup. Preserve
# dangling user links, but reject directories and special files.
for dest in "$HOME/.zshrc.local" "$COPILOT_DIR/settings.json"; do
    if [[ -e "$dest" && ! -f "$dest" ]]; then
        echo "Expected a regular file: $dest" >&2
        exit 1
    fi
done

ensure_dir() {
    # Earlier links may have redirected a later destination since preflight.
    resolve_parent "$1"
    if [[ ${resolved%/} != "$2" ]]; then
        echo "Installation directory changed: $1" >&2
        return 1
    fi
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
install_link() (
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

# Copy templates once, never overwrite local changes.
# A symlink into this repository from an older install is replaced by a copy.
copy_once() (
    local src="$1" dest="$2" tmp previous target=''
    # Compare targets by identity, including relative links and checkout aliases.
    if [[ -L "$dest" && "$dest" -ef "$src" ]]; then
        target=$(readlink "$dest")
    elif [[ -e "$dest" || -L "$dest" ]]; then
        echo "Exists, not overwritten: $dest"
        return
    fi
    if "$dry_run"; then
        echo "Would copy: $src -> $dest"
        return
    fi
    # Stage on the destination filesystem. Never publish a partial copy.
    umask 077
    tmp=$(mktemp -d "$dest.tmp.XXXXXXXX")
    previous="$tmp/previous"
    cleanup_copy() {
        rm -f "$tmp/copy" "$tmp/error"
        if [[ -e "$previous" || -L "$previous" ]]; then
            if [[ ! -e "$dest" && ! -L "$dest" ]]; then
                mv -n "$previous" "$dest" || true
            fi
            if [[ -e "$previous" || -L "$previous" ]]; then
                echo "Destination changed. Backup retained at $previous" >&2
                return
            fi
        fi
        rmdir "$tmp"
    }
    trap cleanup_copy EXIT
    cp "$src" "$tmp/copy"

    if [[ -n "$target" ]]; then
        # Only retire the original template link. Check the moved entry too
        # in case another writer replaced it between the check and the move.
        if [[ ! -L "$dest" || ! "$dest" -ef "$src" ]]; then
            echo "Destination changed, not overwritten: $dest" >&2
            return 1
        fi
        mv "$dest" "$previous"
        if [[ ! -L "$previous" || $(readlink "$previous") != "$target" ]]; then
            echo "Unexpected replacement at $dest" >&2
            return 1
        fi
    fi

    # link(2) creates exactly this name or fails if anything already owns it.
    # Unlike ln, link never treats a newly created directory as a container.
    if link "$tmp/copy" "$dest" 2>"$tmp/error"; then
        echo "Copied: $src -> $dest"
    elif [[ -f "$dest" ]]; then
        echo "Exists, not overwritten: $dest"
    else
        cat "$tmp/error" >&2
        return 1
    fi
    if [[ -n "$target" ]]; then rm -f "$previous"; fi
)

if [[ "$HOME/.zshrc" -ef "$DOTS_DIR/zsh/.zshrc" || -e "$HOME/.zshrc.local" || -L "$HOME/.zshrc.local" ]]; then
    echo "Upgrade note: Java 25 and Colima are optional. Enable them in $HOME/.zshrc.local."
    echo "See $DOTS_DIR/zsh/.zshrc.local.example for examples."
    echo "Old completions override the cache. Run migrate-completions only for generated files (e.g. migrate-completions _kind)."
fi

install_link "$DOTS_DIR/.vimrc" "$HOME/.vimrc"
install_link "$DOTS_DIR/zsh/.zshenv" "$HOME/.zshenv"
install_link "$DOTS_DIR/zsh/.zshrc" "$HOME/.zshrc"
copy_once "$DOTS_DIR/zsh/.zshrc.local.example" "$HOME/.zshrc.local"

ensure_dir "$CONFIG_HOME" "$config_dir"
install_link "$DOTS_DIR/ghostty" "$CONFIG_HOME/ghostty"

ensure_dir "$COPILOT_DIR" "$copilot_dir"
install_link "$DOTS_DIR/copilot/copilot-instructions.md" "$COPILOT_DIR/copilot-instructions.md"
copy_once "$DOTS_DIR/copilot/settings.json" "$COPILOT_DIR/settings.json"

if ! command -v zsh >/dev/null 2>&1; then
    echo "Note: zsh is not installed (Ubuntu: sudo apt install zsh vim git)."
elif [[ "$(basename "${SHELL:-}")" != "zsh" ]]; then
    echo "Note: your login shell is not zsh. Switch with: chsh -s \"$(command -v zsh)\""
fi
