#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# GODOT=/path/to/godot-4.7.2 bash tools/bakehouse/rebuild.sh NEW_DIRECTORY
set -euo pipefail
kit="$(cd "$(dirname "$0")" && pwd)"
dst="${1:?Supply a fresh scratch directory outside the checkout}"
shift
if git -C "$(dirname "$dst")" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Choose an isolated destination." >&2
    exit 1
fi
mkdir -- "$dst"
tmp="$(cd "$dst" && pwd)"
mkdir "$tmp"/{raw,lit,ready,lantern,cache}
export XDG_CONFIG_HOME="$tmp/config" XDG_DATA_HOME="$tmp/data" XDG_CACHE_HOME="$tmp/cache"
export TMPDIR="$tmp/cache" OMP_NUM_THREADS=1
python3 -B "$kit/bake.py" "$tmp/raw" "$@"
"${CXX:-g++}" -std=c++17 -O2 "$kit/light.cpp" -o "$tmp/light"
"$tmp/light" "$tmp/raw" "$tmp/lit"
cp "$tmp/raw/brush.raw" "$tmp/lit/"
cp "$kit/pack.gd" "$tmp/"
cp "$kit/../lantern/pack.gd" "$tmp/lantern/"
printf 'config_version=5\n[threading]\nworker_pool/max_threads=1\n' > "$tmp/project.godot"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --audio-driver Dummy \
    --path "$tmp" --script res://pack.gd --quit-after 20
test -e "$tmp/ready/brush.res"
echo "Bakehouse assets in $tmp/ready"
