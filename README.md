# mydots

Personal dotfiles for Zsh, Vim, Ghostty and GitHub Copilot CLI on macOS and Ubuntu.
Share one setup across machines and keep local settings in `~/.zshrc.local`.

## Install

Install Git and Zsh first. The clone command uses SSH.

```sh
git clone git@github.com:yambay/mydots.git ~/mydots
~/mydots/install.sh --dry-run
~/mydots/install.sh
```

The installer backs up files it replaces. Keep `~/mydots` in place for the symlinks.

## Use

Open a new Zsh session. Try `gst` for Git status or `l` for a detailed file listing.
Edit `~/.zshrc.local` to add aliases or enable Java and Colima, then open a new tab.

## Guides

- [Installation](docs/installation.md) — prerequisites, login shell, backups and recovery
- [Configuration](docs/configuration.md) — local modules, shortcuts and the Git prompt
- [Upgrades and migration](docs/migration.md) — Java, Colima, old completions and history
- [Completions](docs/completions.md) — priority, cache refresh and troubleshooting
- [Repository layout](docs/structure.md) · [Tests and benchmarks](tests/README.md)
