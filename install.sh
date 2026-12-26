#!/usr/bin/env bash
# Links the dotfiles from this repository into $HOME.
set -euo pipefail

dry_run=false
case "${1:-}" in
    --dry-run) dry_run=true; shift ;;
    -h|--help) echo "Usage: $0 [--dry-run]"; exit 0 ;;
esac
if (( $# )); then
    echo "Usage: $0 [--dry-run]" >&2
    exit 2
fi

DOTS_DIR="$(CDPATH='' cd -P "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
COPILOT_DIR="${COPILOT_HOME:-$HOME/.copilot}"

# shellcheck source=install/preflight.bash
source "$DOTS_DIR/install/preflight.bash"
preflight
# shellcheck source=install/operations.bash
source "$DOTS_DIR/install/operations.bash"

# Check the old installation before copy_once adds the commented module examples.
state_home=${XDG_STATE_HOME:-"$HOME/.local/state"}
[[ $state_home == /* ]] || state_home="$HOME/.local/state"
notice_dir="$state_home/mydots/zsh-modules-notice"
show_upgrade=false
if [[ ! -d "$notice_dir" && "$HOME/.zshrc" -ef "$DOTS_DIR/zsh/.zshrc" ]] &&
   { [[ ! -r "$HOME/.zshrc.local" ]] || ! grep -Fq 'modules/' "$HOME/.zshrc.local"; }; then
    show_upgrade=true
    echo "Upgrade note: Enable Java 25 and Colima in ~/.zshrc.local if needed. Use migrate-completions for old generated scripts."
fi

install_link "$DOTS_DIR/.vimrc" "$HOME/.vimrc"
install_link "$DOTS_DIR/zsh/.zshenv" "$HOME/.zshenv"
install_link "$DOTS_DIR/zsh/.zshrc" "$HOME/.zshrc"
copy_once "$DOTS_DIR/zsh/.zshrc.local.example" "$HOME/.zshrc.local"

ensure_dir "$CONFIG_HOME" "$config_dir"
install_link "$DOTS_DIR/ghostty" "$CONFIG_HOME/ghostty"

ensure_dir "$COPILOT_DIR" "$copilot_dir"
install_link "$DOTS_DIR/copilot/copilot-instructions.md" "$COPILOT_DIR/copilot-instructions.md"
copy_once "$DOTS_DIR/copilot/settings.json" "$COPILOT_DIR/settings.json"

# Record the notice only after a successful install. Never overwrite a state file.
if "$show_upgrade" && ! "$dry_run" && ! mkdir -p "$notice_dir"; then
    echo "Could not save upgrade notice state. The reminder may appear again." >&2
fi

if ! command -v zsh >/dev/null 2>&1; then
    echo "Note: zsh is not installed (Ubuntu: sudo apt install zsh vim git)."
elif [[ "$(basename "${SHELL:-}")" != "zsh" ]]; then
    echo "Note: your login shell is not zsh. Switch with: chsh -s \"$(command -v zsh)\""
fi
