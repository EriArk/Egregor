#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Offline only. Supply a new directory outside any game or source tree.
set -euo pipefail
tool=$(cd "$(dirname "$0")" && pwd)
target=${1:?Pass a fresh scratch directory}
shift
if git -C "$(dirname "$target")" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Choose a directory outside the repository" >&2
    exit 1
fi
mkdir -- "$target"
job=$(cd "$target" && pwd)
mkdir "$job"/{lantern,lit,stock,tmp,ready}
export PYTHONDONTWRITEBYTECODE=1
export PYTHONPATH="$tool/../frontier_inside:$tool/../village:$tool/../districts:$tool/../atrium:$tool/../anchorages:$tool/../lantern:$tool/../pier03/wharf"
export XDG_DATA_HOME="$job/tmp/data" XDG_CACHE_HOME="$job/tmp/cache" XDG_CONFIG_HOME="$job/tmp/config"
python3 "$tool/bake.py" "$job/lit" "$@"
cp "$tool/../../assets/frontier/inside/room/"{endcaps,ceiling}.res "$job/stock/"
cp "$tool/../lantern/pack.gd" "$job/lantern/"
cp "$tool/pack.gd" "$job/"
printf 'config_version=5\n' > "$job/project.godot"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --audio-driver Dummy --path "$job" --script res://pack.gd
echo "Native workshop kit in $job/ready"
