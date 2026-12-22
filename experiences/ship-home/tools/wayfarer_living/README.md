# Wayfarer living quarters

The game loads the fitted furniture from `assets/wayfarer_living`.
Each assembly uses the original room transform. The seat anchors, collision
shapes, lights, tool head, chip readers, occupants, caught fish and display
items stay in the running scene. `scripts/wayfarer_living.gd` installs the
new surfaces before batching. Hull and deck visibility follow `hull_trim.gd`.

## Rebuild

Use Python 3, a C++17 compiler with OpenMP, the Embree 4 development files
and the game's Godot 4.7.2. From the repository root, choose a new folder
inside the disk-backed build directory.

```sh
export GODOT=/path/to/godot
export PC_SCRATCH=/path/to/build/directory
ship=experiences/ship-home
bash "$ship/tools/wayfarer_living/rebuild.sh" "$PC_SCRATCH/living-bake"
diff -qr "$ship/assets/wayfarer_living" "$PC_SCRATCH/living-bake/wayfarer_living"
```

The helper uses the Pier 03 mesh writer and Lantern's light baker and
packer. It writes only into the named job folder. The release resources
use 42 samples. Set `SAMPLES` lower for previews. `OMP_NUM_THREADS` defaults
to four. Copy the verified `.res` files to `assets/wayfarer_living` to
install a revision.

## Frames and clearances

- Local +X points towards the windows on each side in `saloon.py`. The
  benches face each other along Z. Keep all eight seat lamps exposed.
- `berth.py` reserves the middle shelves for the player's specimen and
  trophy. `wardrobe.py` uses the existing 0.85 scale and builds a second
  back without a coat for artwork. `aquarium.py` leaves the swimming
  lanes, species plates and filter panel clear.
- `galley.py` uses the 0.76 scale of `ShipInterior.galley_frame`.
  `workshop.py` builds the continuous cornice, counter edge and plinth in
  the shared workshop frame. Its `cook` function maps the galley into that
  frame. The local axes and reader slots of the two machines stay intact.
- `sewing.py` isolates random variations for each room. The same geometry
  feeds the deck lighting pass in `tools/wayfarer/lighting.py`. Rebuild
  that pass when the silhouette or footprint of a room changes.

## Checks

Run `tests/wayfarer_living.gd` in a staged game with tests. It probes the
floor contacts and the openings in front of the real indicators and readers.
It also checks the light and geometry through hull and deck changes.
`cabin_stations.gd`, `galley.gd`, `workshop.gd`, `passenger_passage.gd`,
`fishing.gd` and `trophies.gd` exercise the corresponding activities.
