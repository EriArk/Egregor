#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Bake only in a fresh scratch directory. No editor, SDK or game import.
set -euo pipefail
if [[ $# -ne 1 || -z "${1:-}" ]]; then
    echo "Usage: GODOT=/path/to/godot bash $0 NEW_OUTPUT" >&2
    exit 2
fi
src="$(cd "$(dirname "$0")" && pwd)"
mkdir -- "$1"
job="$(cd "$1" && pwd)"
mkdir "$job"/{raw,ready,tmp}
export PYTHONPATH="$src/../frontier:$src/../pier03/wharf${PYTHONPATH:+:$PYTHONPATH}"
export PYTHONDONTWRITEBYTECODE=1 TMPDIR="$job/tmp"
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 LP_NUM_THREADS=2
export XDG_CACHE_HOME="$job/tmp/cache" XDG_DATA_HOME="$job/tmp/data" XDG_CONFIG_HOME="$job/tmp/config"
python3 "$src/forge_pad.py" "$job/raw"
cp "$src/dial.gd" "$src/../frontier/pack.gd" "$src/../frontier/silhouette.gd" "$job/"
printf 'config_version=5\n' > "$job/project.godot"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --audio-driver Dummy --path "$job" --script res://dial.gd
printf "Landing kit in %s/ready\n" "$job"
