#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# GODOT=/path/to/4.7.2 bash rebuild.sh FRESH_SCRATCH_DIR [prism cinder sounding]
set -euo pipefail
kit=$(cd "$(dirname "$0")" && pwd)
dst=${1:?Pass a fresh scratch directory outside the worktree}
shift
if git -C "$(dirname "$dst")" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Choose a directory outside the repository" >&2
    exit 1
fi
mkdir -- "$dst"
job=$(cd "$dst" && pwd)
mkdir "$job"/{lantern,lit,ready,tmp}
export PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$kit/../anchorages:$kit/../lantern:$kit/../pier03/wharf"
export XDG_CONFIG_HOME="$job/tmp/config" XDG_CACHE_HOME="$job/tmp/cache" XDG_DATA_HOME="$job/tmp/data"
python3 "$kit/bake.py" "$job/lit" "$@"
cp "$kit/../lantern/pack.gd" "$job/lantern/"
cp "$kit/pack.gd" "$job/"
printf 'config_version=5\n' > "$job/project.godot"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --audio-driver Dummy --path "$job" --script res://pack.gd
echo "Station kit in $job/ready"
