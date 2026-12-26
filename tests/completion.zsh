#!/usr/bin/env zsh
set -e
if [[ $HOME != "$PWD/home" || ${REPO:-} != "$PWD/repo copy" ]]; then
    echo "Use ./tests/run" >&2
    exit 2
fi
trap 'print -u2 "Failed at $0:$LINENO"' ZERR
export XDG_CONFIG_HOME="$HOME/config dir" XDG_CACHE_HOME="$HOME/cache dir"
old=$XDG_CONFIG_HOME/zsh/completions
cache=$XDG_CACHE_HOME/zsh/completions
(
    COMPLETIONS_DIR=$old GENERATED_COMPLETIONS_DIR=$cache ZCOMPDUMP=$XDG_CACHE_HOME/.zcompdump
    original_fpath=$FPATH
    for pass in 1 2; do
        source "$REPO/zsh/completions/generate.zsh"
        source "$REPO/zsh/completions/migrate.zsh"
        (( $+functions[update-completions] && $+functions[_migrate_completions] ))
        [[ $FPATH == "$original_fpath" && ! -e $XDG_CONFIG_HOME && ! -e $XDG_CACHE_HOME ]]
    done
)
echo "OK   Sourcing completion helpers twice leaves fpath and the filesystem alone"

mkdir -p "$old" "$cache" "$HOME/package"

# Each call starts a new shell, including the warm-cache path through compinit.
completion_shell() {
    zsh -fc '
        typeset -U fpath
        fpath=("$HOME/package" $fpath)
        source "$REPO/zsh/completion.zsh" || exit 1
        # A concurrent migration may be rebuilding the dump. Check this shell first.
        if (( ! ${+_comps} )); then
            print -u2 "Completion initialization failed in $1"
            autoload -Uz compaudit
            compaudit >&2
            exit 1
        fi
        (( ! $+functions[_migrate_completion] )) || exit 1
        case $1 in
            lazy)
                migrate-completions _kind || exit 1
                (( $+functions[_migrate_completion] )) || exit 1
                _mydots_completion_dir="$HOME/missing"
                migrate-completions _kind ;;
            start) [[ -s $ZCOMPDUMP ]] ;;
            check-ng) [[ $ng_loaded == yes ]] ;;
            check-personal) [[ $_comps[personalctl] == _kubectl ]] ;;
            check-empty)
                [[ $_comps[kind] == _kind ]] || exit 1
                _kind
                [[ $kind_version == cached && -f $COMPLETIONS_DIR/_kind ]] ;;
            check-shared) [[ $_comps[sharedkind] == _kind && $_comps[sharedcolima] == _colima ]] ;;
            migrate) shift; migrate-completions "$@" ;;
            refresh) update-completions ;;
            *) exit 2 ;;
        esac
    ' test "$@"
}

# A fresh dump is reused. An old one must be rebuilt even at the same file count.
(
    export XDG_CONFIG_HOME="$HOME/dump config" XDG_CACHE_HOME="$HOME/dump cache"
    dump=$XDG_CACHE_HOME/.zcompdump
    completion_shell start
    print '# cache sentinel' >> "$dump"
    completion_shell start
    grep -q 'cache sentinel' "$dump"
    touch -t 200001010000 "$dump"
    completion_shell start
    if grep -q 'cache sentinel' "$dump"; then exit 1; fi
)
echo "OK   Warm startup reuses the dump and stale startup rebuilds it"

XDG_CONFIG_HOME="$HOME/lazy config" XDG_CACHE_HOME="$HOME/lazy cache" completion_shell lazy
echo "OK   Migration loads only on demand and works on repeated calls"

# Capture generator arguments even for tools with a system-provided completion.
(
    export XDG_CONFIG_HOME="$HOME/tools config" XDG_CACHE_HOME="$HOME/tools cache"
    COMPLETIONS_DIR=$XDG_CONFIG_HOME/zsh/completions
    GENERATED_COMPLETIONS_DIR=$XDG_CACHE_HOME/zsh/completions
    source "$REPO/zsh/completions/generate.zsh"
    _gen_completion() { print -r -- "$@" }
    _gen_all_completions >actual
    cat >expected <<'ARGS'
kubectl _kubectl completion zsh
rustup _rustup completions zsh
rustup _cargo completions zsh cargo
kind _kind completion zsh
crc _crc completion zsh
oc _oc completion zsh
podman _podman completion zsh
ng _ng completion script
colima _colima completion zsh
ARGS
    cmp expected actual
    completion_shell migrate "${_mydots_completions[@]}"
)
echo "OK   All generated completions use the expected arguments and allow migration"

print '#compdef kind' > "$old/_kind"
chmod 444 "$old/_kind"
print '#compdef personalctl' > "$old/_kubectl"
print '#compdef newer' > "$cache/_kubectl"
print '#compdef podman' > "$old/_podman"
cp "$old/_podman" "$cache/_podman"
: > "$cache/_kind"
: > "$cache/.failed-_kind"
: > "$old/_rustup"
print '#compdef personal' > "$old/_personal"
ln -s _personal "$old/_oc"
cat > "$old/_ng" <<'NG'
#compdef ng
###-begin-ng-completions-###
ng_loaded=yes
NG
completion_shell check-ng
[[ -s $old/_kind && ! -s $cache/_kind && -e $old/_rustup ]]
for invalid in ../_personal '_ki*' _personal; do
    if completion_shell migrate _kind "$invalid" >log 2>&1; then exit 1; fi
    grep -Fq "Unknown completion: $invalid" log
done
[[ -s $old/_kind && ! -s $cache/_kind ]]
completion_shell migrate _kind _kubectl _podman _rustup _oc _ng 2>log
grep -Fq "Skipped $old/_oc: symlink" log
grep -Fq "Skipped $old/_kubectl:" log
[[ $(<"$cache/_kind") == '#compdef kind' && ! -e $cache/.failed-_kind ]]
completion_shell check-personal
[[ $(<"$cache/_kubectl") == '#compdef newer' && $(<"$old/_kubectl") == '#compdef personalctl' ]]
[[ $(<"$cache/_podman") == '#compdef podman' && ! -e $old/_podman ]]
[[ ! -e $old/_rustup && ! -e $cache/_rustup && ! -e $old/_kind ]]
[[ -L $old/_oc && -s $old/_personal && ! -e $old/_ng ]]
echo "OK   Read-only migration, cache conflicts, empty files, symlinks and Angular"

(
    ln -s "$HOME" "$PWD/linked home"
    export HOME="$PWD/linked home"
    export XDG_CONFIG_HOME="$HOME/.config" XDG_CACHE_HOME="$HOME/.cache"
    old=$XDG_CONFIG_HOME/zsh/completions
    mkdir -p "$old"
    print '#compdef kind' > "$old/_kind"
    completion_shell migrate _kind
    [[ ! -e $old/_kind && $(<"$XDG_CACHE_HOME/zsh/completions/_kind") == '#compdef kind' ]]
)
echo "OK   Explicit migration works under a linked home directory"

(
    export XDG_CONFIG_HOME="$HOME/empty config" XDG_CACHE_HOME="$HOME/empty cache"
    old=$XDG_CONFIG_HOME/zsh/completions
    cache=$XDG_CACHE_HOME/zsh/completions
    mkdir -p "$old" "$cache"
    : > "$old/_kind"
    printf '#compdef kind\nkind_version=cached\n' > "$cache/_kind"
    completion_shell check-empty
    completion_shell check-empty
    [[ ! -s $old/_kind ]]
    completion_shell migrate _kind
    [[ ! -e $old/_kind && $(<"$cache/_kind") == *'kind_version=cached' ]]
)
echo "OK   Empty legacy files leave cached completions usable until explicit migration"

# Simulate a partial copy and check an explicit retry can recover.
print '#compdef crc' > "$old/_crc"
mkdir faults
printf '#!/bin/sh\necho partial > "$2"\nexit 12\n' > faults/cp
chmod +x faults/cp
if PATH="$PWD/faults:$PATH" completion_shell migrate _crc; then exit 1; fi
[[ -s $old/_crc && ! -e $cache/_crc ]]

# Two fresh shells retry the same file. Both must see it, only one should copy it.
cat > faults/cp <<'SH'
#!/bin/sh
echo "$1" >> "$HOME/copies"
exec "$PWD/bin/cp" "$@"
SH
unsetopt bgnice
PATH="$PWD/faults:$PATH" completion_shell migrate _crc &
first=$!
PATH="$PWD/faults:$PATH" completion_shell migrate _crc &
second=$!
wait "$first"
wait "$second"
[[ $(<"$HOME/copies") == "$old/_crc" && $(<"$cache/_crc") == '#compdef crc' ]]
echo "OK   Failed migration preserves the original and two retries copy it once"

# The cleanup pass must not remove an active shell's temporary file.
live="$cache/._kind.$$.12345678"
stale="$cache/._kind.$first.12345678"
touch "$live" "$stale"
completion_shell start
[[ -f $live && ! -e $stale ]]
rm "$live"
echo "OK   Cleanup distinguishes an active writer from an exited process"

# No real CLI is required. A separate tool succeeds even when kind fails.
cat > bin/kind <<'SH'
#!/bin/sh
echo "$MODE" >> "$HOME/calls"
echo 'generator diagnostic' >&2
case "$MODE" in
    fail) echo partial; exit 7 ;;
    empty) exit 0 ;;
    invalid) echo '#compdef kind'; echo 'if true; then' ;;
    *) echo "#compdef kind"; echo "kind_version=$MODE"; echo "# $MODE" ;;
esac
SH
cat > bin/colima <<'SH'
#!/bin/sh
echo '#compdef colima'
echo "colima_version=$MODE"
echo "# $MODE"
SH
chmod +x bin/kind bin/colima
rm "$cache/_kind"
export MODE=fail
completion_shell start >log 2>&1
[[ ! -s log && -f $cache/.failed-_kind && ! -e $cache/_kind ]]
completion_shell start >log 2>&1
[[ ! -s log && $(<"$HOME/calls") == fail ]]
export MODE=good
completion_shell refresh >log 2>&1
[[ ! -e $cache/.failed-_kind && $(<"$cache/_kind") == *'# good' ]]
echo "OK   Quiet startup, skipped retries and manual recovery"

(
    export XDG_CACHE_HOME="$HOME/noclobber cache" MODE=initial
    setopt noclobber
    source "$REPO/zsh/completion.zsh" || exit 1
    [[ -o noclobber && $(<"$GENERATED_COMPLETIONS_DIR/_kind") == *'# initial' ]]
    MODE=refreshed
    update-completions >|log 2>&1
    [[ -o noclobber && $(<"$GENERATED_COMPLETIONS_DIR/_kind") == *'# refreshed' ]]
    [[ ! -e $GENERATED_COMPLETIONS_DIR/.failed-_kind ]]
)
echo "OK   Generation and refresh respect the user's noclobber option"

(
    export XDG_CONFIG_HOME="$HOME/placeholder" XDG_CACHE_HOME="$HOME/placeholder cache"
    mkdir -p "$XDG_CONFIG_HOME/zsh/completions"
    : > "$XDG_CONFIG_HOME/zsh/completions/_kind"
    source "$REPO/zsh/completion.zsh" || exit 1
    _kind
    [[ $kind_version == good ]]
    MODE=changed
    update-completions >log 2>&1
    _kind
    [[ $kind_version == changed && -f $COMPLETIONS_DIR/_kind && ! -s $COMPLETIONS_DIR/_kind ]]
)
echo "OK   Empty legacy files allow generation and refresh without removal"

# With no cache, a personal script still belongs to the user across refreshes.
(
    export XDG_CONFIG_HOME="$HOME/manual" XDG_CACHE_HOME="$HOME/manual cache"
    old=$XDG_CONFIG_HOME/zsh/completions
    mkdir -p "$old"
    printf '#compdef kind\nkind_version=handwritten\n' > "$old/_kind"
    source "$REPO/zsh/completion.zsh" || exit 1
    update-completions
    _kind
    [[ $kind_version == handwritten && -s $old/_kind && ! -e $GENERATED_COMPLETIONS_DIR/_kind ]]
    [[ ! -e $GENERATED_COMPLETIONS_DIR/.migrate.lock ]]
)
echo "OK   Startup and refresh preserve manual completions with an empty cache"

(
    export MODE=invalid XDG_CACHE_HOME="$HOME/invalid cache"
    cache="$XDG_CACHE_HOME/zsh/completions"
    completion_shell start >log 2>&1
    [[ ! -s log && -f $cache/.failed-_kind && ! -e $cache/_kind ]]
    MODE=good completion_shell refresh >log 2>&1
    [[ ! -e $cache/.failed-_kind && -s $cache/_kind ]]
)
echo "OK   Syntax errors on first generation are quiet and recoverable"

# A local zsh wrapper that accepts any input must not validate the cache.
(
    mkdir shadow
    printf '#!/bin/sh\ntouch "$HOME/wrapper-called"\nexit 0\n' > shadow/zsh
    chmod +x shadow/zsh
    export PATH="$PWD/shadow:$PATH" XDG_CACHE_HOME="$HOME/checker cache" MODE=good
    source "$REPO/zsh/completion.zsh" || exit 1
    [[ -s $GENERATED_COMPLETIONS_DIR/_kind ]]
    MODE=invalid
    if update-completions >log 2>&1; then exit 1; fi
    [[ ! -e $HOME/wrapper-called && $(<"$GENERATED_COMPLETIONS_DIR/_kind") == *'# good' ]]
)
echo "OK   The syntax checker ignores a zsh wrapper in PATH"

# Invoke the functions directly so Zsh loads their bodies in this same shell.
(
    source "$REPO/zsh/completion.zsh" || exit 1
    _kind
    _colima
    [[ $kind_version == good && $colima_version == good ]]

    export MODE=next
    update-completions >log 2>&1
    _kind
    _colima
    [[ $kind_version == next && $colima_version == next ]]

    MODE=fail
    if update-completions >log 2>&1; then exit 1; fi
    unset kind_version colima_version
    _kind
    _colima
    [[ $kind_version == next && $colima_version == fail ]]

    # A local override must survive even when its cache file is updated.
    _kind() { kind_version=custom; }
    MODE=good
    unset ng_loaded
    update-completions >log 2>&1
    _kind
    [[ $kind_version == custom && $ng_loaded == yes ]]
)
echo "OK   Loaded completions refresh in the current shell, including partial success"

for MODE in fail empty invalid; do
    if completion_shell refresh >log 2>&1; then
        print -u2 "Unexpected success for $MODE"
        exit 1
    fi
    grep -q 'Failed to generate _kind' log
    [[ $(<"$cache/_kind") == *'# good' && ! -e $cache/.failed-_kind ]]
    [[ $(<"$cache/_colima") == *"# $MODE" && -s $old/_personal ]]
    leftovers=("$cache"/._kind.*(N))
    (( $#leftovers == 0 ))
done
echo "OK   Atomic refresh, failure status and other tools"

# A linked directory can belong to a package manager. Test both a cache
# conflict and a missing cache entry with the corresponding CLIs installed.
(
    export XDG_CONFIG_HOME="$HOME/linked config" XDG_CACHE_HOME="$HOME/linked cache"
    shared="$HOME/shared completions"
    cache="$XDG_CACHE_HOME/zsh/completions"
    mkdir -p "$shared" "$XDG_CONFIG_HOME/zsh" "$cache"
    ln -s "$shared" "$XDG_CONFIG_HOME/zsh/completions"
    print '#compdef sharedkind' > "$shared/_kind"
    print '#compdef sharedcolima' > "$shared/_colima"
    print '#compdef cachedkind' > "$cache/_kind"
    completion_shell check-shared
    completion_shell migrate _kind _colima 2>log
    grep -Fq "Skipped $XDG_CONFIG_HOME/zsh/completions/_kind: symlink" log
    completion_shell refresh
    [[ -L $XDG_CONFIG_HOME/zsh/completions ]]
    [[ $(<"$shared/_kind") == '#compdef sharedkind' && $(<"$shared/_colima") == '#compdef sharedcolima' ]]
    [[ $(<"$cache/_kind") == '#compdef cachedkind' && ! -e $cache/_colima ]]
)
echo "OK   Symlinked completion directory stays intact and takes priority over the cache"

(
    export XDG_CONFIG_HOME="$HOME/parent link" XDG_CACHE_HOME="$HOME/parent cache"
    shared="$HOME/shared zsh/completions"
    mkdir -p "$shared" "$XDG_CONFIG_HOME"
    ln -s "${shared:h}" "$XDG_CONFIG_HOME/zsh"
    print '#compdef sharedkind' > "$shared/_kind"
    print '#compdef sharedcolima' > "$shared/_colima"
    completion_shell check-shared
    completion_shell migrate _kind _colima 2>log
    grep -Fq "Skipped $XDG_CONFIG_HOME/zsh/completions/_colima: symlink" log
    completion_shell refresh
    [[ -s $shared/_kind && -s $shared/_colima ]]
    [[ ! -e $XDG_CACHE_HOME/zsh/completions/_kind ]]
    rm "$shared/_kind" "$shared/_colima"
    completion_shell start
    [[ -d $shared ]]
)
echo "OK   Migration preserves files and empty directories under a symlinked parent"

print '#compdef kind' > "$HOME/package/_kind"
completion_shell refresh
[[ $(<"$cache/_kind") == *'# good' ]]
echo "OK   Package priority"
