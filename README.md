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

The installer (including `--dry-run`) stops before making changes if a source is missing or unreadable, or if a destination matches or contains a source.

The installer links `~/.vimrc`, `~/.zshenv`, `~/.zshrc` and `~/.copilot/copilot-instructions.md` (or the same file in `$COPILOT_HOME`) to this repository. Running it again leaves correct links in place.

Before replacing a file, directory or symlink, the installer moves it into a unique backup directory beside the destination, for example `~/.zshrc.bak.A1b2C3d4/.zshrc`. It prints the backup path. If linking fails, it restores that item. If another process has occupied the destination, the backup is kept for manual recovery. Earlier successful steps remain in place.

Copilot CLI settings stay local. The installer copies `copilot/settings.json` to `$COPILOT_HOME/settings.json` (default `~/.copilot/settings.json`) only if the destination is missing or is an old symlink to the template. The old link stays in place until the copy is ready.

The installer links `~/.config/ghostty` (or `$XDG_CONFIG_HOME/ghostty`) to this repository’s `ghostty/` directory. Setting `XDG_CONFIG_HOME` to the repository root would make the link point to itself.

On macOS, settings in `~/Library/Application Support/com.mitchellh.ghostty/` can override the [shared configuration](https://ghostty.org/docs/config#file-location).

## Structure

| File | Purpose |
|------|---------|
| `ghostty/config.ghostty` | Ghostty terminal settings and split keybindings |
| `.vimrc` | Vim configuration |
| `zsh/.zshenv` | XDG base directory variables (all shells) |
| `zsh/.zshrc` | Entry point, environment, history |
| `zsh/aliases.zsh` | Aliases (macOS/Ubuntu specific ones are set per OS) |
| `zsh/completion.zsh` | Completion settings and generated completions |
| `zsh/vcs_info.zsh` | Prompt with Git status (`*` modified, `+` staged, `?` untracked; `vcs-status-toggle` switches the checks off in large repos) |
| `copilot/copilot-instructions.md` | Personal custom instructions for GitHub Copilot CLI (all repositories) |
| `copilot/settings.json` | Initial user settings for GitHub Copilot CLI (copied, not linked) |

## Local settings

Machine-specific settings go into `~/.zshrc.local` (not versioned, sourced at the end of `.zshrc`). Installers that append to `~/.zshrc` (nvm, sdkman, `ng` autocompletion, ...) write through the symlink into this repository; move such lines into `~/.zshrc.local`.

## Completions

At startup, zsh generates missing completions for installed tools (kubectl, rustup, cargo, kind, crc, oc, podman, ng, colima) in `$XDG_CACHE_HOME/zsh/completions` (default `~/.cache/zsh/completions`). Package-provided completions take precedence over cached files. To refresh the cache after a tool update, run:

```zsh
update-completions
```

Startup is silent. If a generator fails or produces empty output, zsh keeps the previous file. If there is no nonempty cached file, zsh writes a marker such as `.failed-_kind` to avoid retrying on every startup.

`update-completions` retries failed generators, shows diagnostics and continues with the other tools. It returns a nonzero status if any generator fails. Each successful update replaces the cached file atomically, clears its failure marker and takes effect on the next Tab press in the current shell.

### Automatic migration

On startup, zsh moves the regular files `_kubectl`, `_rustup`, `_cargo`, `_kind`, `_crc`, `_oc`, `_podman`, `_ng` and `_colima` from `$XDG_CONFIG_HOME/zsh/completions` (default `~/.config/zsh/completions`) into the cache, even if the tools are no longer installed.

If the old completions directory is a symlink, zsh skips migration and keeps using its contents ahead of the cache.

For a regular directory, a nonempty cached file wins over an older copy. Empty old files are discarded. If copying fails, the original stays available for the next attempt. Symlinks and unrelated files are left in place. The old directory is removed only when empty.

## Platform notes

- Wherever Homebrew is installed (macOS, Linuxbrew): `brew shellenv`, Homebrew aliases (`b`, `bud`, `bug`, `bo`), completion paths and the Java path.
- macOS: BSD `ls` colors and `ps` options.
- Ubuntu: apt aliases (`aud`, `aug`, `aul`, `aar`, `ai`, `asr`), GNU `ls` colors.
- Zsh configures Java and Colima only when they are installed.

## Tests

Run the same checks as GitHub Actions from the repository root:

```sh
./tests/run
```

The tests require Bash, Zsh, Git and Python 3. They also run ShellCheck and headless Vim checks when those programs are installed. GitHub Actions runs the suite on Ubuntu and macOS.

Each suite uses a temporary home directory and a copy of the dotfiles. The tests cover installation and rollback, completion migration and refresh, shell startup, aliases and Git prompt markers. Stub commands simulate missing tools and failures. The runner removes the temporary directories on exit.
