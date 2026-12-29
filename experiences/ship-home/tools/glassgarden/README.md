# Glassgarden

Original island nursery kit for the botanist's bay. All dimensions use
metres in the local counter frame. +Z faces the player. No external models,
fonts, textures or runtime generator are needed.

## Rebuilding the art

From the Ship Home directory, give the builder a fresh external directory.
Use Bash, Python 3, a C++17 compiler and the project's Godot 4.7.2 binary.
A complete build writes 34 native ArrayMeshes to `ready/` under that directory.

```sh
GODOT=/path/to/godot tools/glassgarden/build.sh /path/to/new-output
```

Append `plants`, `shop`, `dew` or individual stems such as `grove_fen` and
`parent_fen` for selective regeneration. Copy only the checked `.res` files
to `assets/frontier/glassgarden/`. The tools reuse the project's Pier 03
surface writer and the Skiff single-threaded contact shader. The caster
excludes the moving shades and cloche from occlusion. The two transparent
surfaces skip that bake.

* `leafwork.py` drafts the folded leaves, fruit, cuttings and fibre plugs.
  `espalier.py` trains their canopy between the two clay vats.
* `cabinet.py` sets the contact faces, primer and tray. `trellis.py` builds
  the three regional frames and shelf equipment.
* `cloche.py` turns the bell, rollers, hydraulic column and pressure circuit.
  `ware.py` defines their vertex tags. The upper four alpha bits specify
  the moving group and the lower four bits select the surface finish.
  Keep a separate vertex at each boundary.

## Standalone checks

Stage `assets/frontier/glassgarden`, `scripts/glassgarden`, `shaders/glassgarden`
and both `tests/frontier_glassgarden*.gd` under a separate blank Godot project.
No editor import or whole-game startup is needed. Run the headless script
`res://tests/frontier_glassgarden.gd` to check native geometry, clearances,
resources, counts, movements, re-entry and teardown. For GL, set
`GLASSGARDEN_SHOTS` to a writable output folder, select Compatibility at
960 × 540, use Dummy audio and run `res://tests/frontier_glassgarden_views.gd`.
Add `-- orchard:walk:dry orchard:bell:grow prism:bell:spray:night` to choose
specific plates. The fixture uses the actual bay placement and two plain
reference surfaces without an actor or host.

The host adds `res://scripts/glassgarden/stall.gd` at the bay transform.
It supplies all shift, clock and quantity observations. Rebuilding for a new
address is safe. During a visit, call `tick` on the existing instance. Do not
advance the clock while paused. The exposed hand targets are `BED` and
`primer(work)`, with `PRIMER` at rest. The input and collection instances
always follow the supplied quantities, independently of the bell.
