#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# No editor, imports, SDK, external assets or network. Work only in a new directory.
set -eu
if [[ $# != 1 || -z "$1" ]]; then
    echo 'Usage: GODOT=/path/to/godot bash rebuild.sh NEW_SCRATCH_DIRECTORY' >&2
    exit 2
fi
kit="$(cd "$(dirname "$0")" && pwd)"
mkdir -- "$1"
job="$(cd "$1" && pwd)"
mkdir "$job"/{raw,project,tmp}
export TMPDIR="$job/tmp" TEMP="$job/tmp" TMP="$job/tmp"
export XDG_CACHE_HOME="$job/tmp/cache" XDG_DATA_HOME="$job/tmp/data" XDG_CONFIG_HOME="$job/tmp/config"
export PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$kit/../lantern:$kit/../pier03/wharf"
export OMP_NUM_THREADS=1
"${CXX:-g++}" -std=c++17 -O3 -Wall -Wextra -ffp-contract=off "$kit/light.cpp" -o "$job/light"
python3 "$kit/bake.py" "$job/raw"
"$job/light" "$job/raw" "$job/project/lit"
mkdir "$job/project"/{lantern,anchorages}
cp "$kit/../lantern/pack.gd" "$job/project/lantern"
cp "$kit/pack.gd" "$job/project/anchorages"
printf 'config_version=5\n' >"$job/project/project.godot"
"${GODOT:-godot}" --headless --path "$job/project" --script res://anchorages/pack.gd
mv "$job/project/ready" "$job/anchorages"
echo "Meshes and probes ready in $job/anchorages"
