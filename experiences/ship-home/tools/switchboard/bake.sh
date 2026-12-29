#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Use a new scratch directory, separate from the checkout. No imports or editor.
set -eu
kit="$(cd "$(dirname "$0")" && pwd)"
job="${1:?Supply a fresh scratch directory outside Git}"
if git -C "$(dirname "$job")" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo 'Choose a scratch path outside the worktree.' >&2
    exit 2
fi
mkdir -- "$job"
job="$(cd "$job" && pwd)"
mkdir -p "$job"/{raw,ready,tmp,tools/{frontier,switchboard}}
export PYTHONPATH="$kit/../pier03/wharf" PYTHONDONTWRITEBYTECODE=1
export XDG_CACHE_HOME="$job/tmp/cache" XDG_DATA_HOME="$job/tmp/data" XDG_CONFIG_HOME="$job/tmp/config"
python3 "$kit/bench.py" "$job/raw"
cp "$kit"/../frontier/{pack,silhouette}.gd "$job/tools/frontier/"
cp "$kit/pack.gd" "$job/tools/switchboard/"
printf 'config_version=5\n[threading]\nworker_pool/max_threads=1\n' > "$job/project.godot"
"${GODOT:-godot}" --headless --rendering-method gl_compatibility --audio-driver Dummy \
    --single-threaded-scene --path "$job" --script res://tools/switchboard/pack.gd
