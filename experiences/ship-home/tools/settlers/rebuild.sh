#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Run outside the import tree. Review ready/ before copying to assets/settlers/.
set -euo pipefail
src="$(cd "$(dirname "$0")" && pwd)"
mkdir -- "${1:?Supply a new scratch directory}"
job="$(cd "$1" && pwd)"
mkdir -p "$job"/{raw,ready,tmp,tools/{frontier,settlers}}
export PYTHONPATH="$src/../frontier:$src/../pier03/wharf${PYTHONPATH:+:$PYTHONPATH}"
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 PYTHONDONTWRITEBYTECODE=1 TMPDIR="$job/tmp"
export XDG_CACHE_HOME="$job/tmp/cache" XDG_DATA_HOME="$job/tmp/data" XDG_CONFIG_HOME="$job/tmp/config"
python3 "$src/launch.py" "$job/raw"
cp "$src/../frontier/pack.gd" "$src/../frontier/silhouette.gd" "$job/tools/frontier/"
cp "$src/pack.gd" "$job/tools/settlers/"
printf 'config_version=5\n' > "$job/project.godot"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --path "$job" --script res://tools/settlers/pack.gd
