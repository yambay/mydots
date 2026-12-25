#!/usr/bin/env zsh
set -e
if [[ $HOME != "$PWD/home" || ${REPO:-} != "$PWD/repo copy" ]]; then
    echo "Use ./tests/run" >&2
    exit 2
fi
trap 'print -u2 "Failed at $0:$LINENO"' ZERR
"$REPO/install.sh" >log
[[ -L $HOME/.zshrc && -L $HOME/.config/ghostty && -f $HOME/.copilot/settings.json ]]
zsh -c '[[ $XDG_CONFIG_HOME == $HOME/.config && $XDG_CACHE_HOME == $HOME/.cache &&
          $XDG_DATA_HOME == $HOME/.local/share && $XDG_STATE_HOME == $HOME/.local/state &&
          ! -d $XDG_CACHE_HOME && -z $HISTFILE ]]'
echo "OK   Fresh install and non-interactive XDG defaults"

# Avoid system startup files and Homebrew's absolute executable paths.
for exe in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
    functions[$exe]='return 0'
done
function apt-get() { return 0; }
mkdir -p "$HOME/.cache"
print 'echo previous' > "$HOME/.cache/.zsh_history"
source "$HOME/.zshenv"
source "$HOME/.zshrc" || exit 1
[[ $ZSH_SETTINGS == "$REPO/zsh" && $EDITOR == vi && $VISUAL == vi ]]
[[ $HISTFILE == "$XDG_STATE_HOME/zsh/history" && $(<"$HISTFILE") == 'echo previous' ]]
[[ ! -e $HOME/.cache/.zsh_history && -s $ZCOMPDUMP ]]
[[ $aliases[gc] == 'git commit -m' && $aliases[asr] == 'apt search' ]]
(( ! ${+aliases[as]} && ! ${+aliases[idea]} ))
print 'export EDITOR=test-editor' > "$HOME/.zshrc.local"
source "$HOME/.zshrc" || exit 1
[[ $EDITOR == test-editor && $#fpath == ${#${(u)fpath}} ]]
echo "OK   Symlink resolution, editor fallback, history, aliases and local overrides"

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
