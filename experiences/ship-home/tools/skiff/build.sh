#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -euo pipefail
src=$(cd -- "$(dirname -- "$0")" && pwd -P)
out=$(realpath -m -- "${1:?Choose a fresh destination outside the checkout}")
shift
case "$out/" in
    "$(cd "$src/../../../.." && pwd -P)/"*) echo 'Use external scratch for the bake.' >&2; exit 1 ;;
esac
mkdir -- "$out"
mkdir "$out"/{raw,ready,tmp}
export TMPDIR="$out/tmp" PYTHONDONTWRITEBYTECODE=1
python3 -B "$src/make.py" "$out/raw" "$@"
"${CXX:-g++}" -std=c++17 -O2 -Wall -Wextra "$src/shade.cpp" -o "$out/tmp/shade"
"$out/tmp/shade" "$out"/raw/*.bin
cp -- "$src/pack.gd" "$out/"
printf 'config_version=5\n[application]\nconfig/name="Skiff Builder"\n' > "$out/project.godot"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --audio-driver Dummy --path "$out" --script res://pack.gd
