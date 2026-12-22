# Wayfarer engineering deck

The game loads the generated resources from `assets/wayfarer_engine`. All
modelling and light calculations run offline. A replacement part attaches
to its original frame, so the same car, drawer, scanner, control or vehicle
moves on both hulls. `scripts/hull_trim.gd` selects the visible variant.

## Rebuild

Use Python 3, a C++17 compiler with OpenMP, the Embree 4 development files
and the same Godot 4.7.2 executable used by the game. From the checkout
root, choose an empty job name in a disk-backed scratch directory.

```sh
export GODOT=/path/to/godot
export PC_SCRATCH=/path/to/build/directory
ship=experiences/ship-home
bash "$ship/tools/wayfarer_engine/rebuild.sh" "$PC_SCRATCH/bay-bake"
diff -qr "$ship/assets/wayfarer_engine" "$PC_SCRATCH/bay-bake/wayfarer_engine"
```

The script creates a small isolated Godot project and leaves the working
tree alone. To install an intentional revision, copy the new `.res` files
from the output directory to `assets/wayfarer_engine`. The checked-in
meshes use the default 24 occlusion samples. `SAMPLES` can be reduced for
previews. `OMP_NUM_THREADS` defaults to four.

## Construction

- `stock.py` provides the common fittings and finishes. The mesh writer
  comes from Pier 03. Lantern Station supplies the foundry, light baker
  and Godot mesh packer, including native levels of detail.
- `shell.py` builds the pressure liner, service lamps, ceiling panels and
  supply lines. `workshop.py` fits the two tool cupboards into the jambs.
- `hangar.py` keeps fixed thresholds, moving sleds and lift treads separate.
  `buggy.py` exports a chassis, wheel and access bar. `kite.py` supplies
  the jet. The flight and field versions reuse the same meshes.
- `plant.py` builds each cabinet in its own frame. `locker.py` reads the
  crate dimensions from `scripts/service_racks.gd`. The visible crates,
  cartridges, coils, gauges and lamps follow the original live state.
- `probes.py` models a stationary, unladen room for the floor contact map
  and a panoramic reflection. The temporary probe geometry stays in the
  scratch directory. The two vehicle shadows follow actual occupancy.

The service room origin is (0, −2.65, 0.55) in ship coordinates. Each
sled sits at its mount origin when parked. Relative to that mount the
floor opening runs from −1.34 to 1.34 m across and −1.51 to 1.48 m along
the ship. The passenger shaft radius is 0.84 m. Keep its landing sill on
the fixed head and both faces of the travelling car on the moving plate.

## Checks

Run `tests/wayfarer_engine.gd` in a staged game with the SDK and tests.
It checks actual mesh clearances, switches between Wayfarer and Bison,
and checks the moving parts and live instrumentation. `lift_passage.gd`,
`mission_deck.gd`, `service_deck.gd`, `machine_instruments.gd`,
`split_chamber.gd` and `physical_devices.gd` exercise the controls.
`deck_flight.gd` and `buggy_traverse.gd` cover the vehicles. Run the
latter once from the meadow and again with `BUGGY_COAST=1` for the coast.
Use `SHIP_TEST_DESCRIPTOR` for boarding with an animated pilot. Check both
Forward+ and Mobile with an isolated rendering session.
