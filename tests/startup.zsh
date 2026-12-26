#!/usr/bin/env zsh
set -e
if [[ $HOME != "$PWD/home" || ${REPO:-} != "$PWD/repo copy" ]]; then
    echo "Use ./tests/run" >&2
    exit 2
fi
trap 'print -u2 "Failed at $0:$LINENO"' ZERR
ln -s "$REPO" "linked checkout"
"./linked checkout/install.sh" >log
[[ $(readlink "$HOME/.zshrc") == "$REPO/zsh/.zshrc" ]]
rm "linked checkout"
[[ -L $HOME/.zshrc && -L $HOME/.config/ghostty && -f $HOME/.copilot/settings.json ]]
zsh -c '[[ $XDG_CONFIG_HOME == $HOME/.config && $XDG_CACHE_HOME == $HOME/.cache &&
          $XDG_DATA_HOME == $HOME/.local/share && $XDG_STATE_HOME == $HOME/.local/state &&
          ! -d $XDG_CACHE_HOME && -z $HISTFILE ]]'
echo "OK   Fresh install through a symlinked checkout and non-interactive XDG defaults"

# Avoid system startup files and Homebrew's absolute executable paths.
for exe in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
    functions[$exe]='return 0'
done
function apt-get() { return 0; }

(
    export HOME="$PWD/versioned shell"
    mkdir "$HOME"
    ZSH_ARGZERO="$HOME/zsh-$ZSH_VERSION"
    ln -s "$commands[zsh]" "$ZSH_ARGZERO"
    source "$REPO/zsh/.zshenv"
    source "$REPO/zsh/.zshrc" || exit 1
    [[ $_mydots_zsh == "$ZSH_ARGZERO" ]]
)
echo "OK   A versioned Zsh executable takes precedence over PATH"

# A non-system Zsh is available at startup. Local tools then shadow it.
(
    export HOME="$PWD/checker home" REAL_ZSH="$commands[zsh]"
    mkdir -p "$HOME/prefix/bin" "$HOME/tools"
    cat > "$HOME/prefix/bin/zsh" <<'SH'
#!/bin/sh
echo "$1" >> "$HOME/checks"
exec "$REAL_ZSH" "$@"
SH
    printf '#!/bin/sh\nexit 1\n' > "$HOME/tools/zsh"
    printf '#!/bin/sh\necho "#compdef kind"\n' > "$HOME/tools/kind"
    chmod +x "$HOME/prefix/bin/zsh" "$HOME/tools/"*
    print 'path=("$HOME/tools" $path)' > "$HOME/.zshrc.local"
    path=("$HOME/prefix/bin" $path)
    ZSH_ARGZERO="$commands[git]"  # An unrelated executable supplied by zsh -c.
    source "$REPO/zsh/.zshenv"
    source "$REPO/zsh/.zshrc" || exit 1
    [[ -s $GENERATED_COMPLETIONS_DIR/_kind && $commands[zsh] == "$HOME/tools/zsh" ]]
    source "$REPO/zsh/.zshrc" || exit 1
    update-completions
    [[ $(<"$HOME/checks") == $'-fn\n-fn' ]]
)
echo "OK   Startup and refresh use the syntax checker selected before local PATH changes"

mkdir -p "$HOME/.cache"
print 'echo previous' > "$HOME/.cache/.zsh_history"
source "$HOME/.zshenv"
HOMEBREW_PREFIX="$HOME/brew prefix"
mkdir -p "$HOMEBREW_PREFIX"/opt/openjdk@{21,25}/bin
source "$HOME/.zshrc" || exit 1
[[ $PATH != *openjdk* && -z $JAVA_VERSION && -z $DOCKER_HOST ]]
[[ $ZSH_SETTINGS == "$REPO/zsh" && $EDITOR == vi && $VISUAL == vi ]]
[[ $HISTFILE == "$XDG_STATE_HOME/zsh/history" && $(<"$HISTFILE") == 'echo previous' ]]
[[ ! -e $HOME/.cache/.zsh_history && -s $ZCOMPDUMP ]]
[[ $aliases[gc] == 'git commit -m' && $aliases[asr] == 'apt search' ]]
(( ! ${+aliases[as]} && ! ${+aliases[idea]} ))
print 'export EDITOR=test-editor' > "$HOME/.zshrc.local"
source "$HOME/.zshrc" || exit 1
[[ $EDITOR == test-editor && $#fpath == ${#${(u)fpath}} ]]
[[ $_mydots_completion_dir == "$REPO/zsh/completions" ]]
(( $+functions[update-completions] && $+functions[migrate-completions] ))
(( ! $+functions[_migrate_completions] ))
migrate-completions _kind
(( $+functions[_migrate_completions] ))
echo "OK   Symlink resolution, editor fallback, history, aliases and local overrides"

(
    export XDG_STATE_HOME="$HOME/other state"
    old="$HOME/.cache/.zsh_history"
    print 'echo linked' > "$HOME/.cache/prior"
    ln -s prior "$old"
    source "$HOME/.zshrc" || exit 1
    [[ $(readlink "$old") == prior && $(<"$old") == 'echo linked' ]]
    [[ ! -e $HISTFILE && ! -L $HISTFILE ]]
    rm "$old"
    print 'echo retained' > "$old"
    ln -s missing "$HISTFILE"
    source "$HOME/.zshrc" || exit 1
    [[ $(readlink "$HISTFILE") == missing && $(<"$old") == 'echo retained' ]]
)
echo "OK   History migration preserves relative source links and dangling destination links"

source "$ZSH_SETTINGS/modules/colima.zsh"
[[ -z $DOCKER_HOST && -z $TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE ]]
JAVA_VERSION=17
source "$ZSH_SETTINGS/modules/java.zsh"
[[ $PATH != *openjdk* ]]
echo "OK   Missing Colima and unavailable JDK leave the environment unchanged"

# Only the local file makes this CLI visible to the completion generator.
mkdir "$HOME/tools"
printf '#!/bin/sh\necho "#compdef colima"\n' > "$HOME/tools/colima"
chmod +x "$HOME/tools/colima"
cat > "$HOME/.zshrc.local" <<'LOCAL'
path=("$HOME/tools" $path)
JAVA_VERSION=21
source "$ZSH_SETTINGS/modules/java.zsh"
source "$ZSH_SETTINGS/modules/colima.zsh"
LOCAL
export XDG_CONFIG_HOME="$HOME/custom config"
source "$HOME/.zshrc" || exit 1
[[ $path[1] == "$HOMEBREW_PREFIX/opt/openjdk@21/bin" ]]
[[ $DOCKER_HOST == "unix://$XDG_CONFIG_HOME/colima/default/docker.sock" ]]
[[ $TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE == /var/run/docker.sock ]]
[[ -s $GENERATED_COMPLETIONS_DIR/_colima ]]
source "$HOME/.zshrc.local"
[[ $#path == ${#${(u)path}} ]]
echo "OK   Local modules run before completion generation and keep PATH unique"

(
    mkdir -p "$HOME/.config/colima" "$HOME/.colima" "$XDG_CONFIG_HOME/colima"
    export COLIMA_HOME="$HOME/missing"
    unset DOCKER_HOST
    source "$ZSH_SETTINGS/modules/colima.zsh"
    [[ $DOCKER_HOST == "unix://$HOME/.colima/default/docker.sock" ]]
    export COLIMA_HOME="$HOME/.config/colima/"
    unset DOCKER_HOST
    source "$ZSH_SETTINGS/modules/colima.zsh"
    [[ $DOCKER_HOST == "unix://$HOME/.config/colima/default/docker.sock" ]]
)
echo "OK   Colima directory precedence with a custom XDG path and no socket"

(
    export COLIMA_HOME="$HOME/profiles"
    mkdir "$COLIMA_HOME"
    for name expected in \
        '' default \
        default default \
        colima default \
        work work \
        colima-work work \
        colima-colima-work colima-work; do
        unset DOCKER_HOST
        export COLIMA_PROFILE=$name
        source "$ZSH_SETTINGS/modules/colima.zsh"
        [[ $DOCKER_HOST == "unix://$COLIMA_HOME/$expected/docker.sock" && $COLIMA_PROFILE == "$name" ]]
    done
)
echo "OK   Colima profiles use the short name without changing COLIMA_PROFILE"

unset TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE
export DOCKER_HOST=unix:///custom.sock
source "$ZSH_SETTINGS/modules/colima.zsh"
[[ $DOCKER_HOST == unix:///custom.sock && -z $TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE ]]
unset DOCKER_HOST
export DOCKER_CONTEXT=remote
source "$ZSH_SETTINGS/modules/colima.zsh"
[[ -z $DOCKER_HOST && -z $TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE ]]
unset DOCKER_CONTEXT
export TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/custom.sock
source "$ZSH_SETTINGS/modules/colima.zsh"
[[ $TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE == /custom.sock ]]
echo "OK   Colima respects Docker host, context and Testcontainers overrides"

mkdir project
cd project
git init -q
echo initial > tracked
git add tracked
git -c user.name=Test -c user.email=test@example.invalid commit -qm initial
echo edited >> tracked
echo staged > staged
git add staged
echo new > untracked
vcs_info || exit 1
[[ $vcs_info_msg_0_ == *'*'*'+'*'?'* ]]
vcs-status-toggle >/dev/null
vcs_info || exit 1
[[ $vcs_info_msg_0_ != *[+\*\?]* ]]
echo "OK   Git prompt status markers and toggle"
