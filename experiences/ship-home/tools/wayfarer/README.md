# Wayfarer · upper deck and vehicle transfer

The game loads native Godot meshes from `assets/wayfarer`. The walkable
upper deck is an ellipse centred on (0, 0, 0.60) with radii 6.05 and 6.20 m.
Y is up and the pilot faces −Z. See the [plans and sections](../../../../docs/evidence/2026-12-21-daily61/README.md)
for the two deck levels and the interface with the compact exterior.

## Rebuild

Use Python 3, C++17 with OpenMP, Embree 4 headers and libraries, TBB and
Godot 4.7.2. From `experiences/ship-home` choose a new directory on disk.
The release uses 48 rays. Four worker threads are used by default.

```sh
export GODOT=/path/to/godot
job="$(~/.local/bin/pc-scratch new)"
bash tools/wayfarer/rebuild.sh "$job/upper"
diff -qr assets/wayfarer "$job/upper/wayfarer"
```

The helper runs in an isolated project. On hosts without pc-scratch, set
`job` to an empty build folder. Review and copy any intended resource
changes before finishing the job. For previews, lower `SAMPLES` and pass
keys from `bake.py` after the new directory name. Every key has its own
random seed. Include the complete static set and `lighting` in the final
bake so that neighbouring surfaces cast shadows on each other.

## Geometry and lighting

- `joinery.py` defines profiles, detailing and finishes. `pressure.py`
  builds the liner, supporting ribs, ceiling and suspended light. The
  vault under the ribs stays continuous at the lowest detail setting.
- `inlay.py` connects the sleeping berth, dressing booth, aquarium,
  galley, workshop and seating to the hull. The [living quarters](../wayfarer_living/README.md)
  supply their own local assemblies. Keep their mounting positions in
  `lighting.py` in sync with the game when changing a station.
- `helm_joinery.py` follows the window sill around the pilot. `bridge.py`
  supplies the folding armrests, runners, controls and instrument cases.
  `console.py` uses the existing computer location. `quarters.py` builds
  the movable furniture and lift fittings.
- The fixed meshes share the Pier 03 geometry writer and the Lantern
  Station irradiance tracer and mesh packer. A leading underscore marks
  a separately lit local assembly. Vertex colour holds sRGB and the
  material code. UV2 stores occlusion and warmth. `pack.gd` extracts
  the 672 × 672 contact field (48 texels/m) and the 512 × 256 reflection
  map at (0, 1.47, 1.7). Movable objects have a separate runtime footprint.
- `scripts/wayfarer.gd` attaches meshes to the existing interaction
  frames. `scripts/hull_trim.gd` switches the visible branches and deck
  materials. `wayfarer_pictures.gd` presents saved art inside the booth
  while retaining the original wall coordinates for undo and hull changes.

## Transfer

`runway.py` builds the guard, well, sled hardware and capture shoes.
The [lower deck](../wayfarer_engine/README.md) and [exterior](../wayfarer_hull/README.md)
own the service bays and stern doors respectively. Their local frames
meet out of sight with the floor sealed. The mechanism drops 1.94 m and
passes to port of the exit lift. It has no walkable third deck.

`wayfarer_carriage.gd` moves the joints. `wayfarer_track.gd` samples
terrain at both sides of the ramp and checks the flight path.
`wayfarer_transfer.gd` handles release, recall, crew playback, pause and
camera handoff. The associated tests are `wayfarer_living`,
`wayfarer_engine`, `wayfarer_hull`, `wayfarer_transfer`, `deck_flight`,
`buggy_traverse`, `wall_art` and `world_crew` in `tests/`.
