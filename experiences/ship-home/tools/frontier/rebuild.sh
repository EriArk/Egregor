#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Supply a fresh directory outside the checkout. Review ready/ before copying.
set -euo pipefail
if [[ $# -ne 1 || -z "${1:-}" ]]; then
    echo "Usage: GODOT=/path/to/godot $0 NEW_OUTPUT" >&2
    exit 2
fi
src="$(cd "$(dirname "$0")" && pwd)"
mkdir -- "$1"
job="$(cd "$1" && pwd)"
mkdir "$job"/{raw,ready,tmp}
export PYTHONPATH="$src/../pier03/wharf${PYTHONPATH:+:$PYTHONPATH}" PYTHONDONTWRITEBYTECODE=1 TMPDIR="$job/tmp"
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
export XDG_CACHE_HOME="$job/tmp/cache" XDG_DATA_HOME="$job/tmp/data" XDG_CONFIG_HOME="$job/tmp/config"
python3 "$src/bake.py" "$job/raw"
cp "$src/pack.gd" "$src/silhouette.gd" "$job/"
printf 'config_version=5\n' > "$job/project.godot"
"${GODOT:-godot}" --headless --path "$job" --script res://pack.gd
printf "Frontier resources in %s/ready\n" "$job"
