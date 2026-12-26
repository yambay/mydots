# Upgrades and migration

If you installed an earlier version, check the sections below before updating.
Shared files are linked to the checkout, so pulling changes affects the next
Zsh session. Existing `~/.zshrc.local` and Copilot settings stay local.

```sh
cd ~/mydots
git pull
./install.sh --dry-run
./install.sh
```

## Java and Colima

Older configurations selected Java 25 and Colima automatically. Both are now
optional. To keep the old behavior, uncomment the matching lines in
`~/.zshrc.local` or add them once if your local file predates the template.

```zsh
JAVA_VERSION=25
source "$ZSH_SETTINGS/modules/java.zsh"
source "$ZSH_SETTINGS/modules/colima.zsh"
```

Open a new Zsh session. You can enable either module independently.
See [configuration](configuration.md#java) for other JDK versions and
[Colima profiles](configuration.md#colima).

If `~/.zshrc` already points to this checkout and the local file is missing or
lacks a `modules/` reference, the installer prints a reminder. A successful
installation records it by creating the empty directory
`$XDG_STATE_HOME/mydots/zsh-modules-notice` (default
`~/.local/state/mydots/zsh-modules-notice`). A dry run leaves that state unchanged.

## Old generated completions

Older versions generated scripts in `$XDG_CONFIG_HOME/zsh/completions`
(default `~/.config/zsh/completions`). This directory now holds personal
completions. A nonempty file here takes priority over the generated cache,
even after `update-completions`.

**Keep handwritten files in place.** Inspect the files first and select only
old generated scripts. For example, if both of these files were generated, run

```zsh
migrate-completions _kind _kubectl
```

The command accepts one or more of `_kubectl`, `_rustup`, `_cargo`, `_kind`,
`_crc`, `_oc`, `_podman`, `_ng` and `_colima`. Future
[cache refreshes](completions.md) can replace the migrated copies.

- Before removing a nonempty original, migration verifies that the cached
  copy is byte-for-byte identical. If the files differ or copying fails, the
  original stays in place. A different cached copy is preserved too.
- A linked home directory or XDG configuration root is supported. If `zsh/`,
  `zsh/completions/` or the selected file is a symlink below that root,
  migration reports the skipped path and leaves the target untouched.
- Empty legacy files do not block package or cached completions. Only explicit
  migration removes these placeholders. Unselected files stay in place.

## Shell history

Zsh stores history in `$XDG_STATE_HOME/zsh/history` (default
`~/.local/state/zsh/history`). On startup it moves the old `~/.cache/.zsh_history`
only if the source is a regular file and the destination is missing. Symlinks
at either end, including dangling links, prevent the move.
