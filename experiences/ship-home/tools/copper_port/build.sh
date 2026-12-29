#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Run only in a new disposable directory. The game needs no Python or import step.
set -euo pipefail
src="$(cd "$(dirname "$0")" && pwd)"
out="${1:?Supply a new scratch directory outside Git}"
if git -C "$(dirname "$out")" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Choose a scratch directory outside the worktree." >&2
    exit 1
fi
mkdir -- "$out"
out="$(cd "$out" && pwd)"
mkdir -p "$out"/{tools/{frontier,copper_port},raw,ready,tmp}
export PYTHONPATH="$src/../frontier:$src/../pier03/wharf${PYTHONPATH:+:$PYTHONPATH}"
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 PYTHONDONTWRITEBYTECODE=1 TMPDIR="$out/tmp"
export XDG_CACHE_HOME="$out/tmp/cache" XDG_DATA_HOME="$out/tmp/data" XDG_CONFIG_HOME="$out/tmp/config"
python3 "$src/pieces.py" "$out/raw"
cp "$src/../frontier/pack.gd" "$src/../frontier/silhouette.gd" "$out/tools/frontier/"
cp "$src/pack.gd" "$out/tools/copper_port/"
printf 'config_version=5\n' > "$out/project.godot"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --audio-driver Dummy \
    --path "$out" --script res://tools/copper_port/pack.gd
