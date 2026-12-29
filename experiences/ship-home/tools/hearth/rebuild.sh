#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Author and pack native resources entirely outside the game project.
set -euo pipefail
kit=$(cd "$(dirname "$0")" && pwd -P)
dir=${1:?Pass a new scratch directory outside the checkout}
shift
where=$(cd "$(dirname "$dir")" && pwd -P)
tree=$(cd "$kit/../../../.." && pwd -P)
if [[ $where/ == "$tree/"* ]]; then
    echo "Use isolated scratch space outside the source tree" >&2
    exit 1
fi
mkdir -- "$dir"
out=$(cd "$dir" && pwd -P)
mkdir -- "$out"/{raw,lit,lantern,ready,tmp}
export PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$kit/../pier03/wharf"
export XDG_CONFIG_HOME="$out/tmp/config" XDG_CACHE_HOME="$out/tmp/cache" XDG_DATA_HOME="$out/tmp/data"
export TMPDIR="$out/tmp" OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
python3 "$kit/bake.py" "$out/raw" "$@"
"${CXX:-g++}" -std=c++17 -O2 "$kit/light.cpp" -o "$out/light"
"$out/light" "$out/raw" "$out/lit"
if [[ -f "$out/raw/wool.raw" ]]; then cp "$out/raw/wool.raw" "$out/lit/"; fi
cp "$kit/pack.gd" "$out/"
cp "$kit/../lantern/pack.gd" "$out/lantern/"
printf 'config_version=5\n[threading]\nworker_pool/max_threads=1\n' > "$out/project.godot"
"${GODOT:-godot}" --headless --audio-driver Dummy --rendering-method gl_compatibility --path "$out" --script res://pack.gd
echo "Packed Hearth surfaces in $out/ready"
