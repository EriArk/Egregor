#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Usage: GODOT=/path/to/4.7.2 bash rebuild.sh NEW_SCRATCH_DIR
set -euo pipefail
if [[ $# != 1 || -z $1 ]]; then
    echo "Supply a new scratch directory outside the checkout" >&2
    exit 2
fi
kit="$(cd "$(dirname "$0")" && pwd)"
mkdir -- "$1"
job="$(cd "$1" && pwd)"
mkdir "$job"/{tmp,raw,lantern,ready}
export XDG_DATA_HOME="$job/tmp/data" XDG_CACHE_HOME="$job/tmp/cache" XDG_CONFIG_HOME="$job/tmp/config"
export PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$kit/../anchorages:$kit/../lantern:$kit/../pier03/wharf"
python3 "$kit/bake.py" "$job/raw"
cp "$kit/../lantern/pack.gd" "$job/lantern/"
cp "$kit/pack.gd" "$job/"
printf 'config_version=5\n' > "$job/project.godot"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --path "$job" --script res://pack.gd
echo "Native crown kit in $job/ready"
