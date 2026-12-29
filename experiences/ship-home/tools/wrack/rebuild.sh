#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -euo pipefail
kit="$(cd "$(dirname "$0")" && pwd)"
mkdir -- "${1:?Provide a fresh staging directory outside the project}"
out="$(cd "$1" && pwd)"
mkdir "$out"/{raw,ready,scratch}
export XDG_DATA_HOME="$out/scratch/data" XDG_CACHE_HOME="$out/scratch/cache" XDG_CONFIG_HOME="$out/scratch/config"
export PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$kit/../pier03/wharf"
python3 "$kit/bake.py" "$out/raw"
cp "$kit/pack.gd" "$out/"
printf 'config_version=5\n' > "$out/project.godot"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --audio-driver Dummy --path "$out" --script res://pack.gd
