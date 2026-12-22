#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Wayfarer uses the pier's parametric mesh tools and Lantern's light baker.
set -euo pipefail
tool="$(cd "$(dirname "$0")" && pwd)"
if [[ $# != 1 || -z "${1:-}" ]]; then
  echo "Usage: GODOT=/path/to/godot $0 NEW_DISK_FOLDER" >&2
  exit 2
fi
mkdir -- "$1"
job="$(cd "$1" && pwd)"
mkdir "$job"/{raw,project,tmp}
export PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$tool:$tool/../lantern:$tool/../pier03/wharf"
export TMPDIR="$job/tmp" TMP="$job/tmp" TEMP="$job/tmp"
export OMP_NUM_THREADS="${OMP_NUM_THREADS:-4}"
export XDG_CACHE_HOME="$job/tmp/cache" XDG_DATA_HOME="$job/tmp/data" XDG_CONFIG_HOME="$job/tmp/config"
"${CXX:-g++}" -std=c++17 -Wall -O3 -fopenmp "$tool/../lantern/irradiance.cpp" -lembree4 -o "$job/light"
python3 "$tool/bake.py" "$job/raw"
"$job/light" "$job/raw" "$job/project/lit" "${SAMPLES:-42}"
cp "$tool/../lantern/pack.gd" "$job/project/"
printf 'config_version=5\n' > "$job/project/project.godot"
"${GODOT:-godot}" --headless --path "$job/project" --script res://pack.gd
mv -- "$job/project/ready/living" "$job/wayfarer_living"
printf 'Native Wayfarer interiors in %s/wayfarer_living\n' "$job"
