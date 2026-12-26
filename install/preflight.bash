# shellcheck shell=bash
# Resolve existing symlinks without requiring every directory to exist.
# Record the paths traversed before following links too: the installer
# might replace one of those links before it reaches a later destination.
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

# Only the canonical config_dir and copilot_dir are needed during installation.
preflight() {
    local src entry parent dest resolved home_dir
    local -a sources parents=()

    # Check the entire manifest, including files sourced by .zshrc, before any writes.
    sources=(
        "$DOTS_DIR"/install/{preflight,operations}.bash
        "$DOTS_DIR/.vimrc"
        "$DOTS_DIR"/zsh/{.zshenv,.zshrc,.zshrc.local.example,aliases.zsh,completion.zsh,vcs_info.zsh}
        "$DOTS_DIR"/zsh/completions/{generate,migrate}.zsh
        "$DOTS_DIR"/zsh/modules/{java,colima}.zsh
        "$DOTS_DIR/ghostty/config.ghostty"
        "$DOTS_DIR"/copilot/{copilot-instructions.md,settings.json}
    )
    for src in "${sources[@]}"; do
        if [[ ! -f "$src" || ! -r "$src" ]]; then
            echo "Missing or unreadable source: $src" >&2
            return 1
        fi
    done

    resolve_parent "$HOME"
    home_dir=${resolved%/}
    resolve_parent "$CONFIG_HOME"
    config_dir=${resolved%/}
    resolve_parent "$COPILOT_DIR"
    copilot_dir=${resolved%/}

    # Keep the final entries intact: an installed link may point at its source.
    for entry in "$home_dir"/{.vimrc,.zshenv,.zshrc,.zshrc.local} "$config_dir/ghostty" \
                 "$copilot_dir"/{copilot-instructions.md,settings.json}; do
        for parent in "${parents[@]}"; do
            if [[ "$parent" == "$entry" || "$parent" == "$entry/"* ||
                  ( ! -L "$entry" && "$parent" -ef "$entry" ) ]]; then
                echo "Destination $entry overlaps installation directory $parent" >&2
                return 1
            fi
        done
        # An alias of an already installed Ghostty link resolves into the checkout.
        if [[ "$entry" == "$DOTS_DIR/ghostty/"* ]]; then
            echo "Destination $entry overlaps source $DOTS_DIR/ghostty" >&2
            return 1
        fi
        for src in "${sources[@]}"; do
            if [[ "$src" == "$entry" || "$src" == "$entry/"* ]] || contains_source "$entry" "$src"; then
                echo "Destination $entry overlaps source $src" >&2
                return 1
            fi
        done
    done

    # Check both copy_once destinations before the first backup. Preserve
    # dangling user links, but reject directories and special files.
    for dest in "$HOME/.zshrc.local" "$COPILOT_DIR/settings.json"; do
        if [[ -e "$dest" && ! -f "$dest" ]]; then
            echo "Expected a regular file: $dest" >&2
            return 1
        fi
    done
}
