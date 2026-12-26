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
