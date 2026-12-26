_migrate_completion() {
    local old="$COMPLETIONS_DIR/$1" new="$GENERATED_COMPLETIONS_DIR/$1" fd tmp
    # Keep a stable lock in the cache. The source may be read-only or disappear.
    local lock="$GENERATED_COMPLETIONS_DIR/.migrate.lock"
    zmodload zsh/system || return 1
    if [[ -L $lock || ( -e $lock && ! -f $lock ) ]]; then
        print -u2 -- "Invalid migration lock file: $lock"
        return 1
    fi
    : >>| "$lock" || return 1
    if ! zsystem flock -t 2 -i 0.05 -f fd "$lock"; then
        print -u2 -- "Cannot acquire migration lock: $lock"
        return 1
    fi
    {
        # A linked HOME or XDG root is valid. Protect links below that root
        # (zsh, completions, or the script itself) while holding the lock.
        if [[ -L ${COMPLETIONS_DIR:h} || -L $COMPLETIONS_DIR || -L $old ]]; then
            print -u2 -r -- "Skipped $old: symlink under XDG_CONFIG_HOME"
            return 0
        fi
        [[ -f $old ]] || return 0
        if [[ -L $new || ( -e $new && ! -f $new ) ]]; then
            print -u2 -- "Cannot migrate $old to $new: expected a regular file"
            return 1
        fi
        if [[ -s $old && ! -s $new ]]; then
            # Stage in the cache so the final rename stays on one filesystem.
            tmp=$(mktemp "$GENERATED_COMPLETIONS_DIR/.$1.$$.XXXXXXXX") || return 1
            cp "$old" "$tmp" && [[ -s $tmp ]] && mv -f "$tmp" "$new" || return 1
        fi
        # An explicitly selected empty placeholder has no content to preserve.
        # For a nonempty source, always confirm the copy before removing it.
        if [[ -s $old ]] && ! cmp -s "$old" "$new"; then
            print -u2 -r -- "Skipped $old: could not confirm an identical cached copy"
            return 0
        fi
        rm -f "$old" || return 1
        rm -f "$GENERATED_COMPLETIONS_DIR/.failed-$1" || return 1
    } always {
        if [[ -n $tmp && -e $tmp ]]; then rm -f "$tmp"; fi
        zsystem flock -u "$fd"
    }
}

# A handwritten completion can have the same name as an old generated one.
# Validate the entire selection before moving any of the requested files.
_migrate_completions() {
    local func failed=0
    if (( ! $# )); then
        print -u2 'Usage: migrate-completions _kind [_kubectl ...]'
        return 2
    fi
    for func in "$@"; do
        case $func in
            _kubectl|_rustup|_cargo|_kind|_crc|_oc|_podman|_ng|_colima) ;;
            *) print -u2 -- "Unknown completion: $func"; return 2 ;;
        esac
    done
    mkdir -p "$GENERATED_COMPLETIONS_DIR" || return 1
    if [[ $GENERATED_COMPLETIONS_DIR -ef $COMPLETIONS_DIR ]]; then
        print -u2 "Cannot migrate completions into the same directory"
        return 1
    fi
    for func in "$@"; do
        _migrate_completion "$func" || failed=1
    done
    rm -f "$ZCOMPDUMP" || return 1
    compinit -d "$ZCOMPDUMP" || return 1
    _load_completion_overrides || return 1
    return $failed
}
