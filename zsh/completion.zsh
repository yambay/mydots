# Settings for autocompletion

COMPLETIONS_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/zsh/completions"
GENERATED_COMPLETIONS_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/completions"
ZCOMPDUMP="${XDG_CACHE_HOME:-$HOME/.cache}/.zcompdump"
# Only explicit migration may change files in the personal directory.
fpath=($fpath "$GENERATED_COMPLETIONS_DIR")
if [[ -d $COMPLETIONS_DIR ]]; then fpath=("$COMPLETIONS_DIR" $fpath); fi

# Resolve the source file now, even when sourced outside .zshrc.
typeset -g _mydots_completion_dir="${${(%):-%x}:A:h}/completions"

migrate-completions() {
    if (( ! $+functions[_migrate_completions] )); then
        source "$_mydots_completion_dir/migrate.zsh" || return 1
    fi
    _migrate_completions "$@"
}

_load_completion_overrides() {
    # compinit stops at the first filename even if it is empty. Pin the
    # autoload to the first usable provider without modifying personal files.
    local empty func
    local -a scripts
    for empty in "$COMPLETIONS_DIR"/_*(N.L0); do
        func=${empty:t}
        (( ${_mydots_completions[(Ie)$func]} )) || continue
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

source "$_mydots_completion_dir/generate.zsh" || return 1

autoload -Uz compinit
_init_completions() {
    if [[ $1 == cached ]]; then
        compinit -C -d "$ZCOMPDUMP" || return 1
    else
        # compinit can trust a stale dump if the file count has not changed.
        rm -f "$ZCOMPDUMP" || return 1
        compinit -d "$ZCOMPDUMP" || return 1
    fi
    _load_completion_overrides
}

# Check once a day and after generation. Only update-completions reports failures.
() {
    local _completions_generated=0
    mkdir -p "${ZCOMPDUMP:h}"
    _gen_all_completions 2>/dev/null || true
    local -a stale=( "$ZCOMPDUMP"(N.mh+24) )
    if (( _completions_generated || $#stale )) || [[ ! -f $ZCOMPDUMP ]]; then
        _init_completions rebuild
    else
        _init_completions cached
    fi
}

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
