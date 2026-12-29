#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# One private scratch project. Only ready/ is game content.
set -euo pipefail
tool="$(cd "$(dirname "$0")" && pwd)"
mkdir -- "${1:?choose a fresh scratch directory}"
job="$(cd "$1" && pwd)"
mkdir -p "$job"/{raw,project/{atrium,lantern},tmp}
export PYTHONDONTWRITEBYTECODE=1
export PYTHONPATH="$tool:$tool/../anchorages:$tool/../lantern:$tool/../pier03/wharf"
export XDG_CACHE_HOME="$job/tmp/cache" XDG_CONFIG_HOME="$job/tmp/config" XDG_DATA_HOME="$job/tmp/data"
export TMPDIR="$job/tmp" OMP_NUM_THREADS="${OMP_NUM_THREADS:-2}"
"${CXX:-g++}" -std=c++17 -O3 -fopenmp "$tool/light.cpp" -lembree4 -o "$job/light"
python3 "$tool/bake.py" "$job/raw"
"$job/light" "$job/raw" "$job/project/lit" "${SAMPLES:-24}"
cp "$tool/pack.gd" "$job/project/atrium/"
cp "$tool/../lantern/pack.gd" "$job/project/lantern/"
printf 'config_version=5\n' > "$job/project/project.godot"
"${GODOT:-godot}" --headless --path "$job/project" --script res://atrium/pack.gd
mv -- "$job/project/ready" "$job/atrium"
