#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Never import the source checkout. Use the existing Lantern toolchain.
set -euo pipefail
tool=$(cd "$(dirname "$0")" && pwd)
target=${1:?Pass a fresh scratch directory}
if git -C "$(dirname "$target")" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "Choose a new directory outside the repository" >&2
  exit 1
fi
mkdir -- "$target"
job=$(cd "$target" && pwd)
mkdir -p "$job"/{raw,project/{inside,lantern},tmp}
export PYTHONDONTWRITEBYTECODE=1
export PYTHONPATH="$tool/../village:$tool/../districts:$tool/../atrium:$tool/../anchorages:$tool/../lantern:$tool/../pier03/wharf"
export XDG_CACHE_HOME="$job/tmp/cache" XDG_CONFIG_HOME="$job/tmp/config" XDG_DATA_HOME="$job/tmp/data"
export TMPDIR="$job/tmp" OMP_NUM_THREADS="${OMP_NUM_THREADS:-2}"
"${CXX:-g++}" -std=c++17 -O3 -fopenmp "$tool/light.cpp" -lembree4 -o "$job/light"
python3 "$tool/bake.py" "$job/raw"
"$job/light" "$job/raw" "$job/project/lit" "${SAMPLES:-24}"
cp "$tool/pack.gd" "$job/project/inside/"
cp "$tool/../lantern/pack.gd" "$job/project/lantern/"
printf 'config_version=5\n' > "$job/project/project.godot"
"${GODOT:-godot}" --headless --path "$job/project" --script res://inside/pack.gd
mv -- "$job/project/ready" "$job/inside"
