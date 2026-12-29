#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -euo pipefail
if [[ $# -lt 1 || -z $1 ]]; then
    echo "Supply a new scratch directory, outside the source tree" >&2
    exit 2
fi
kit="$(cd "$(dirname "$0")" && pwd)"
mkdir -- "$1"
out="$(cd "$1" && pwd)"
shift
mkdir "$out"/{scratch,raw,lantern,ready}
export XDG_DATA_HOME="$out/scratch/data" XDG_CACHE_HOME="$out/scratch/cache" XDG_CONFIG_HOME="$out/scratch/config"
export PYTHONDONTWRITEBYTECODE=1
export PYTHONPATH="$kit/../frontier_crown:$kit/../anchorages:$kit/../lantern:$kit/../pier03/wharf"
python3 "$kit/bake.py" "$out/raw" "$@"
cp "$kit/../lantern/pack.gd" "$out/lantern/"
cp "$kit/pack.gd" "$out/"
printf 'config_version=5\n' >"$out/project.godot"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --audio-driver Dummy --path "$out" --script res://pack.gd
echo "Compressed garden surfaces in $out/ready"
