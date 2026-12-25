(( $+commands[colima] )) || return 0
[[ -z ${DOCKER_HOST:-} && -z ${DOCKER_CONTEXT:-} ]] || return 0

# Follow Colima's config directory selection even before the socket exists.
() {
    local dir profile=${COLIMA_PROFILE:-default}
    if [[ -d ${COLIMA_HOME:-} ]]; then
        dir=$COLIMA_HOME
    elif [[ -d $HOME/.colima || ( -z ${XDG_CONFIG_HOME:-} && $OSTYPE == darwin* ) ]]; then
        dir=$HOME/.colima
    else
        dir=${XDG_CONFIG_HOME:-$HOME/.config}/colima
    fi
    # Match Colima's ProfileFromName short name for the socket directory.
    case $profile in
        colima) profile=default ;;
        colima-*) profile=${profile#colima-} ;;
    esac
    export DOCKER_HOST="unix://${dir%/}/$profile/docker.sock"
}
if [[ -z ${TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE:-} ]]; then
    export TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE=/var/run/docker.sock
fi
