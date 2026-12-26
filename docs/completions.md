# Zsh completions

Zsh generates missing completions at startup for installed tools. After a tool
update, run the following command in your current Zsh session.

```zsh
update-completions
```

Successful updates take effect on the next **Tab** press. The command retries
previous failures, reports diagnostics and continues with the remaining tools.
It returns a nonzero status if any generator fails.

## Where completions come from

Zsh looks for a usable completion in this order.

1. Personal scripts in `$XDG_CONFIG_HOME/zsh/completions`
   (default `~/.config/zsh/completions`).
2. Scripts provided by packages on `fpath`.
3. Generated scripts in `$XDG_CACHE_HOME/zsh/completions`
   (default `~/.cache/zsh/completions`).

Startup and `update-completions` leave the personal directory untouched. If a
refresh appears to have no effect, check for a higher-priority script. See
[migrating old generated completions](migration.md#old-generated-completions)
before moving anything.

## Missing or broken completions

The generators support kubectl, rustup, cargo, kind, crc, oc, podman, ng and
colima. Rustup generates the scripts for both rustup and cargo. If the tool is
missing from `PATH`, add its directory in [local settings](configuration.md#per-machine-settings)
and open a new Zsh session.

Startup runs generators silently. Each new script must be nonempty and pass
`zsh -fn` before it replaces a cached file. Zsh saves the syntax checker's path
before loading `~/.zshrc.local`, while the generators use the updated `PATH`.

If generation fails, the previous working script stays in place. If there was
no usable cache, a marker such as `.failed-_kind` prevents a retry at every
startup. Run `update-completions` to see the error and retry. A successful
refresh replaces the cached file atomically and clears the failure marker.
