#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Build into a fresh scratch directory. Nothing is imported into the game.
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd -P)
target=$(realpath -m -- "${1:?Supply a non-existent output directory outside the worktree}")
shift
case "$target/" in
    "$(cd "$here/../../../.." && pwd -P)/"*) echo 'Use scratch space outside the worktree.' >&2; exit 1 ;;
esac
mkdir -- "$target"
mkdir -- "$target/ready" "$target/raw"
cp "$here/bake.gd" "$target/"
printf 'config_version=5\n[application]\nconfig/name="Conches Atelier"\n' > "$target/project.godot"
python3 -B "$here/creatures.py" "$target/raw" "$@"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --audio-driver Dummy --path "$target" --script res://bake.gd
