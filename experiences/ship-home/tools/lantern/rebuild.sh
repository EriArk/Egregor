#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Bake to a new scratch folder. Nothing is copied into the game implicitly.
set -euo pipefail
if [[ $# != 1 || -z "${1:-}" ]]; then
    printf 'Usage: GODOT=/path/to/godot %s NEW_OUTPUT_DIRECTORY\n' "$0" >&2
    exit 2
fi
tool="$(cd "$(dirname "$0")" && pwd)"
mkdir -- "$1"
job="$(cd "$1" && pwd)"
mkdir "$job"/{raw,project,tmp}
export PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$tool:$tool/../pier03/wharf"
export TMPDIR="$job/tmp" TMP="$job/tmp" TEMP="$job/tmp"
export OMP_NUM_THREADS="${OMP_NUM_THREADS:-6}"
export XDG_CACHE_HOME="$job/tmp/cache" XDG_DATA_HOME="$job/tmp/data" XDG_CONFIG_HOME="$job/tmp/config"
"${CXX:-g++}" -std=c++17 -Wall -O3 -fopenmp "$tool/irradiance.cpp" -lembree4 -o "$job/light"
for section in hall west outer detail willow recital; do
    python3 "$tool/$section/bake.py" "$job/raw"
done
"$job/light" "$job/raw" "$job/project/lit" "${SAMPLES:-18}"
cp "$tool/pack.gd" "$job/project"
printf 'config_version=5\n' > "$job/project/project.godot"
"${GODOT:-godot}" --headless --path "$job/project" --script res://pack.gd
mv -- "$job/project/ready" "$job/lantern"
printf 'Native Lantern resources in %s/lantern\n' "$job"
