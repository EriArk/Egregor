#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# GODOT=/path/to/godot tools/departure_hall/rebuild.sh FRESH_SCRATCH [part ...]
set -euo pipefail
src=$(cd "$(dirname "$0")" && pwd)
dst=${1:?Choose an unused directory outside Git}
shift
if git -C "$(dirname "$dst")" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "Use a scratch path outside the game" >&2
  exit 1
fi
mkdir -- "$dst"
job=$(cd "$dst" && pwd)
mkdir "$job"/{raw,lit,lantern,tmp,ready}
export PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$src:$src/../anchorages:$src/../lantern:$src/../pier03/wharf"
export XDG_CONFIG_HOME="$job/tmp/config" XDG_CACHE_HOME="$job/tmp/cache" XDG_DATA_HOME="$job/tmp/data"
export TMPDIR="$job/tmp" OMP_NUM_THREADS=1
python3 "$src/bake.py" "$job/raw" "$@"
"${CXX:-g++}" -std=c++17 -O3 "$src/light.cpp" -o "$job/light"
"$job/light" "$job/raw" "$job/lit"
cp "$src/pack.gd" "$job/"
cp "$src/../lantern/pack.gd" "$job/lantern/"
printf 'config_version=5\n' > "$job/project.godot"
"${GODOT:-godot}" --headless --audio-driver Dummy --rendering-method gl_compatibility --path "$job" --script res://pack.gd
echo "Winter garden stock in $job/ready"
