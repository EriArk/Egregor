#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Offline only. Share the survey instruments' mesh writer, cavity bake and LODs.
set -euo pipefail
if [[ $# -ne 1 || -z "${1:-}" ]]; then
    echo "Usage: GODOT=/path/to/godot bash $0 NEW_OUTPUT" >&2
    exit 2
fi
src="$(cd "$(dirname "$0")" && pwd)"
mkdir -- "$1"
job="$(cd "$1" && pwd)"
mkdir -p "$job"/{raw,ready,tmp,tools/{skids,frontier}}
export PYTHONPATH="$src/../frontier:$src/../pier03/wharf${PYTHONPATH:+:$PYTHONPATH}"
export PYTHONDONTWRITEBYTECODE=1 TMPDIR="$job/tmp"
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
export XDG_CACHE_HOME="$job/tmp/cache" XDG_DATA_HOME="$job/tmp/data" XDG_CONFIG_HOME="$job/tmp/config"
python3 "$src/gear.py" "$job/raw"
cp "$src/pack_skids.gd" "$job/tools/skids/"
cp "$src/../frontier/pack.gd" "$job/tools/frontier/"
printf 'config_version=5\n' > "$job/project.godot"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --audio-driver Dummy --path "$job" --script res://tools/skids/pack_skids.gd
printf 'Field gear in %s/ready\n' "$job"
