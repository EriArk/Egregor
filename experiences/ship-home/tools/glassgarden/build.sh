#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -euo pipefail
src=$(cd -- "$(dirname -- "$0")" && pwd -P)
out=$(realpath -m -- "${1:?Give a new output path outside the checkout}")
shift
case "$out/" in
    "$(cd "$src/../../../.." && pwd -P)/"*) echo 'Use an external folder.' >&2; exit 1 ;;
esac
mkdir -- "$out"
mkdir "$out"/{raw,ready,tmp}
export TMPDIR="$out/tmp" PYTHONDONTWRITEBYTECODE=1
python3 -B "$src/make.py" "$out/raw" "$@"
# The same 32-direction contact shade used on the neighbouring sky ports.
"${CXX:-g++}" -std=c++17 -O2 -Wall -Wextra "$src/../skiff/shade.cpp" -o "$out/tmp/shade"
"$out/tmp/shade" "$out"/raw/*.bin
cp -- "$src/pack.gd" "$out/"
printf 'config_version=5\n[application]\nconfig/name="Glassgarden Builder"\n' > "$out/project.godot"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --audio-driver Dummy --path "$out" --script res://pack.gd
