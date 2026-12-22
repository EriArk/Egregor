#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Regenerate the complete Echo Orchard art set into a NEW directory.
# The game and the source maps are inputs only. No editor writes in the checkout.
set -eu -o pipefail
if [[ $# != 3 ]]; then
    echo "Usage: GODOT=/path/to/godot PC_SCRATCH=/path/to/work $0 source-maps staged-game new-output" >&2
    exit 2
fi
: "${PC_SCRATCH:?Select on-disk scratch space}"
here=$(cd "$(dirname "$0")" && pwd)
base=$(cd "$here/../.." && pwd)
source=$(realpath "$1")
game=$(realpath "$2")
dest=$(realpath -m "$3")
godot=$(command -v "${GODOT:-godot}")
[[ -d "$game/.godot/imported" && -f "$game/project.godot" ]] || { echo 'Expected an imported Ship Home project' >&2; exit 2; }
[[ ! -e "$dest" ]] || { echo 'Output must be a new directory' >&2; exit 2; }
(cd "$source" && sha256sum -c "$here/source/surface-files.sha256")
work=$(mktemp -d "$PC_SCRATCH/orchard.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
export TMPDIR="$work" TEMP="$work" TMP="$work" P="$work/kit"
export XDG_CONFIG_HOME="$work/cfg" XDG_CACHE_HOME="$work/cache" XDG_DATA_HOME="$work/user"
export PYTHONDONTWRITEBYTECODE=1
export OMP_NUM_THREADS=${OMP_NUM_THREADS:-4}
mkdir -p "$P/world" "$P/tools" "$work/houses"
# Only the stone tool needs the SDK and class cache of the imported project.
rsync -r --exclude=shader_cache --exclude=editor --exclude=/tests --exclude=/tools "$game/" "$P/"
cp -r "$here" "$P/tools/pier03"
cp -r "$base/scripts/pier03" "$P/scripts/"
cp "$base/scripts/"{egregore_flight,island_coast}.gd "$P/scripts/"
cp "$base/data/island-settlements-v1.json" "$P/data/"
output="$P/assets/pier03"
mkdir -p "$output"/{camp,coast,ferry,garden,park,stones,village,wharf}
# Keep imported resource dependencies until the generation that replaces them.
# Verify that each delivered model was actually regenerated.
touch "$work/start"
run_bake() {
    local script=$1
    shift
    timeout 150s "$godot" --headless --path "$P" --script "res://tools/pier03/$script.gd" -- "$@" 2>&1 | tee "$work/bake.log"
    if grep -q 'ERROR:' "$work/bake.log";then exit 1;fi
}
for jpg in "$source/"*.jpg;do ln -s "$jpg" "$P/world/";done
for name in sky ripples; do
    g++ -std=c++17 -Ofast -march=native -fopenmp "$here/source/$name.cpp" -o "$work/$name"
done
"$work/sky" | ffmpeg -loglevel error -f rawvideo -pixel_format rgb24 -video_size 16384x1434 -i - -frames:v 1 -update true "$P/world/cumulus.png"
"$work/ripples" | ffmpeg -loglevel error -f rawvideo -pixel_format rgba -video_size 1024x1024 -i - -frames:v 1 -update true "$P/world/noise.png"
run_bake surfaces "$P/world"
run_bake lanes
g++ -std=c++20 -O2 -fno-math-errno -march=native "$here/source/orchard.cpp" -o "$work/apple"
g++ -std=c++20 -O2 -isystem "$here/source" "$here/garden/nursery.cpp" -o "$work/nursery"
"$work/apple"
"$work/nursery" "$P/world"
run_bake garden/bake "$P/world" "$output/garden/trees.res"
for kind in wharf park; do
    python3 "$here/$kind/bake.py" --godot "$godot" --output "$output/$kind"
done
echo 'config_version=5' > "$work/houses/project.godot"
python3 "$here/village/make.py" "$work/houses"
cp "$here/village/bake.gd" "$work/houses/"
timeout 60s "$godot" --headless --path "$work/houses" --script res://bake.gd
cp "$work/houses/"*.res "$output/village/"
for kind in ferry camp stones; do run_bake "$kind/bake";done
# Only return the native packed resources. Ferry paint and glass are sources.
stale=$(find "$output" -type f \( -name '*.res' -o -name '*.scn' \) ! -newer "$work/start" -print -quit)
[[ -z "$stale" ]] || { echo "Resource was not rebuilt: $stale" >&2; exit 1; }
mkdir "$dest"
rsync -r --include='*/' --include='*.res' --include='*.scn' --exclude='*' "$output/" "$dest/"
echo "Rebuilt the orchard in $dest"
