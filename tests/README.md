# Tests and benchmarks

## Run the tests

From the repository root, run the same suite as GitHub Actions on macOS and Ubuntu.

```sh
./tests/run
```

The tests require Bash, Zsh, Git and Python 3. The runner also checks shell
scripts with ShellCheck and runs headless Vim checks when those tools are
installed. Each suite uses a temporary home directory and a copy of the
dotfiles. Stub commands simulate missing tools and failures. The runner
removes the temporary directories on exit.

## Measure Zsh startup

```sh
python3 tests/benchmark.py
```

The benchmark launches nine pairs of interactive Zsh processes with an isolated
home. Each pair starts with a new completion cache and reuses it for the second
launch. The median includes process creation and exit. It excludes system startup
files, Homebrew initialization and local modules. Timings vary with machine load
and are diagnostic only.

## Startup measurements

We ran the same benchmark before and after splitting the code into modules.
Both platforms used Zsh 5.9 on arm64. The differences are small enough that
normal variation between runs could explain them.

| Platform | Cold before (ms) | Cold after (ms) | Warm before (ms) | Warm after (ms) |
| --- | ---: | ---: | ---: | ---: |
| macOS | 233.9 | 216.4 | 34.4 | 30.8 |
| Ubuntu 24.04 container | 157.2 | 155.8 | 9.1 | 9.0 |

## Code organization

The split made both entry points shorter. Including the extracted helpers,
the installer grew from 250 to 266 lines and completion handling grew from
249 to 266 lines.

| Entry point | Entry point lines | Total lines | Total named functions |
| --- | ---: | ---: | ---: |
| `install.sh` | 250 → 47 | 250 → 266 | 6 → 7 |
| `zsh/completion.zsh` | 249 → 113 | 249 → 266 | 6 → 8 |

Counts compare the code immediately before and after the split. Lines include
comments and blank lines. Function counts include top-level named definitions.

## Regression coverage

- `install.bash` checks that missing modules stop installation before writes,
  sourcing the helpers twice leaves the home directory empty, and failures
  preserve user files or report their backup paths.
- `completion.zsh` checks generator arguments, warm and stale dumps, explicit
  migration, repeated module loading and recovery from failed refreshes.
- `startup.zsh` installs through a symlink to a checkout with spaces in its path,
  removes the symlink and loads the installed configuration repeatedly. It also
  checks aliases, Git prompt markers, local tool availability before generation
  and on-demand loading of migration helpers.
