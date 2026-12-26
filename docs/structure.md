# Repository layout

## Installer

| File | Responsibility |
| --- | --- |
| [install.sh](../install.sh) | Parse options, run checks and install dotfiles in order |
| [install/preflight.bash](../install/preflight.bash) | Check required files, resolve paths and reject collisions |
| [install/operations.bash](../install/operations.bash) | Create directories, link files, copy templates and restore backups on failure |

See [installation](installation.md#installed-files) for destinations and backup behavior.

## Zsh

| File | Responsibility |
| --- | --- |
| [zsh/.zshenv](../zsh/.zshenv) | Set XDG defaults for all shells |
| [zsh/.zshrc](../zsh/.zshrc) | Initialize the interactive shell, environment, keybindings and history |
| [zsh/aliases.zsh](../zsh/aliases.zsh) | Define shared and platform-specific aliases |
| [zsh/.zshrc.local.example](../zsh/.zshrc.local.example) | Provide a template for per-machine settings |
| [zsh/modules/java.zsh](../zsh/modules/java.zsh) | Select a Homebrew OpenJDK version |
| [zsh/modules/colima.zsh](../zsh/modules/colima.zsh) | Configure Docker and Testcontainers for Colima |
| [zsh/completion.zsh](../zsh/completion.zsh) | Set up completion paths, run `compinit` and load overrides |
| [zsh/completions/generate.zsh](../zsh/completions/generate.zsh) | List supported completions, generate missing scripts and handle `update-completions` |
| [zsh/completions/migrate.zsh](../zsh/completions/migrate.zsh) | Move selected legacy scripts into the cache, loaded on the first call to `migrate-completions` |
| [zsh/vcs_info.zsh](../zsh/vcs_info.zsh) | Display the Git branch and status in the prompt |

## Applications

| File | Responsibility |
| --- | --- |
| [.vimrc](../.vimrc) | Configure Vim |
| [ghostty/config.ghostty](../ghostty/config.ghostty) | Configure Ghostty and split keybindings |
| [copilot/copilot-instructions.md](../copilot/copilot-instructions.md) | Provide personal GitHub Copilot CLI instructions for all repositories |
| [copilot/settings.json](../copilot/settings.json) | Provide initial settings for a local copy |

See [tests and benchmarks](../tests/README.md) for the test suites and startup measurements.
