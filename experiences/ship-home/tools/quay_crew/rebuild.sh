#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# No editor, game project or SDK assets are required to generate the signal flags and baggage cradle.
set -euo pipefail
src="$(cd "$(dirname "$0")" && pwd)"
job="${1:?Supply a new directory outside Git}"
if git -C "$(dirname "$job")" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Use a scratch directory outside the worktree." >&2
    exit 1
fi
mkdir -- "$job"
job="$(cd "$job" && pwd)"
mkdir -p "$job"/{tools/{frontier,quay_crew},raw,ready,tmp}
export PYTHONPATH="$src/../frontier:$src/../pier03/wharf${PYTHONPATH:+:$PYTHONPATH}"
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 PYTHONDONTWRITEBYTECODE=1 TMPDIR="$job/tmp"
export XDG_CACHE_HOME="$job/tmp/cache" XDG_DATA_HOME="$job/tmp/data" XDG_CONFIG_HOME="$job/tmp/config"
python3 "$src/sculpt.py" "$job/raw"
cp "$src/../frontier/pack.gd" "$src/../frontier/silhouette.gd" "$job/tools/frontier/"
cp "$src/pack.gd" "$job/tools/quay_crew/"
printf 'config_version=5\n' > "$job/project.godot"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --audio-driver Dummy \
    --path "$job" --script res://tools/quay_crew/pack.gd
