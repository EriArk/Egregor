#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -euo pipefail
src=$(cd "$(dirname "$0")" && pwd)
dst=${1:?Use a new directory under scratch, outside a repository}
if git -C "$(dirname "$dst")" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Choose an isolated destination" >&2
    exit 1
fi
mkdir -- "$dst"
job=$(cd "$dst" && pwd)
mkdir "$job"/{raw,lit,ready,tmp,lantern}
export PYTHONPATH="$src:$src/../loft:$src/../pier03/wharf" PYTHONDONTWRITEBYTECODE=1
export XDG_CONFIG_HOME="$job/tmp/config" XDG_CACHE_HOME="$job/tmp/cache" XDG_DATA_HOME="$job/tmp/data"
export TMPDIR="$job/tmp" OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
python3 -u "$src/bake.py" "$job/raw"
"${CXX:-g++}" -std=c++17 -O2 "$src/light.cpp" -o "$job/light"
"$job/light" "$job/raw" "$job/lit"
cp "$src/pack.gd" "$job/"
cp "$src/../lantern/pack.gd" "$job/lantern/"
printf 'config_version=5\n[threading]\nworker_pool/max_threads=1\n' > "$job/project.godot"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --audio-driver Dummy \
    --path "$job" --script res://pack.gd --quit-after 20
test "$(find "$job/ready" -maxdepth 1 -type f -name '*.res' | wc -l)" = 23
echo "Packed Arcade under $job/ready"
