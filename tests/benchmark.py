"""Measure interactive Zsh startup with a fresh and a populated completion cache."""
from pathlib import Path
from shutil import which
from statistics import median
from subprocess import DEVNULL, run
from tempfile import TemporaryDirectory
from time import perf_counter

zsh = which("zsh")
if zsh is None:
    raise SystemExit("Cannot run benchmark: zsh was not found in PATH.")

root = Path(__file__).resolve().parents[1]
# Match tests/run's isolation. Skip host startup files, plugins and Homebrew.
startup = """
fpath=(${(M)fpath:#*/zsh/(|$ZSH_VERSION/)functions(|/*)})
for exe in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
    functions[$exe]='return 0'
done
source ~/.zshenv && source ~/.zshrc && [[ -s $ZCOMPDUMP && -n ${_comps[git]} ]]
"""
cold, warm = [], []
with TemporaryDirectory() as folder:
    home = Path(folder).resolve()
    for name in (".zshenv", ".zshrc"):
        (home / name).symlink_to(root / "zsh" / name)
    env = dict(HOME=str(home), PATH="/usr/bin:/bin", TERM="xterm-256color", SHELL=zsh)
    for index in range(9):
        env["XDG_CACHE_HOME"] = str(home / f"cache-{index}")
        for samples in (cold, warm):
            start = perf_counter()
            run([zsh, "-fic", startup], cwd=home, env=env, stdin=DEVNULL, check=True)
            samples.append((perf_counter() - start) * 1000)

print(f"Median of {len(cold)} pairs (ms)   cold {median(cold):.1f}   warm {median(warm):.1f}")
