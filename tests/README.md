# Refactoring checks

Run `./tests/run` for correctness and `python3 tests/benchmark.py` for timing.
The benchmark launches nine pairs of interactive Zsh processes with an isolated
home. Each pair starts with a new completion cache and reuses it for the second
launch. The median includes process creation and exit. It excludes system startup
files, Homebrew initialization and local modules. Timings vary with machine load
and are diagnostic only.

## Baseline

At `5e00f28`, `install.sh` had 250 lines and six named functions.
`zsh/completion.zsh` had 249 lines and six named functions.

| Platform (arm64, Zsh 5.9) | Cold (ms) | Warm (ms) |
| --- | ---: | ---: |
| macOS | 233.9 | 34.4 |
| Ubuntu 24.04 container | 157.2 | 9.1 |

The existing suites cover preflight, rollback, cache refresh, migration and
interactive startup. The module split also needs checks for missing helpers,
sourcing without side effects, path resolution through links and spaces,
repeated initialization, and loading the migration code only on demand.
