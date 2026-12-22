#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Write only to a new build directory. Copy the reviewed native assets separately.
set -euo pipefail
if [[ $# != 1 || -z "${1:-}" ]]; then
    printf 'Usage: GODOT=/path/to/godot %s NEW_OUTPUT_DIRECTORY\n' "$0" >&2
    exit 2
fi
tool="$(cd "$(dirname "$0")" && pwd)"
lantern="$tool/../lantern"
mkdir -- "$1"
job="$(cd "$1" && pwd)"
mkdir "$job"/{raw,project,tmp}
export PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$lantern:$tool/../pier03/wharf"
export TMPDIR="$job/tmp" TMP="$job/tmp" TEMP="$job/tmp"
export OMP_NUM_THREADS="${OMP_NUM_THREADS:-4}"
export XDG_CACHE_HOME="$job/tmp/cache" XDG_DATA_HOME="$job/tmp/data" XDG_CONFIG_HOME="$job/tmp/config"
"${CXX:-g++}" -std=c++17 -Wall -O3 -fopenmp "$lantern/irradiance.cpp" -lembree4 -o "$job/light"
"${CXX:-g++}" -std=c++17 -Wall -O3 -fopenmp "$tool/polish.cpp" -lembree4 -o "$job/polish"
"${CXX:-g++}" -std=c++17 -Wall -O3 "$tool/joints.cpp" -o "$job/joints"
python3 "$tool/bake.py" "$job/raw" "$job/project/boundary.raw" "$job/optics.mesh"
# Fit the static skin together, then check each moving assembly in its own
# frame. Lens scatter and radio flashes are intentionally non-contact.
model="$job/raw/wayfarer_hull"
"$job/joints" 1 "$model"/{shell,nacelles,canopy,tunnel}.bin
"$job/joints" 10 "$model/_bulkhead.bin"
for assembly in _pilot _emitter _port _starboard _leaf{0,1,2}; do
    "$job/joints" 1 "$model/$assembly.bin"
done
"$job/light" "$job/raw" "$job/project/lit" "${SAMPLES:-36}"
"$job/polish" "$job/optics.mesh" "$job/project/lit/enamel.raw" "${SAMPLES:-36}"
cp "$lantern/pack.gd" "$job/project/"
cp "$tool/pack.gd" "$job/project/wayfarer.gd"
printf 'config_version=5\n' > "$job/project/project.godot"
"${GODOT:-godot}" --headless --path "$job/project" --script res://wayfarer.gd
mv -- "$job/project/ready/wayfarer_hull" "$job/"
printf 'Native Wayfarer resources in %s/wayfarer_hull\n' "$job"
