#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -euo pipefail
kit=$(cd "$(dirname "$0")" && pwd)
job=${1:?Use a new scratch directory outside the checkout}
shift
if [[ -e "$job" ]] || git -C "$(dirname "$job")" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "Choose a fresh path under an existing scratch directory outside Git" >&2
    exit 1
fi
mkdir -- "$job"
job=$(cd "$job" && pwd)
export XDG_DATA_HOME="$job/tmp/data" XDG_CONFIG_HOME="$job/tmp/conf" XDG_CACHE_HOME="$job/tmp/cache"
mkdir -p "$job"/{out,tools/pier03/village}
printf 'config_version=5\n[threading]\nworker_pool/max_threads=1\n' > "$job/project.godot"
cp "$kit/../pier03/village/bake.gd" "$job/tools/pier03/village/"
cp "$kit/../village/pack.gd" "$kit/../frontier/silhouette.gd" "$job/"
export PYTHONPATH="$kit/../village:$kit/../frontier_crown:$kit/../anchorages:$kit/../lantern"
python3 -B "$kit/bake.py" "$job" "$@" > "$job/streams.log"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --audio-driver Dummy --path "$job" --script res://pack.gd
