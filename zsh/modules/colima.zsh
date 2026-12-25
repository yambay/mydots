(( $+commands[colima] )) || return 0
[[ -z ${DOCKER_HOST:-} && -z ${DOCKER_CONTEXT:-} ]] || return 0

# Follow Colima's config directory selection even before the socket exists.
() {
    local dir
    if [[ -d ${COLIMA_HOME:-} ]]; then
        dir=$COLIMA_HOME
    elif [[ -d $HOME/.colima || ( -z ${XDG_CONFIG_HOME:-} && $OSTYPE == darwin* ) ]]; then
        dir=$HOME/.colima
    else
        dir=${XDG_CONFIG_HOME:-$HOME/.config}/colima
    fi
    export DOCKER_HOST="unix://${dir%/}/default/docker.sock"
}
if [[ -z ${TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE:-} ]]; then
    export TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock
fi
