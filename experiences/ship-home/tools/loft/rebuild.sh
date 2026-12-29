#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Like the published Pier 03 art, no imports or editors in the source tree.
set -euo pipefail
src=$(cd "$(dirname "$0")" && pwd)
dst=${1:?Use a fresh scratch directory outside the source tree}
shift
if git -C "$(dirname "$dst")" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Choose an isolated destination" >&2
    exit 1
fi
mkdir -- "$dst"
job=$(cd "$dst" && pwd)
mkdir "$job"/{raw,lit,lantern,tmp,ready}
export PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$src:$src/../pier03/wharf"
export XDG_CONFIG_HOME="$job/tmp/config" XDG_CACHE_HOME="$job/tmp/cache" XDG_DATA_HOME="$job/tmp/data"
export TMPDIR="$job/tmp" OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
python3 "$src/bake.py" "$job/raw" "$@"
"${CXX:-g++}" -std=c++17 -O2 "$src/glaze.cpp" -o "$job/glaze"
"$job/glaze" "$job/raw" "$job/lit" "$@"
cp "$src/pack.gd" "$job/"
cp "$src/../lantern/pack.gd" "$job/lantern/"
printf 'config_version=5\n[threading]\nworker_pool/max_threads=1\n' > "$job/project.godot"
"${GODOT:-godot}" --headless --audio-driver Dummy --rendering-method gl_compatibility --path "$job" --script res://pack.gd --quit-after 20
test -e "$job/ready/${1:-deck}.res"
echo "Packed Loft castings under $job/ready"
