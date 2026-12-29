#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Use a fresh directory outside Git. The resulting files go in assets/tram/.
set -euo pipefail
src="$(cd "$(dirname "$0")" && pwd)"
mkdir -- "${1:?Provide a fresh scratch directory}"
job="$(cd "$1" && pwd)"
mkdir -p "$job"/{tools/{frontier,tram},raw,ready,tmp}
export PYTHONPATH="$src/../frontier:$src/../pier03/wharf${PYTHONPATH:+:$PYTHONPATH}"
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 PYTHONDONTWRITEBYTECODE=1 TMPDIR="$job/tmp"
export XDG_CACHE_HOME="$job/tmp/cache" XDG_DATA_HOME="$job/tmp/data" XDG_CONFIG_HOME="$job/tmp/config"
python3 "$src/sculpt.py" "$job/raw"
cp "$src/../frontier/pack.gd" "$src/../frontier/silhouette.gd" "$job/tools/frontier/"
cp "$src/pack.gd" "$job/tools/tram/"
printf 'config_version=5\n' > "$job/project.godot"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --path "$job" --script res://tools/tram/pack.gd
