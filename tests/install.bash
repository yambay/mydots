#!/usr/bin/env bash
set -euo pipefail
if [[ $HOME != "$PWD/home" || ${REPO:-} != "$PWD/repo copy" ]]; then
    echo "Use ./tests/run" >&2
    exit 2
fi
trap 'echo "Failed at $0:$LINENO: $BASH_COMMAND" >&2' ERR
export XDG_CONFIG_HOME="$HOME/config path" COPILOT_HOME="$HOME/copilot path"
export CDPATH="$PWD"
installer="repo copy/install.sh"
settings="$COPILOT_HOME/settings.json"
template="$REPO/copilot/settings.json"

echo original > "$HOME/.vimrc"
"$installer" --dry-run > preview
grep -q 'Would back up' preview
[[ $(<"$HOME/.vimrc") == original && ! -e "$XDG_CONFIG_HOME" && ! -e "$COPILOT_HOME" ]]
[[ ! -L "$HOME/.zshenv" && ! -L "$HOME/.zshrc" ]]
if "$installer" --invalid >log 2>&1; then exit 1; fi
mv "$template" saved
if "$installer" >log 2>&1; then exit 1; fi
grep -q 'settings.json' log
[[ ! -L "$HOME/.vimrc" && ! -e "$HOME/.zshrc" ]]
mv saved "$template"
echo "OK   Dry run, invalid arguments and preflight before any changes"

# Reject overlaps before the first backup, even when a parent is a symlink.
expect_overlap() {
    if "$installer" "$@" >log 2>&1; then
        echo "Installer accepted overlapping paths" >&2
        exit 1
    fi
    grep -q 'overlaps' log
}
ln -s "$REPO" repo-link
XDG_CONFIG_HOME="$REPO" expect_overlap --dry-run
XDG_CONFIG_HOME="$PWD/repo-link" expect_overlap
COPILOT_HOME="$REPO/copilot" expect_overlap
HOME="$REPO" expect_overlap
[[ -f "$REPO/ghostty/config.ghostty" && ! -L "$REPO/ghostty" ]]
[[ ! -L "$HOME/.vimrc" && $(<"$HOME/.vimrc") == original && ! -e "$HOME/.zshenv" ]]
[[ ! -e "$XDG_CONFIG_HOME" && ! -e "$COPILOT_HOME" ]]
! compgen -G "$REPO/ghostty.bak.*" >/dev/null || exit 1

# Backing up ghostty would also move a checkout nested inside it.
mkdir -p nested/ghostty
cp -R "$REPO" nested/ghostty/repo
installer=nested/ghostty/repo/install.sh XDG_CONFIG_HOME="$PWD/nested" expect_overlap
[[ -f nested/ghostty/repo/install.sh && ! -L "$HOME/.vimrc" ]]
echo "OK   Source collisions and destinations containing the checkout"

# Fail after the old file has been backed up.
mkdir faults
printf '#!/bin/sh\nexit 19\n' > faults/ln
chmod +x faults/ln
rc=0
PATH="$PWD/faults:$PATH" "$installer" >log 2>&1 || rc=$?
[[ $rc == 19 && $(<"$HOME/.vimrc") == original ]]
grep -q 'Restored:' log
! compgen -G "$HOME/.vimrc.bak.*" >/dev/null || exit 1
echo "OK   Failed link restores the original and preserves the exit status"

mkdir -p "$XDG_CONFIG_HOME/ghostty" "$COPILOT_HOME"
echo old > "$XDG_CONFIG_HOME/ghostty/config"
ln -s missing "$HOME/.zshrc"
ln -s "$template" "$settings"
printf '#!/bin/sh\necho partial > "$2"\nexit 23\n' > faults/cp
chmod +x faults/cp
rm faults/ln
rc=0
PATH="$PWD/faults:$PATH" "$installer" >log 2>&1 || rc=$?
[[ $rc == 23 && $(readlink "$settings") == "$template" ]]
! compgen -G "$settings.tmp.*" >/dev/null || exit 1
"$installer" >log
[[ ! -L "$settings" ]]
cmp "$settings" "$template"
echo local > "$settings"
"$installer" >log
[[ $(<"$settings") == local ]]
echo "OK   Copilot copy failure, legacy link conversion and local edits"

[[ $(readlink "$HOME/.vimrc") == "$REPO/.vimrc" ]]
for file in .zshenv .zshrc; do
    [[ $(readlink "$HOME/$file") == "$REPO/zsh/$file" ]]
done
[[ $(readlink "$XDG_CONFIG_HOME/ghostty") == "$REPO/ghostty" ]]
[[ $(readlink "$COPILOT_HOME/copilot-instructions.md") == "$REPO/copilot/copilot-instructions.md" ]]
[[ $(cat "$XDG_CONFIG_HOME"/ghostty.bak.*/ghostty/config) == old ]]
[[ $(readlink "$HOME"/.zshrc.bak.*/.zshrc) == missing ]]
rm "$HOME/.vimrc"
echo second > "$HOME/.vimrc"
"$installer" >log
backups=("$HOME"/.vimrc.bak.*/.vimrc)
[[ ${#backups[@]} == 2 ]]
grep -qx original "${backups[@]}"
grep -qx second "${backups[@]}"
echo "OK   CDPATH, custom paths, directory, broken link and unique backups"
