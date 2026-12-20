# Echo Orchard · Pier 03

The game reads the packed resources in `assets/pier03/` and the island layout
in `scripts/pier03/`. The build needs neither the film project nor authoring tools.
The standalone game and Ship Home use the same files.

## Rebuilding the art

Use Linux x86-64, the Godot 4.7.2 editor, Python 3.11 or newer, g++ with
C++20, OpenMP and zlib, FFmpeg, rsync and GNU coreutils. Start from an
imported game staged with the regular Ship Home SDK or standalone packager.
Use a fresh output path on disk and the six CC0 JPG maps listed in
[source/surface-files.sha256](source/surface-files.sha256). The source links
and credits are in [Pier03.txt](../../licenses/Pier03.txt). Grass Path 2 uses
1K, Bark Willow and Mossy Rock use 2K. Both maps for each material are
the colour and OpenGL normal images.

```sh
export GODOT=/path/to/godot
# Set PC_SCRATCH to a disposable on-disk workspace.
bash tools/pier03/rebuild.sh /path/to/maps /path/to/staged/game "$PC_SCRATCH/new-pier03"
```

The command works in its own subdirectory. It leaves the checkout, imported
game and source maps untouched. Review the packed meshes and textures before
copying them back. Preserve the paint, glass and canvas shaders in the asset
directories. Godot scene IDs, floating-point contraction and texture encoders
can affect binary comparisons. Compare geometry, physical clearance and the
rendered result on the target platform.

## What moves together

* `scripts/pier03/plan.gd` anchors the cove, quay, crew, field laboratory,
  ferry gate and atelier in shore metres. The ship can face another direction
  on a visit by public ferry. Convert from the island frame at the point of use.
* `layout.gd` places paths, gazebos, lanterns, flower beds and benches. After
  editing paths, bake `tools/pier03/lanes.gd` for both the ground shader and
  plant clearance. If the terrain changes, change the Echo coast cache key in
  `scripts/island_coast.gd` and run the package's coast bake.
* `source/` contains the study's procedural apple, meadow, sky and ripple
  sources. `garden/` builds the orchard, fruit, berries and low planting. The
  bearing and outdoor collision checks use the planted trunk coordinates.
* `wharf/` and `park/` build the timber, stalls, seating and lights.
  `village/` builds six plots, the wooden street and landing rings.
  `ferry/` and `camp/` share a model builder. Recheck the ramp and aisle
  when the door, hull or quay moves.
* Bake `stones/` last. It reserves landing lanes, survey routes, public paths,
  the groves and both versions of the cooperative before carving the outcrops.
  Its packed scene includes the terrain collider and the flight boxes.

## Focused checks

Stage `tests/` separately alongside the game scripts. Use the editor with
`--headless --fixed-fps 60 --path "$GAME" --script res://tests/NAME.gd` and
isolated XDG directories. The new checks are `pier03_garden`, `pier03_stones`,
`pier03_wharf`, `pier03_walk`, `pier03_ferry`, `pier03_harvest` and
`pier03_revisit`. Use `tools/pier03/park/check.gd` for the two-way path
sweep. The test and authoring files are excluded from the playable bundle.
