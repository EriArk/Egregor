#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Build original native meshes in a fresh directory, outside the game.
set -euo pipefail
kit=$(cd "$(dirname "$0")" && pwd)
dst=${1:?Pass a new scratch directory outside the worktree}
if git -C "$(dirname "$dst")" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Use a directory outside the worktree" >&2
    exit 1
fi
mkdir -- "$dst"
job=$(cd "$dst" && pwd)
mkdir "$job"/{raw,ready,lantern,tmp}
export PYTHONDONTWRITEBYTECODE=1 OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 TMPDIR="$job/tmp"
export XDG_CONFIG_HOME="$job/tmp/config" XDG_CACHE_HOME="$job/tmp/cache" XDG_DATA_HOME="$job/tmp/data"
export PYTHONPATH="$kit/../frontier:$kit/../anchorages:$kit/../lantern:$kit/../pier03/wharf${PYTHONPATH:+:$PYTHONPATH}"
python3 "$kit/pour.py" "$job/raw"
cp "$kit/../lantern/pack.gd" "$job/lantern/"
cp "$kit/pack.gd" "$job/"
printf 'config_version=5\n[threading]\nworker_pool/max_threads=1\n' > "$job/project.godot"
"${GODOT:-godot}" --headless --audio-driver Dummy --rendering-method gl_compatibility \
    --path "$job" --script res://pack.gd
echo "Packed assets in $job/ready"
