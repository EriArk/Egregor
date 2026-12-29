#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -euo pipefail
src=$(cd -- "$(dirname -- "$0")" && pwd -P)
target=$(realpath -m -- "${1:?Choose a fresh directory outside the checkout}")
shift
case "$target/" in
    "$(cd "$src/../../../.." && pwd -P)/"*) echo 'Use scratch space outside the checkout.' >&2; exit 1 ;;
esac
mkdir -- "$target"
mkdir -- "$target/ready" "$target/raw"
cp "$src/pack.gd" "$target/"
printf 'config_version=5\n[application]\nconfig/name="Kettle Atelier"\n' > "$target/project.godot"
python3 -B "$src/bake.py" "$target/raw" "$@"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --audio-driver Dummy --path "$target" --script res://pack.gd
