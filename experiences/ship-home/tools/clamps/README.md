# Receiving beds

Mount `res://scripts/clamps/cradle.gd` at identity under the active dock.
Pass its `family`, full Crown `work` key, island B `biome`, watch `hand`,
sky `light` layer and `stage` to `build(spec)`. Feed the same visit
state as the ferry to `tick(dt, eye_global, state)`. Call `drop()` before
removal. The caller controls motion, arrival, audio and release. The kit
adds no gameplay, camera, collider, light or independently ticking clock.

## Contact

The rails bolt down at Y = −4.52 m. The overhead bearing is carried by
a geared counterweight in Cinder, a spread of glass vanes in Prism and a
double pressure return in Sounding. It stands across from the gallery.
The near-side drive carries a repeater for all three pads. Its power
plant follows the station's actual trade. Only these mountings change
sides with the gallery. The ship's port side stays at negative X.

Set `lock` to zero throughout arrival. Leave the ferry stationary at
identity whenever `lock` is positive. Each boot travels 1.50 m along
the pad normal. Once it touches, the piston stops. The floating sleeve
continues another 80 mm, extending the toggle to take up the load.

| Lamp in the repeater | Pad centre (m) | Outward | Start | Touch | Loaded |
| --- | --- | --- | --- | --- | --- |
| 0 · red circle | (−3.60, 0, .70) | −X | 0 | .76 | .92 |
| 1 · gold diamond | (0, 2, 0) | +Y | .070 | .84 | 1 |
| 2 · mint bars | (3.60, 0, .70) | +X | .035 | .80 | .96 |

These are fractions of the same stroke. Reverse the same sequence to
release. At three seconds the physical contacts fall at 2.28, 2.52 and
2.40 seconds in lamp order. Hold the stroke and run constant to pause.
The selected bank breathes from the visit clock during active passage.
The end caps repeat the bank shapes. A ring around each lens and a strip
above each repeater lamp show the sleeve load even when a hull conceals
the piston. They brighten only after contact.
The rail chevrons follow `run`, turn amber during `hold` and catch the
transfer `pulse`. The light tags in the vertex alpha byte control opaque
lenses. UV2.x carries the finish. All castings sample the Pier 03 grain.

## Rebuild

Original Python 3 sources use the Lantern foundry, anchorage joinery,
Crown beams and the native village packer with two reduced index sets.
From `experiences/ship-home`, choose a new path under a scratch directory
outside Git. Use Godot 4.7.2.

```sh
GODOT=/path/to/godot bash tools/clamps/rebuild.sh "$SCRATCH/clamp-art"
diff -qr assets/frontier/clamps "$SCRATCH/clamp-art/out"
```

Optional arguments after the path select individual castings, for
example `shoe_prism` and `sounding_dewar`. Review and copy only the
resulting `out/mooring_*.res` into `assets/frontier/clamps`. The streams
and packing project stay in scratch.

## Checks

Use an isolated imported game stage with disposable user data. The
headless script `res://tests/frontier_clamps.gd` visits every Atlas
station in both hands. It checks the approach volume, hatch sightlines,
mounting and light tags at the mesh level, then sweeps the rams through
engagement and release at 60 samples per second per family and hand.

Use `res://tests/frontier_clamps_views.gd` on a 960×540 Compatibility
display with `FRONTIER_SHOTS` set to an output folder. The default
plates show approach, the eye 1.65 m above the watch floor, a partial
stroke, a loaded cradle and matched close-ups. Optional selections after `--` use
one-based station numbers as in `15:watch 12:stow 12:seat`.
The test uses the Atlas sky, a plain deck surface and a T gauge with
the three mating discs. Inspect the final hull, gallery and flight with
the integrated host separately.
