# Installation

## Prerequisites

The installer uses Bash. Install Git to clone the repository and use the Zsh prompt
and aliases. Install Zsh to use the shell configuration. Full Vim is recommended.

On Ubuntu, install the tools and the optional autosuggestions plugin together.

```sh
sudo apt install zsh vim git zsh-autosuggestions
```

On macOS, Zsh is usually the login shell. If you use [Homebrew](https://brew.sh),
you can install [zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions)
with `brew install zsh-autosuggestions`. Zsh loads the plugin when available.

Ghostty, GitHub Copilot CLI and the tools listed under [completions](completions.md)
are optional. The installer sets up their configuration without installing them.

## Install and start Zsh

Clone over SSH, then preview the planned changes. Skip the clone if you already
have a checkout.

```sh
git clone git@github.com:yambay/mydots.git ~/mydots
~/mydots/install.sh --dry-run
```

Run `~/mydots/install.sh` to apply the changes. You can run it again to install
missing files or repair links. Correct links and local edits stay in place.

If your login shell is Bash, as on a typical Ubuntu installation, run
`chsh -s "$(command -v zsh)"`, then log out and back in. To try the setup in
the current terminal, run `zsh`.

## Installed files

Paths below use the defaults. Set `XDG_CONFIG_HOME` to change the configuration
root (normally `~/.config`) or `COPILOT_HOME` to change the Copilot directory
(normally `~/.copilot`) before running the installer.

| Destination | Installation | Source |
| --- | --- | --- |
| `~/.vimrc` | Link | [Vim settings](../.vimrc) |
| `~/.zshenv` | Link | [Shell environment](../zsh/.zshenv) |
| `~/.zshrc` | Link | [Interactive shell](../zsh/.zshrc) |
| `~/.zshrc.local` | Copy once | [Local template](../zsh/.zshrc.local.example) |
| `~/.config/ghostty` | Directory link | [Ghostty directory](../ghostty/) |
| `~/.copilot/copilot-instructions.md` | Link | [Copilot instructions](../copilot/copilot-instructions.md) |
| `~/.copilot/settings.json` | Copy once | [Copilot settings](../copilot/settings.json) |

Keep the checkout in place. Edits through the links change files in the repository.
See [configuration](configuration.md) for settings that belong on one machine.

## Checks before installation

Both a preview and a real installation check the entire set of sources and
destinations before writing anything. The installer stops if a source is missing
or unreadable, a destination matches or contains a source, or one target would
contain another.

For example, setting `XDG_CONFIG_HOME` to the repository root would make the
Ghostty link point to itself. Keep `COPILOT_HOME` outside
`$XDG_CONFIG_HOME/ghostty` because that directory becomes a link into the checkout.

## Backups and recovery

Before replacing a file, directory or symlink, the installer moves it into a
unique directory beside the destination and prints the backup path, for example
`~/.zshrc.bak.A1b2C3d4/.zshrc`.

If linking fails, the installer restores that item. Earlier successful steps
remain in place. If another process has occupied the destination, the installer
keeps the backup and reports its location. Compare the two versions before
restoring anything manually.

## Local copies

The installer copies a template only when the destination is missing. It also
converts a symlink to its own template into a local copy, including relative
and indirect links. It preserves edited files, symlinks to other regular files
and dangling links. A directory or special file at either copy destination,
even through a symlink, stops installation during the initial checks.

Each copy is staged beside the destination and published with a hard link, so
the filesystem must support hard links. A file created by another process wins.
During conversion, the original symlink stays in place until the copy is ready.
If publication fails, the installer restores the link or reports the backup
path if the destination is occupied.
