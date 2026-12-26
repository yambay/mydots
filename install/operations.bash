# shellcheck shell=bash
# File operations run only after preflight has validated the destinations.
ensure_dir() {
    local resolved
    local -a parents=()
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

# Both installation operations keep the previous entry in a private directory
# beside the destination. mv -n can return success even when a new file won.
restore_backup() {
    local backup=$1 dest=$2
    if [[ -e "$backup" || -L "$backup" ]]; then
        if [[ ! -e "$dest" && ! -L "$dest" ]]; then
            mv -n "$backup" "$dest" || true
        fi
        if [[ -e "$backup" || -L "$backup" ]]; then
            echo "Could not restore $dest. Backup retained at $backup" >&2
            return
        fi
        echo "Restored: $dest" >&2
    fi
    # Keep the original status under set -e if the directory is no longer empty.
    rmdir "${backup%/*}" || true
}

install_link() (
    local src="$1" dest="$2" backup
    if [[ "$(readlink "$dest" 2>/dev/null)" == "$src" ]]; then
        echo "Already linked: $dest"
        return
    fi
    if "$dry_run"; then
        if [[ -e "$dest" || -L "$dest" ]]; then echo "Would back up: $dest"; fi
        echo "Would link: $dest -> $src"
        return
    fi

    if [[ -e "$dest" || -L "$dest" ]]; then
        backup="$(mktemp -d "$dest.bak.XXXXXXXX")/${dest##*/}"
        trap 'restore_backup "$backup" "$dest"' EXIT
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
    trap 'rm -f "$tmp/copy" "$tmp/error" || true; restore_backup "$previous" "$dest"' EXIT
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
