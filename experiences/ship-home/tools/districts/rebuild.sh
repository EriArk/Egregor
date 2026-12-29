#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Use the village bake pipeline in a disposable project.
set -euo pipefail
src=$(cd "$(dirname "$0")" && pwd)
work=${1:?Pass a new directory outside the repository}
if [[ -e "$work" ]] || git -C "$(dirname "$work")" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "Choose a new directory under an existing scratch folder outside the repository" >&2
  exit 1
fi
mkdir "$work"
work=$(cd "$work" && pwd)
export XDG_DATA_HOME="$work/tmp/data" XDG_CONFIG_HOME="$work/tmp/conf" XDG_CACHE_HOME="$work/tmp/cache"
mkdir -p "$work/out" "$work/tools/pier03/village"
printf 'config_version=5\n' > "$work/project.godot"
cp "$src/../pier03/village/bake.gd" "$work/tools/pier03/village/"
cp "$src/../village/pack.gd" "$src/../frontier/silhouette.gd" "$work/"
python3 -B "$src/bake.py" "$work"
"${GODOT:-godot}" --headless --path "$work" --script res://pack.gd
