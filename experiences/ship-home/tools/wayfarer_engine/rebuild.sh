#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Related models use the same vertex format, local occlusion and LOD generator
# as Lantern Station. The meshes are independent of the modelling dependencies.
set -euo pipefail
[[ $# == 1 ]] || { echo "Usage: GODOT=/path/to/godot $0 NEW_JOB_DIRECTORY" >&2; exit 2; }
tool="$(cd "$(dirname "$0")" && pwd)"
mkdir -- "$1"
job="$(cd "$1" && pwd)"
mkdir "$job"/{raw,tmp,project,project/lantern,project/wayfarer_engine}
export TMPDIR="$job/tmp" TMP="$job/tmp" TEMP="$job/tmp"
export XDG_CACHE_HOME="$job/tmp/cache" XDG_DATA_HOME="$job/tmp/data" XDG_CONFIG_HOME="$job/tmp/config"
export PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$tool/../lantern:$tool/../pier03/wharf"
export OMP_NUM_THREADS="${OMP_NUM_THREADS:-4}"
"${CXX:-g++}" -O3 -Wall -std=c++17 -fopenmp "$tool/../lantern/irradiance.cpp" -lembree4 -o "$job/light"
python3 "$tool/bake.py" "$job/raw"
"$job/light" "$job/raw" "$job/project/lit" "${SAMPLES:-24}"
cp "$tool/../lantern/pack.gd" "$job/project/lantern/"
cp "$tool/pack.gd" "$job/project/wayfarer_engine/"
printf 'config_version=5\n' > "$job/project/project.godot"
"${GODOT:-godot}" --headless --path "$job/project" --script res://wayfarer_engine/pack.gd
mv -- "$job/project/ready/wayfarer_engine" "$job/wayfarer_engine"
printf 'Meshes ready in %s/wayfarer_engine\n' "$job"
