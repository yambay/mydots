# Configuration

## Per-machine settings

Edit `~/.zshrc.local` for aliases, tool paths and modules specific to this machine.
The [installer](installation.md) copies a [commented template](../zsh/.zshrc.local.example)
if the file is missing. All modules start disabled. Open a new Zsh session after
editing the file.

Zsh loads the local file after shared aliases and before completions and the
prompt. This lets you override aliases and add tools to `PATH` before their
completions are generated. For example, to jump to a projects directory, add

```zsh
export PROJECTS_HOME="$HOME/projects"
alias projects='cd "$PROJECTS_HOME"'
```

Installers such as NVM and SDKMAN may append lines to `~/.zshrc`. That file
links into the repository. Move machine-specific lines to `~/.zshrc.local`.

## Java

To select a Homebrew OpenJDK, set the version before loading the module.

```zsh
JAVA_VERSION=25
source "$ZSH_SETTINGS/modules/java.zsh"
```

The module prepends `$HOMEBREW_PREFIX/opt/openjdk@25/bin` to `PATH` if that
directory exists. Change `25` to another installed version. The module leaves
`JAVA_HOME` unchanged.

## Colima

To use Colima for Docker and Testcontainers, add this line to the local file.

```zsh
source "$ZSH_SETTINGS/modules/colima.zsh"
```

The module requires the `colima` command. It leaves the environment alone if
`DOCKER_HOST` or `DOCKER_CONTEXT` is already set to a nonempty value. Otherwise,
it points `DOCKER_HOST` at the profile's socket and defaults
`TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE` to `/var/run/docker.sock`. You can start
Colima later.

The module looks for `<profile>/docker.sock` using
[Colima 0.10.3's directory order](https://github.com/abiosoft/colima/blob/v0.10.3/config/files.go#L46-L91).
It uses an existing `$COLIMA_HOME` first, then an existing `~/.colima`, then
`$XDG_CONFIG_HOME/colima`.

Set overrides **before** sourcing the module.

- If Colima still uses `~/.config/colima` with a custom XDG path, set
  `export COLIMA_HOME="$HOME/.config/colima"`.
- To use a work profile, set `export COLIMA_PROFILE=work`. Both `work` and
  `colima-work` select `work/docker.sock`. An unset or empty value, `default`
  and `colima` all select `default/docker.sock`.

## Shell shortcuts and prompt

- `gst` shows Git status, `gd` shows the diff and `gl` shows the log.
  See [all aliases](../zsh/aliases.zsh).
- The Git prompt marks unstaged changes with `*`, staged changes with `+`
  and untracked files with `?`. Run `vcs-status-toggle` to switch those checks
  off or back on for the current shell in a large repository.
- Press **Shift+Tab** to accept a suggestion when
  [zsh-autosuggestions](installation.md#prerequisites) is installed.
- Zsh uses `brew shellenv` for Homebrew paths and completions on macOS and
  Linux. Homebrew aliases include `b`, `bud`, `bug` and `bo`.
- Ubuntu adds apt aliases (`aud`, `aug`, `aul`, `aar`, `ai`, `asr`). The shell
  selects GNU or BSD `ls` colors and uses platform-specific `ps` options.

## Vim and Ghostty

Zsh sets `EDITOR` and `VISUAL` to `vim` when available and falls back to `vi`.
The installer always links `~/.vimrc`. Vim builds without `+eval`, including
some minimal Ubuntu builds, skip these settings.

In Ghostty, use **Ctrl+Alt+H/J/K/L** to move between splits. Add **Shift** to
resize them or press **Ctrl+Alt+=** to equalize them. On macOS, settings in
`~/Library/Application Support/com.mitchellh.ghostty/` can override the
[shared configuration](https://ghostty.org/docs/config#file-location).
