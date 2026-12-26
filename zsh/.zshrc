# Sources:
# 0. https://thevaluable.dev/zsh-install-configure-mouseless
# 1. https://ianyepan.github.io/posts/moving-away-from-ohmyzsh/
# 2. https://dev.to/rossijonas/how-to-set-up-history-based-autocompletion-in-zsh-k7o

ZSH_SETTINGS=${${(%):-%x}:A:h}	# directory of this file (symlinks resolved)

# No duplicate entries in PATH/fpath when this file is sourced again
typeset -U path fpath

# Homebrew: PATH, MANPATH, fpath (completions) and HOMEBREW_* variables.
# Set up here and not in .zshenv, because path_helper reorders PATH after that on macOS.
for brew in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
    [[ -x $brew ]] && { eval "$($brew shellenv)"; break }
done
unset brew

# User binaries (~/.profile is not read by zsh)
[[ -d $HOME/.local/bin ]] && path=($HOME/.local/bin $path)

# Brew config
export HOMEBREW_NO_ENV_HINTS=1

if (( $+commands[vim] )); then
    export EDITOR="vim"
else
    export EDITOR="vi"  # only vim-tiny/vi installed
fi
export VISUAL="$EDITOR"

# Turn off all beeps
unsetopt BEEP
unsetopt LIST_BEEP

# Use emacs keybindings even if our EDITOR is set to vi
bindkey -e

# Bindings for "pos1/home", "end" and "delete": common sequences plus the terminfo ones
# (tmux/screen send different sequences than most terminals)
for key in '^[[H' '^[[1~' "${terminfo[khome]}"; do [[ -n $key ]] && bindkey "$key" beginning-of-line; done
for key in '^[[F' '^[[4~' "${terminfo[kend]}"; do [[ -n $key ]] && bindkey "$key" end-of-line; done
for key in '^[[3~' "${terminfo[kdch1]}"; do [[ -n $key ]] && bindkey "$key" delete-char; done

# History
HISTSIZE=10000
SAVEHIST=10000
HISTFILE="${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history"
mkdir -p "${HISTFILE:h}"
# Preserve links at both ends. Moving a relative link changes its target.
if [[ ! -e $HISTFILE && ! -L $HISTFILE &&
      -f ~/.cache/.zsh_history && ! -L ~/.cache/.zsh_history ]]; then
    mv -n ~/.cache/.zsh_history "$HISTFILE"
fi
setopt sharehistory           # implies incremental append, shared between sessions
setopt extended_history       # store timestamps and durations
setopt hist_ignore_all_dups   # drop older duplicate entries
setopt hist_find_no_dups      # skip duplicates when searching
setopt hist_ignore_space      # do not store commands starting with a space
setopt hist_verify            # show history expansion (!!) before executing

source "$ZSH_SETTINGS/aliases.zsh"

# Pin the syntax checker before local PATH changes, including on re-source.
# With zsh -c, argv[0] can name an unrelated program. Accept only Zsh names.
if [[ -z ${_mydots_zsh:-} ]]; then
    for candidate in "$ZSH_ARGZERO" "${commands[zsh]:-}" "${SHELL:-}"; do
        [[ $candidate == /* && -f $candidate && -x $candidate ]] || continue
        [[ ${candidate:t} == (zsh|zsh-static|zsh-$ZSH_VERSION|zsh$ZSH_VERSION) ]] || continue
        _mydots_zsh=$candidate
        break
    done
    unset candidate
fi

# Load local tools before generating their completions.
if [[ -f ~/.zshrc.local && -r ~/.zshrc.local ]]; then
    source ~/.zshrc.local
fi

source "$ZSH_SETTINGS/completion.zsh"
source "$ZSH_SETTINGS/vcs_info.zsh"
