# Keel

The lower shipyard uses seven opaque surfaces per port at close range. Each mesh carries three authored silhouettes. Projection selects the index set and distance culls whole groups. The station's own grain tile and signal colour feed the paint. All sleeves, winches and trolleys move on local axes in the material. No physics bodies, clocks, scene processing or saves belong to this kit.

## Making a kit

Run `GODOT=/path/to/godot-4.7.2 bash rebuild.sh /new/scratch/path` from this folder. Use a new, disposable location outside the checkout. The only dependencies are Python 3, Godot and this repository's Crown, Anchorages, Lantern and Wharf modelling helpers. Review the 14 native meshes in the resulting `ready` before copying them to `res://assets/frontier/keel/`. Stable resource UIDs and scene IDs allow a byte comparison of repeated Godot 4.7.2 packs. No texture import or editor run is needed.

- `workshops.py` builds the tensioned collectors for Prism, repair cradles for Cinder and tuning columns for Sounding. Each Crown trade selects a profile and a radial placement.
- `shipments.py` matches the companion island's district output to a seed vault, freight hoist or sample spectrometer. The island climate determines finish and proportions. The two Atlas v2 basin exceptions are checked against the full survey in the native test.
- `mooring.py` builds the passenger pier, berth, lookout bridge, winding davit and removable pressure shell. The pier scales between the true lower deck shoulder and the deck tongue. Other mooring parts remain at native scale.
- `rig.py` supplies original castings and moving parts. In the packed vertex colour, RGB is the base tint, the low alpha nibble selects a finish and the high nibble selects a rigid motion. UV holds a fixed shaft or a stroke and phase. Keep the motion bounds in `bake.py`, the native test and `foundry.gdshader` consistent.

## Integration and checks

Use an identity `scripts/keel/yard.gd` child of OuterPort. Call `build(entry, family)` once after the garden. Both sockets from `Yard.layout(entry, family)` are transforms in hub space, Y up. The dock is at the centre of the ferry. Positive Z points outward along the incoming lane. The flat work deck is 4.52 m below it. The watch socket is the front centre of the gallery floor. Its negative Z looks across toward the ferry. Pass `gallery(true)` while the walkable gallery is in place and `gallery(false)` on leaving.

Run `tests/frontier_keel.gd` with Godot headless in a staged Ship Home. Use `-- isolated` only for a checkout without the port hook. It checks all real plans, seats, paths, clearances and resource budgets, including every authored tier and the full moving envelope. The sight test covers the convex hull of the window eye and the ferry's entire approach volume. It excludes the removable shell.

For stills use a 960 × 540 Compatibility window, set `KEEL_SHOTS` outside the checkout and run `tests/frontier_keel_views.gd`. Arguments after `--` combine station number and pose, for example `14-orbit 15-works 12-window`. Orbit, flyby, flight, far, pad and rail poses produce matched before/after images. Flight and far compare the actual draw and primitive counts to the cruise and horizon limits. Works, service, near, window and lane are closer studies. This is a compact port and sky fixture. It omits the pilot, the detailed gallery, the arriving ferry and the clamps.
