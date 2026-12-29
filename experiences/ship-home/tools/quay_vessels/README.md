# Harbour fleet

These small craft use the existing Reed ferry's fabrication routines and grain
tile. The lofts, engines, wheelhouses, saloons and waterline patterns are new.
No geometry is generated while visiting the landing.

| Shores | Hull | Drive |
| --- | --- | --- |
| Orchard, autumn, steppe | Pinched packet with a round stern | Side wheels with pins, rods and sliding shoes |
| Reed, fen | Shallow, broad marsh boat | Transverse sternwheel on braced outriggers |
| Ember, prism | Hard-chine twin with an engine deck | Opposed impellers inside flared ducts |

## Mount

Add one `res://scripts/quay_vessels/boat.gd` node per vessel as a direct
child of the deck. Supply the transform on this node. +X points ahead, +Z
to starboard. Call `build(spec, passenger)` once, then assign the field
layers including the new children. The boat reads the island key and biome.

Each outdoor frame, apply the path and wave to the root, then call
`tick(dt, eye, speed)` with the eye in common deck coordinates and speed
in forward metres per second. The return value is heave in local metres.
For a loading hook in deck coordinates add the root's vertical displacement.
The lighter stays level. Its patch at y = 0 covers x from −1 to 1 m and z
from −1.64 to 1.64 m before heave. The water plane is 0.85 m below deck.

The host owns motion, cargo, waves and visibility. There are no physics
objects, actors, lights, save files or autonomous processing. The opaque
body carries the near and reduced index sets. A second surface draws the
water contact and moving foam, fading between 55 and 81 m.

## Rebuild and verify

Use an isolated, prepared Ship Home project with Godot 4.7.2. Include
`tools/quay_vessels` and `tools/pier03/ferry/atelier.gd` for the bake.
Create `res://assets/frontier/quay_vessels` in the staged project first.
Set `BOAT_BAKE` to that directory and run the headless script
`res://tools/quay_vessels/bake.gd`. The nine compressed resources are the
only generated files needed by the game. The tools and tests stay out of the
game pack.

Run `res://tests/frontier_quay_vessels.gd` headless for the swept envelope,
heave, motion and loading checks. On an isolated compatibility display at
960×540, set `BOAT_SHOTS` to a scratch directory and run
`res://tests/frontier_quay_vessels_views.gd`. The defaults are deck,
stern and night. Optional individual views after `--` are freight, pair,
board and range. The block in the deck view represents the separate cargo.
