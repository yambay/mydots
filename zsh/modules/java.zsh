# Select a versioned Homebrew OpenJDK if installed.
[[ -n ${HOMEBREW_PREFIX:-} && -n ${JAVA_VERSION:-} ]] || return 0
if [[ -d $HOMEBREW_PREFIX/opt/openjdk@$JAVA_VERSION/bin ]]; then
    path=("$HOMEBREW_PREFIX/opt/openjdk@$JAVA_VERSION/bin" $path)
fi
