#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Bake the Wayfarer in isolation with the same geometry and tracing tools as Lantern.
set -euo pipefail
tool="$(cd "$(dirname "$0")" && pwd)"
mkdir -- "${1:?usage: GODOT=/path/to/godot rebuild.sh NEW_DIRECTORY}"
job="$(cd "$1" && pwd)"
mkdir "$job"/{raw,project,tmp}
export PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$tool/../wayfarer_living:$tool/../lantern:$tool/../pier03/wharf"
export TMPDIR="$job/tmp" TMP="$job/tmp" TEMP="$job/tmp" OMP_NUM_THREADS="${OMP_NUM_THREADS:-4}"
export XDG_CACHE_HOME="$job/tmp/cache" XDG_DATA_HOME="$job/tmp/data" XDG_CONFIG_HOME="$job/tmp/config"
"${CXX:-g++}" -std=c++17 -O3 -fopenmp "$tool/../lantern/irradiance.cpp" -lembree4 -o "$job/light"
python3 "$tool/bake.py" "$job/raw" "${@:2}"
"$job/light" "$job/raw" "$job/project/lit" "${SAMPLES:-48}"
mkdir "$job/project"/{lantern,wayfarer}
cp "$tool/../lantern/pack.gd" "$job/project/lantern"
cp "$tool/pack.gd" "$job/project/wayfarer"
printf 'config_version=5\n' > "$job/project/project.godot"
"${GODOT:-godot}" --headless --path "$job/project" --script res://wayfarer/pack.gd
mv -- "$job/project/ready/wayfarer" "$job/wayfarer"
