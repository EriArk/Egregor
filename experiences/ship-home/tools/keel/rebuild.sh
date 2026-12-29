#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Usage: GODOT=/path/to/godot-4.7.2 bash rebuild.sh NEW_DIRECTORY
set -euo pipefail
if [[ $# != 1 || -z ${1:-} ]]; then
    echo "Supply a new scratch directory outside the checkout" >&2
    exit 2
fi
kit="$(cd "$(dirname "$0")" && pwd)"
mkdir -- "$1"
tmp="$(cd "$1" && pwd)"
mkdir "$tmp"/{raw,ready,project}
export XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"
export KEEL_RAW="$tmp/raw" KEEL_BAKE="$tmp/ready"
python3 -B "$kit/bake.py" "$KEEL_RAW"
cp "$kit/pack.gd" "$tmp/project/"
printf 'config_version=5\n' > "$tmp/project/project.godot"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --audio-driver Dummy \
    --path "$tmp/project" --script res://pack.gd
echo "Keel meshes in $KEEL_BAKE"
