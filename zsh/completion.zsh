# Settings for autocompletion

COMPLETIONS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/zsh/completions"
GENERATED_COMPLETIONS_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/completions"
ZCOMPDUMP="${XDG_CACHE_HOME:-$HOME/.cache}/.zcompdump"
# Only explicit migration may change files in the personal directory.
fpath=($fpath "$GENERATED_COMPLETIONS_DIR")
if [[ -d $COMPLETIONS_DIR ]]; then fpath=("$COMPLETIONS_DIR" $fpath); fi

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
migrate-completions() {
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

# Generate completion files only if missing. Regenerate all with: update-completions
_gen_completion() {  # usage: _gen_completion <command> <file> <args...>
    local cmd=$1 func=$2 file="$GENERATED_COMPLETIONS_DIR/$2" tmp
    local marker="$GENERATED_COMPLETIONS_DIR/.failed-$2"
    shift 2
    # Reap interrupted writes without unlinking another shell's active file.
    for tmp in "$GENERATED_COMPLETIONS_DIR/.$func".<1->.????????(N.); do
        kill -0 "${tmp:r:e}" 2>/dev/null || rm -f "$tmp"
    done
    # Older temporary files have no PID. Give those a day to finish.
    for tmp in "$GENERATED_COMPLETIONS_DIR/.$func".????????(N.mh+24); do
        rm -f "$tmp"
    done
    if [[ -s $file && -e $marker ]]; then rm -f "$marker"; fi
    (( $+commands[$cmd] )) || return 0
    [[ $_completion_mode != refresh && ( -s $file || -e $marker ) ]] && return 0
    # Empty remnants of failed legacy generators cannot provide completions.
    local -a other=( ${^fpath:#$GENERATED_COMPLETIONS_DIR}/$func(N-.L+0) )
    (( $#other )) && return 0

    # Keep the last working file in place until the replacement is ready.
    setopt localoptions localtraps
    tmp=$(mktemp "$GENERATED_COMPLETIONS_DIR/.$func.$$.XXXXXXXX") || return 1
    # Clean up only this shell's file and propagate the interrupt.
    TRAPINT() { rm -f "$tmp"; return $((128 + $1)); }
    # Some tools (ng) select the script flavor from $SHELL, which may be bash.
    # mktemp already created this file. Override noclobber only for our own
    # temporary file. The absolute path from .zshrc takes precedence.
    # -p supplies a fallback for standalone use without a saved path.
    if SHELL=zsh "$cmd" "$@" >| "$tmp" </dev/null &&
       [[ -s $tmp ]] && command -p "${_mydots_zsh:-zsh}" -fn "$tmp" &&
       mv -f "$tmp" "$file"; then
        _completions_generated=1
        if [[ -e $marker ]]; then rm -f "$marker"; fi
        # compinit updates registrations but keeps previously loaded bodies.
        # Only invalidate a function that came from the file we just replaced.
        if [[ $_completion_mode == refresh && ${functions_source[$func]:-} == "$file" ]]; then
            unfunction "$func" || return 1
            autoload -Uz "$func"
        fi
    else
        rm -f "$tmp"
        if [[ ! -s $file ]]; then touch "$marker"; fi
        if [[ $_completion_mode == refresh ]]; then
            print -u2 -- "Failed to generate $func with $cmd"
        fi
        return 1
    fi
}

_gen_all_completions() {
    local _completion_mode=${1:-missing} failed=0
    mkdir -p "$GENERATED_COMPLETIONS_DIR" || return 1
    if [[ $GENERATED_COMPLETIONS_DIR:A == $COMPLETIONS_DIR:A ]]; then
        print -u2 -- "Cannot cache completions in the personal completions directory"
        return 1
    fi
    _gen_completion kubectl _kubectl completion zsh          || failed=1
    _gen_completion rustup  _rustup  completions zsh         || failed=1
    _gen_completion rustup  _cargo   completions zsh cargo   || failed=1
    _gen_completion kind    _kind    completion zsh          || failed=1
    _gen_completion crc     _crc     completion zsh          || failed=1
    _gen_completion oc      _oc      completion zsh          || failed=1
    _gen_completion podman  _podman  completion zsh          || failed=1
    _gen_completion ng      _ng      completion script       || failed=1
    _gen_completion colima  _colima  completion zsh          || failed=1
    return $failed
}

_load_completion_overrides() {
    # compinit stops at the first filename even if it is empty. Pin the
    # autoload to the first usable provider without modifying personal files.
    local empty func
    local -a scripts
    for empty in "$COMPLETIONS_DIR"/_(kubectl|rustup|cargo|kind|crc|oc|podman|ng|colima)(N.L0); do
        func=${empty:t}
        scripts=( ${^fpath}/$func(N-.L+0) )
        (( $#scripts )) || continue
        # A warm dump can already have registered an unresolved autoload.
        if [[ ${functions[$func]:-} == 'builtin autoload -X'* ]]; then
            unfunction "$func"
        fi
        autoload -Uz "$scripts[1]"
        compdef "$func" "${func#_}"
    done

    # Some Angular scripts have a stray quote in the loadautofunc check,
    # breaking the first TAB after ng. Register those scripts directly.
    scripts=( ${^fpath}/_ng(N-.L+0) )
    local script=${scripts[1]:-}
    [[ -f $script && -r $script ]] || return 0
    [[ $script == "$COMPLETIONS_DIR/_ng" || $script == "$GENERATED_COMPLETIONS_DIR/_ng" ]] || return 0
    [[ $(<"$script") == *'###-begin-ng-completions-###'* ]] || return 0
    source "$script"
}

update-completions() {
    local _completions_generated=0 failed=0
    # The user may have added completions since this shell started.
    if [[ -d $COMPLETIONS_DIR ]] && (( ! ${fpath[(Ie)$COMPLETIONS_DIR]} )); then
        fpath=("$COMPLETIONS_DIR" $fpath)
    fi
    _gen_all_completions refresh || failed=1
    rm -f "$ZCOMPDUMP" || return 1
    compinit -d "$ZCOMPDUMP" || return 1
    _load_completion_overrides || return 1
    return $failed
}

# Use modern completion system (full check once a day, cached dump otherwise)
autoload -Uz compinit
() {
    setopt localoptions extendedglob
    local _completions_generated=0
    mkdir -p "${ZCOMPDUMP:h}"
    _gen_all_completions 2>/dev/null || true  # Only update-completions reports failures.
    local -a stale
    stale=( $ZCOMPDUMP(#qN.mh+24) )  # non-empty if the dump is older than 24h
    if (( _completions_generated )) || (( ${#stale} )) || [[ ! -f $ZCOMPDUMP ]]; then
        rm -f "$ZCOMPDUMP"  # compinit would otherwise trust a stale dump with the same file count
        compinit -d "$ZCOMPDUMP"
    else
        compinit -C -d "$ZCOMPDUMP"
    fi
}

_load_completion_overrides

# Autosuggestions (optional plugin: Homebrew, or apt on Ubuntu)
for plugin in ${HOMEBREW_PREFIX:+$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh} \
              /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh; do
    [[ -r $plugin ]] && { source $plugin; break; }
done
(( $+widgets[autosuggest-accept] )) && bindkey '^[[Z' autosuggest-accept  # shift + tab

# search history by the whole typed prefix using arrow keys
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
for key in '\e[A' "${terminfo[kcuu1]}"; do [[ -n $key ]] && bindkey "$key" up-line-or-beginning-search; done
for key in '\e[B' "${terminfo[kcud1]}"; do [[ -n $key ]] && bindkey "$key" down-line-or-beginning-search; done

zstyle ':completion:*' auto-description 'specify: %d'
zstyle ':completion:*' completer _expand _complete _correct _approximate
zstyle ':completion:*:*:*:*:descriptions' format '%F{green}-- %d --%f'
zstyle ':completion:*:*:*:*:corrections' format '%F{yellow}!- %d (errors: %e) -!%f'
zstyle ':completion:*' group-name ''
zstyle ':completion:*' menu select=2
if whence dircolors >/dev/null; then
  eval "$(dircolors -b)"
  zstyle ':completion:*:default' list-colors ${(s.:.)LS_COLORS}
else
  export CLICOLOR=1
  zstyle ':completion:*:default' list-colors ''
fi
zstyle ':completion:*' list-prompt %SAt %p: Hit TAB for more, or the character to insert%s
zstyle ':completion:*' matcher-list '' 'm:{a-z}={A-Z}' 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=* r:|=* l:|=*'
zstyle ':completion:*' select-prompt %SScrolling active: current selection at %p%s
zstyle ':completion:*' use-compctl false
zstyle ':completion:*' verbose true
zstyle ':completion:*:*:kill:*:processes' list-colors '=(#b) #([0-9]#)*=0=01;31'
# BSD ps (macOS) uses "command", procps (Linux) uses "cmd"
if [[ $OSTYPE == darwin* ]]; then
  zstyle ':completion:*:kill:*' command 'ps -u $USER -o pid,%cpu,tty,cputime,command'
else
  zstyle ':completion:*:kill:*' command 'ps -u $USER -o pid,%cpu,tty,cputime,cmd'
fi
