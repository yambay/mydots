# mydots

Personal dotfiles for zsh, vim, Ghostty and GitHub Copilot CLI. Works on macOS and Ubuntu.

## Requirements

- Required: `zsh` and `git` (the prompt and the Git aliases use it).
- Recommended: the full `vim` (on Ubuntu not just `vim-tiny`).
  The installer always links `~/.vimrc`. If `vim` is unavailable, Zsh sets `EDITOR` to `vi`.
  A guard in `.vimrc` lets Vim builds without `+eval` skip the settings.
- Optional:
  - [Homebrew](https://brew.sh) (macOS or Linuxbrew): detected via `brew`; sets up `PATH`, completions and the `b*` aliases.
  - [zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions)
    (`brew install zsh-autosuggestions` or `sudo apt install zsh-autosuggestions`).
    It is loaded automatically if found, and Shift+Tab accepts a suggestion.
  - Tools whose completions are generated: kubectl, rustup, kind, crc, oc, podman, ng, colima.

Ubuntu:

```sh
sudo apt install zsh vim git zsh-autosuggestions
```

## Installation

```sh
git clone git@github.com:yambay/mydots.git ~/mydots
~/mydots/install.sh --dry-run  # optional preview, makes no changes
~/mydots/install.sh
chsh -s "$(command -v zsh)"   # Ubuntu starts bash by default; log out and in afterwards
```

The installer (including `--dry-run`) stops before making changes if a source is missing or unreadable, if a destination matches or contains a source, or if one installation target would contain another. For example, keep `COPILOT_HOME` outside `$XDG_CONFIG_HOME/ghostty`, which becomes a link into this repository.

The installer links `~/.vimrc`, `~/.zshenv`, `~/.zshrc` and `~/.copilot/copilot-instructions.md` (or the same file in `$COPILOT_HOME`) to this repository. Running it again leaves correct links in place.

Before replacing a file, directory or symlink, the installer moves it into a unique backup directory beside the destination, for example `~/.zshrc.bak.A1b2C3d4/.zshrc`. It prints the backup path. If linking fails, it restores that item. If another process has occupied the destination, the backup is kept for manual recovery. Earlier successful steps remain in place.

Copilot CLI settings stay local. The installer copies `copilot/settings.json` to `$COPILOT_HOME/settings.json` (default `~/.copilot/settings.json`) if the destination is missing. For both this file and `~/.zshrc.local`, any symlink resolving to its own template is replaced with a local copy, including relative links. The old link stays in place until the copy is ready. Local edits, links to other regular files and dangling links are preserved.

If either copy destination is a directory or a special file, even through a symlink, the installer stops before making any changes. The same check runs in `--dry-run` mode.

The installer stages each copy beside its destination and publishes it with a hard link. This requires hard-link support on that filesystem. A file created by another process wins. If publication fails during conversion of a template symlink, the installer restores the link or reports the retained backup path when the destination is occupied.

The installer links `~/.config/ghostty` (or `$XDG_CONFIG_HOME/ghostty`) to this repository’s `ghostty/` directory. Setting `XDG_CONFIG_HOME` to the repository root would make the link point to itself.

On macOS, settings in `~/Library/Application Support/com.mitchellh.ghostty/` can override the [shared configuration](https://ghostty.org/docs/config#file-location).

## Structure

| File | Purpose |
|------|---------|
| `install.sh` | Parse options, run preflight and install each dotfile in order |
| `install/preflight.bash` | Check required files, resolve destination paths and reject collisions |
| `install/operations.bash` | Create directories, link files, copy templates and restore backups on failure |
| `ghostty/config.ghostty` | Ghostty terminal settings and split keybindings |
| `.vimrc` | Vim configuration |
| `zsh/.zshenv` | XDG base directory variables (all shells) |
| `zsh/.zshrc` | Entry point, environment, history |
| `zsh/.zshrc.local.example` | Template for per-machine settings |
| `zsh/modules/java.zsh` | Select a Homebrew OpenJDK version |
| `zsh/modules/colima.zsh` | Configure Docker and Testcontainers for Colima |
| `zsh/aliases.zsh` | Aliases (macOS/Ubuntu specific ones are set per OS) |
| `zsh/completion.zsh` | Set up completion paths, initialize `compinit`, load overrides and configure keybindings |
| `zsh/completions/generate.zsh` | List supported completions, generate missing scripts and handle `update-completions` |
| `zsh/completions/migrate.zsh` | Move selected legacy scripts into the cache, loaded on the first call to `migrate-completions` |
| `zsh/vcs_info.zsh` | Prompt with Git status (`*` modified, `+` staged, `?` untracked; `vcs-status-toggle` switches the checks off in large repos) |
| `copilot/copilot-instructions.md` | Personal custom instructions for GitHub Copilot CLI (all repositories) |
| `copilot/settings.json` | Initial user settings for GitHub Copilot CLI (copied, not linked) |

## Local settings

Zsh loads `~/.zshrc.local` after aliases and before completions and the prompt, so the completion generators can find tools added to `PATH` locally. If the file is missing, `install.sh` copies [the template](zsh/.zshrc.local.example) with all modules disabled.

### Upgrading from automatic Java and Colima setup

**After `git pull`, new shells stop selecting Java 25 and Colima automatically.** The linked `~/.zshrc` changes immediately. Running `install.sh` again leaves an existing `~/.zshrc.local` untouched, including files that predate the template.

If `~/.zshrc` already points here and the local file is missing or lacks a `modules/` reference, the installer shows a reminder. A successful installation records it once using an empty directory at `$XDG_STATE_HOME/mydots/zsh-modules-notice` (default `~/.local/state/mydots/zsh-modules-notice`). A dry run leaves that state unchanged.

To keep both settings, add the following lines once to `~/.zshrc.local` (create it if missing, or uncomment the matching lines in the installed copy). Open a new terminal tab to apply the changes.

```zsh
JAVA_VERSION=25

source "$ZSH_SETTINGS/modules/java.zsh"
source "$ZSH_SETTINGS/modules/colima.zsh"
```

- The Java module prepends the selected Homebrew `openjdk@<version>/bin` to `PATH` if installed.
- The Colima module requires the `colima` command and leaves existing `DOCKER_HOST` or `DOCKER_CONTEXT` selections alone. It defaults `TESTCONTAINERS_DOCKER_SOCKET_OVERRIDE` to `/var/run/docker.sock` when it selects Colima.

The module locates `<profile>/docker.sock` using [Colima 0.10.3's directory order](https://github.com/abiosoft/colima/blob/v0.10.3/config/files.go#L46-L91). It checks for an existing `$COLIMA_HOME`, then an existing `~/.colima`, then uses `$XDG_CONFIG_HOME/colima`. The socket can appear after shell startup. If Colima uses an existing `~/.config/colima` despite a custom XDG path, put `export COLIMA_HOME="$HOME/.config/colima"` before sourcing the module.

To select a profile, add `export COLIMA_PROFILE=work` before sourcing the module. Both `work` and `colima-work` select `work/docker.sock`. An unset or empty value, `default` and `colima` all select `default/docker.sock`.

Installers that append to `~/.zshrc` (nvm, sdkman, ...) write through the symlink into this repository. Move those lines into `~/.zshrc.local`.

## Completions

At startup, zsh generates missing completions for installed tools (kubectl, rustup, cargo, kind, crc, oc, podman, ng, colima) in `$XDG_CACHE_HOME/zsh/completions` (default `~/.cache/zsh/completions`). Package-provided completions take precedence over cached files. To refresh the cache after a tool update, run:

```zsh
update-completions
```

Startup is silent. Each newly generated script must pass `zsh -fn` before it replaces the cached file. The shell saves the Zsh path before loading `~/.zshrc.local`, while generators use your local `PATH`. If a generator fails or produces empty or syntactically invalid output, zsh keeps the previous file. If there is no nonempty cached file, zsh writes a marker such as `.failed-_kind` to avoid retrying on every startup.

`update-completions` retries failed generators, shows diagnostics and continues with the other tools. It returns a nonzero status if any generator fails. Each successful update replaces the cached file atomically, clears its failure marker and takes effect on the next Tab press in the current shell.

### Migrating old generated completions

Personal completions in `$XDG_CONFIG_HOME/zsh/completions` (default `~/.config/zsh/completions`) take priority over the cache. Startup and `update-completions` leave this directory untouched.

If an older installation generated scripts here, select only the files you want to move into the cache. Future refreshes can replace the migrated copies. Keep handwritten files in the personal directory.

```zsh
migrate-completions _kind _kubectl
```

The command accepts one or more of `_kubectl`, `_rustup`, `_cargo`, `_kind`, `_crc`, `_oc`, `_podman`, `_ng` and `_colima`.

Migration works with a symlinked home directory or XDG configuration root. If `zsh/`, `zsh/completions/` or the selected file is a symlink below that root, the command reports the skipped path and leaves the target untouched.

Empty legacy files do not block package or cached completions. Only explicit migration removes these placeholders. For nonempty files, migration verifies that the cached copy is byte-for-byte identical before removing the original. If the contents differ, both files stay in place and the personal completion takes precedence. Failed copies, symlinks and unrelated files stay in place.

## Shell history

Zsh stores history in `$XDG_STATE_HOME/zsh/history` (default `~/.local/state/zsh/history`). It moves the old `~/.cache/.zsh_history` only when it is a regular file and the destination is missing. Symlinks at either end, including dangling links, prevent migration.

## Platform notes

- Wherever Homebrew is installed (macOS, Linuxbrew): `brew shellenv`, Homebrew aliases (`b`, `bud`, `bug`, `bo`) and completion paths.
- macOS: BSD `ls` colors and `ps` options.
- Ubuntu: apt aliases (`aud`, `aug`, `aul`, `aar`, `ai`, `asr`), GNU `ls` colors.

## Tests

Run the same checks as GitHub Actions from the repository root:

```sh
./tests/run
```

The tests require Bash, Zsh, Git and Python 3. They also run ShellCheck and headless Vim checks when those programs are installed. GitHub Actions runs the suite on Ubuntu and macOS.

Each suite uses a temporary home directory and a copy of the dotfiles. The tests cover installation and rollback, completion migration and refresh, shell startup, aliases and Git prompt markers. Stub commands simulate missing tools and failures. The runner removes the temporary directories on exit.

See [refactoring checks](tests/README.md) for module coverage and instructions for measuring Zsh startup with an empty or populated cache.
