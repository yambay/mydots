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
local_rc="$HOME/.zshrc.local"
local_template="$REPO/zsh/.zshrc.local.example"

# Sourcing the helpers should neither run preflight nor start installation.
(
    shopt -s nullglob dotglob
    dry_run=false
    for _ in 1 2; do
        # shellcheck source=install/preflight.bash
        source "$REPO/install/preflight.bash"
        # shellcheck source=install/operations.bash
        source "$REPO/install/operations.bash"
        declare -F preflight install_link copy_once >/dev/null
        entries=("$HOME"/*)
        (( ${#entries[@]} == 0 ))
    done
)
echo "OK   Installer helpers can be sourced twice without writes"

echo original > "$HOME/.vimrc"
"$installer" --dry-run > preview
grep -q 'Would back up' preview
grep -Fq "Would copy: $local_template -> $local_rc" preview
if grep -Eq 'Upgrade note|migrate-completions' preview; then exit 1; fi
[[ ! -e "$local_rc" && ! -L "$local_rc" ]]
[[ $(<"$HOME/.vimrc") == original && ! -e "$XDG_CONFIG_HOME" && ! -e "$COPILOT_HOME" ]]
[[ ! -L "$HOME/.zshenv" && ! -L "$HOME/.zshrc" ]]
if "$installer" --invalid >log 2>&1; then exit 1; fi
for src in "$REPO"/install/{preflight,operations}.bash "$template" "$local_template" \
           "$REPO"/zsh/modules/{java,colima}.zsh "$REPO"/zsh/completions/{generate,migrate}.zsh; do
    mv "$src" saved
    if "$installer" >log 2>&1; then exit 1; fi
    grep -Fq "$src" log
    [[ ! -L "$HOME/.vimrc" && ! -e "$HOME/.zshrc" && ! -e "$local_rc" ]]
    mv saved "$src"
done
echo "OK   Dry run, invalid arguments and preflight before any changes"

# Detect an upgrade before the installer creates the link or the template.
(
    export HOME="$PWD/upgrade"
    unset XDG_CONFIG_HOME COPILOT_HOME
    mkdir "$HOME"
    echo 'JAVA_VERSION=21' > "$HOME/.zshrc.local"
    "$installer" --dry-run >preview
    if grep -q 'Upgrade note' preview; then exit 1; fi
    rm "$HOME/.zshrc.local"
    ln -s "$REPO/zsh/.zshrc" "$HOME/.zshrc"
    "$installer" --dry-run >preview
    grep -Fq "Would copy: $local_template -> $HOME/.zshrc.local" preview
    [[ $(grep -c 'Upgrade note' preview) == 1 && ! -e "$HOME/.zshrc.local" ]]
    [[ ! -e "$HOME/.local/state" ]]
    "$installer" >log
    [[ $(grep -c 'Upgrade note' log) == 1 ]]
    [[ -d "$HOME/.local/state/mydots/zsh-modules-notice" ]]
    cmp "$HOME/.zshrc.local" "$local_template"
    "$installer" >log
    if grep -q 'Upgrade note' log; then exit 1; fi
)
echo "OK   Upgrade notice for a linked .zshrc before the first local template copy"

expect_invalid_copy_target() {
    local target=$1
    shift
    if "$installer" "$@" >log 2>&1; then
        echo "Installer accepted invalid copy destination $target" >&2
        exit 1
    fi
    grep -Fq "Expected a regular file: $target" log
    [[ ! -L "$HOME/.vimrc" && $(<"$HOME/.vimrc") == original && ! -e "$HOME/.zshrc" ]]
}
mkdir "$COPILOT_HOME"
for target in "$local_rc" "$settings"; do
    mkdir "$target"
    expect_invalid_copy_target "$target" --dry-run
    expect_invalid_copy_target "$target"
    rmdir "$target"
    ln -s "$HOME" "$target"
    expect_invalid_copy_target "$target"
    rm "$target"
    mkfifo "$target"
    expect_invalid_copy_target "$target"
    rm "$target"
done
rmdir "$COPILOT_HOME"
echo "OK   Copy targets are checked before writes, including directories, links and FIFOs"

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

# Exercise real filesystem semantics without folding distinct names on Linux.
if [[ "$PWD/REPO COPY" -ef "$REPO" ]]; then
    XDG_CONFIG_HOME="$PWD/REPO COPY" expect_overlap --dry-run
    XDG_CONFIG_HOME="$PWD/REPO COPY" expect_overlap
    installer=nested/ghostty/repo/install.sh XDG_CONFIG_HOME="$PWD/NESTED" expect_overlap
    [[ -f "$REPO/ghostty/config.ghostty" && ! -L "$REPO/ghostty" ]]
    [[ -f nested/ghostty/repo/install.sh && ! -L "$HOME/.vimrc" ]]
    echo "OK   Source directories protected on case-insensitive filesystems"
else
    XDG_CONFIG_HOME="$PWD/REPO COPY" "$installer" --dry-run >preview
    grep -Fq "Would link: $PWD/REPO COPY/ghostty" preview
    echo "OK   Distinct spellings accepted on case-sensitive filesystems"
fi

# No installation step may replace a directory needed by another step.
COPILOT_HOME="$XDG_CONFIG_HOME/ghostty" expect_overlap --dry-run
COPILOT_HOME="$XDG_CONFIG_HOME/ghostty/subdir" expect_overlap
XDG_CONFIG_HOME="$COPILOT_HOME/settings.json" expect_overlap
COPILOT_HOME="$HOME/.zshrc.local" expect_overlap
ln -s "$HOME" home-link
COPILOT_HOME="$PWD/home-link/./config path/ghostty" expect_overlap
[[ ! -e "$XDG_CONFIG_HOME" && ! -e "$COPILOT_HOME" ]]
mkdir -p "$XDG_CONFIG_HOME" elsewhere
ln -s "$PWD/elsewhere" "$XDG_CONFIG_HOME/ghostty"
COPILOT_HOME="$XDG_CONFIG_HOME/ghostty" expect_overlap
# The terminal directory is harmless now, but the middle link is scheduled
# for replacement. Exercise absolute and relative hops with a trailing path.
ln -s "config path/ghostty" "$HOME/hop"
ln -s "$HOME/hop" "$COPILOT_HOME"
expect_overlap --dry-run
expect_overlap
COPILOT_HOME="$COPILOT_HOME/subdir" expect_overlap
[[ ! -e "$REPO/ghostty/settings.json" && ! -e "$REPO/ghostty/subdir" && ! -L "$HOME/.vimrc" ]]
rm "$COPILOT_HOME" "$HOME/hop"
ln -s cycle "$HOME/cycle"
if COPILOT_HOME="$HOME/cycle" "$installer" >log 2>&1; then exit 1; fi
grep -q 'Invalid directory link' log
[[ ! -L "$HOME/.vimrc" ]]
rm "$HOME/cycle"
[[ $(readlink "$XDG_CONFIG_HOME/ghostty") == "$PWD/elsewhere" ]]
rm "$XDG_CONFIG_HOME/ghostty"
ln -s "$REPO/ghostty" "$XDG_CONFIG_HOME/ghostty"
ln -s "$XDG_CONFIG_HOME/ghostty" ghostty-link
COPILOT_HOME="$PWD/ghostty-link" expect_overlap
[[ ! -e "$REPO/ghostty/settings.json" && ! -L "$HOME/.vimrc" ]]
rm "$XDG_CONFIG_HOME/ghostty"
echo "OK   Overlapping destinations rejected before writes, including indirect paths"

# Simulate a directory getting redirected between preflight and installation.
(
    mkdir late late/home late/bin
    ln -s "$PWD/elsewhere" late/copilot
    cat > late/bin/ln <<'SH'
#!/bin/sh
if [ "$2" = "$REPO/ghostty" ]; then
    rm "$COPILOT_HOME"
    "$PWD/bin/ln" -s "$REPO/ghostty" "$COPILOT_HOME"
fi
exec "$PWD/bin/ln" "$@"
SH
    chmod +x late/bin/ln
    export HOME="$PWD/late/home" XDG_CONFIG_HOME="$PWD/late/config" COPILOT_HOME="$PWD/late/copilot"
    if PATH="$PWD/late/bin:$PATH" "$installer" >log 2>&1; then exit 1; fi
    grep -q 'Installation directory changed' log
    [[ ! -e "$REPO/ghostty/settings.json" && ! -L "$REPO/ghostty/copilot-instructions.md" ]]
)
echo "OK   Directory changes after preflight stop subsequent writes"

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

# A foreign file can appear after restoration and prevent directory cleanup.
cat > faults/rmdir <<'SH'
#!/bin/sh
touch "$1/keep"
exec "$PWD/bin/rmdir" "$@"
SH
chmod +x faults/rmdir
rc=0
PATH="$PWD/faults:$PATH" "$installer" >log 2>&1 || rc=$?
[[ $rc == 19 && $(<"$HOME/.vimrc") == original ]]
leftovers=("$HOME"/.vimrc.bak.*/keep)
[[ -f ${leftovers[0]} ]]
rm faults/rmdir "${leftovers[0]}"
rmdir "${leftovers[0]%/*}"
echo "OK   Failed rollback cleanup keeps the original error and unrelated files"

mkdir -p "$XDG_CONFIG_HOME/ghostty" "$COPILOT_HOME"
echo old > "$XDG_CONFIG_HOME/ghostty/config"
ln -s missing "$HOME/.zshrc"
ln -s "$template" "$settings"
cat > faults/cp <<'SH'
#!/bin/sh
if [ "$1" = "$REPO/copilot/settings.json" ]; then
    echo partial > "$2"
    exit 23
fi
exec "$PWD/bin/cp" "$@"
SH
chmod +x faults/cp
rm faults/ln
rc=0
PATH="$PWD/faults:$PATH" "$installer" >log 2>&1 || rc=$?
[[ $rc == 23 && $(readlink "$settings") == "$template" ]]
! compgen -G "$settings.tmp.*" >/dev/null || exit 1
[[ -f "$local_rc" && ! -L "$local_rc" ]]
cmp "$local_rc" "$local_template"
"$installer" --dry-run >preview
if grep -q 'Upgrade note' preview; then exit 1; fi
echo 'JAVA_VERSION=21' > "$local_rc"
export XDG_STATE_HOME="$HOME/custom state"
if PATH="$PWD/faults:$PATH" "$installer" >log 2>&1; then exit 1; fi
[[ ! -e "$XDG_STATE_HOME" ]]
"$installer" >log
[[ $(grep -c 'Upgrade note' log) == 1 ]]
grep -q 'Upgrade note: .*migrate-completions' log
[[ -d "$XDG_STATE_HOME/mydots/zsh-modules-notice" ]]
"$installer" >log
if grep -q 'Upgrade note' log; then exit 1; fi
[[ $(<"$local_rc") == 'JAVA_VERSION=21' && ! -L "$local_rc" ]]
unset XDG_STATE_HOME
echo 'source "$ZSH_SETTINGS/modules/java.zsh"' >> "$local_rc"
"$installer" --dry-run >preview
if grep -q 'Upgrade note' preview; then exit 1; fi
echo "OK   Only successful installs remember the upgrade notice for legacy local files"
echo "OK   Zsh local template copied once and edits preserved on reinstall"
[[ ! -L "$settings" ]]
cmp "$settings" "$template"
echo local > "$settings"
"$installer" >log
[[ $(<"$settings") == local ]]
echo "OK   Copilot copy failure, legacy link conversion and local edits"

rm "$settings" "$local_rc"
ln -s "../../repo copy/copilot/settings.json" "$settings"
ln -s "$PWD/repo-link/zsh/.zshrc.local.example" "$local_rc"
"$installer" --dry-run > preview
grep -Fq "Would copy: $template -> $settings" preview
grep -Fq "Would copy: $local_template -> $local_rc" preview
[[ -L "$settings" && -L "$local_rc" ]]
"$installer" >log
[[ ! -L "$settings" && ! -L "$local_rc" ]]
cmp "$settings" "$template"
cmp "$local_rc" "$local_template"
rm "$settings" "$local_rc"
echo personal > "$HOME/custom.zsh"
ln -s custom.zsh "$local_rc"
ln -s missing "$settings"
"$installer" >log
[[ $(readlink "$local_rc") == custom.zsh && $(readlink "$settings") == missing ]]
echo "OK   Relative and indirect template links converted, unrelated links preserved"

# A second writer wins the last instant before publication. Cover both a
# fresh destination and an old symlink that the installer has set aside.
rm "$settings" "$local_rc" faults/cp
ln -s "$template" "$settings"
cat > faults/link <<'SH'
#!/bin/sh
echo concurrent > "$2"
exec "$PWD/bin/link" "$@"
SH
chmod +x faults/link
PATH="$PWD/faults:$PATH" "$installer" >log
[[ $(<"$local_rc") == concurrent && $(<"$settings") == concurrent ]]
grep -Fq "Exists, not overwritten: $local_rc" log
grep -Fq "Exists, not overwritten: $settings" log
! compgen -G "$local_rc.tmp.*" >/dev/null || exit 1
! compgen -G "$settings.tmp.*" >/dev/null || exit 1
echo "OK   Atomic publication preserves concurrent creations for both templates"

# A publication failure must restore even a relative template link.
rm "$settings"
ln -s "../../repo copy/copilot/settings.json" "$settings"
printf '#!/bin/sh\nexit 14\n' > faults/link
if PATH="$PWD/faults:$PATH" "$installer" >log 2>&1; then exit 1; fi
[[ $(readlink "$settings") == "../../repo copy/copilot/settings.json" && "$settings" -ef "$template" ]]
! compgen -G "$settings.tmp.*" >/dev/null || exit 1
rm faults/link

# Simulate a local edit after the link check but before mv takes ownership.
cat > faults/mv <<'SH'
#!/bin/sh
if [ "$1" = "$COPILOT_HOME/settings.json" ]; then
    rm "$1"
    if [ -n "$RACE_ON_RESTORE" ]; then
        ln -s changed-target "$1"
    else
        echo changed > "$1"
    fi
elif [ "$1" = -n ] && [ -n "$RACE_ON_RESTORE" ]; then
    # Occupy the destination after the cleanup trap's check, before mv -n.
    echo concurrent > "$3"
fi
exec "$PWD/bin/mv" "$@"
SH
chmod +x faults/mv
if PATH="$PWD/faults:$PATH" "$installer" >log 2>&1; then exit 1; fi
[[ ! -L "$settings" && $(<"$settings") == changed ]]
! compgen -G "$settings.tmp.*" >/dev/null || exit 1
echo "OK   Failed template conversion restores the link or a concurrent edit"

# mv -n can succeed without moving anything. Verify both surviving entries
# and the exact recovery path reported to the user.
rm "$settings"
ln -s "$template" "$settings"
if RACE_ON_RESTORE=1 PATH="$PWD/faults:$PATH" "$installer" >log 2>&1; then exit 1; fi
grep -Fq "Unexpected replacement at $settings" log
retained=("$settings".tmp.*/previous)
[[ ${#retained[@]} == 1 && $(readlink "${retained[0]}") == changed-target ]]
[[ ! -L "$settings" && $(<"$settings") == concurrent ]]
grep -Fq "Backup retained at ${retained[0]}" log
echo "OK   Occupied rollback destination preserves the replacement and reports the backup"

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
