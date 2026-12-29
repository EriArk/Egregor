# Waterfront cargo derrick

The helm pumps a pair of hydraulic rams on an open rotating frame. A winch shares the lower pivot with a 4.35 m lattice jib. The return passes over the end sheave and drops vertically to a sliding double hook. Its jaws separate under the lifting stud once the two wooden sills are on the rollers. A rigid four-leg bridle stays on the crate. All six shipments can use the same berths.

## Mounting

Add an instance of `res://scripts/cargowinch/derrick.gd` under the common landing at identity. Use the same metre and axis convention as the boat. Call `build(spec)` once before the field assigns visual layers. The rig reads `layer`, `biome`, `role` and `open`. The host owns the sea height, player actions, assignment, effects, visibility and persistence.

Call `pose(progress, heave)` with linear progress. The rig applies acceleration and braking within each stroke. An idle closed landing takes the current deck displacement at zero progress. The walkable deck is at Y 0. The boat's load patch is at X 2.8 and Z −8.25. The skid top is 160 mm above the landing at X 2.8 and Z −1.15.

| Travel | Physical event |
| --- | --- |
| 0 to .30 | Lift from the lighter to 2.8 m under the pallet. Taper out the lighter's heave. |
| .30 to .66 | Slew east, draw in over the water, then reach out over the roller stops. |
| .66 to .90 | Pay out to seat the sills. |
| .90 to .928 | Spread both dogs clear of the stud. |
| .928 to 1 | Recover the empty lifting head. |

After delivery, `set_open(true)` parks the head and keeps the goods on the skid, including on remount. `set_open(false)` resets for a retry. No callbacks or timers advance the shot. `HELM`, `grip(-1)`, `grip(1)`, `load_base` and `hook` return deck coordinates. One static body follows the pressure cabinet, hose chest, roller bed, pedestal and kingpost. The central lane stays open. A separate cargo stop engages on seating. A single shielded work light at the cabinet fades out from 8 to 12 metres without a shadow pass.

## Model and material sources

The source is original and uses the game's existing Pier 03 and Lantern metalwork tools. The lift has sixteen rigid groups in one mesh, including the fixed bed and the common pallet. The selected contents use one more mesh. The bearing order in `mill.py`, `pour.py`, `linkage.gd` and `brass.gdshader` must agree. The packer simplifies each group separately before combining corresponding levels into one surface. The rope section over the sheave expands from a quarter circle by the actual elevation angle. Along the fall its fibre spacing is independent of length. Pitch radius is 185 mm on both wheels.

| Source | Work |
| --- | --- |
| `apron.py` and `helm.py` | Foundation, pump, rollers, telegraph, gauge and the 32-to-16 gear pair |
| `boom.py` and `latch.py` | Split headstock, shell and rod, truss and rope geometry, sliding catch and sling |
| `freight.py` | Cuttings, pump and seal kit, sounding charts, bread and flour, mail, optical instruments |
| `mill.py`, `pour.py` and `pack.gd` | Fittings, self-occlusion in the bearing frames, native projection levels and resource IDs |

The vertex colour holds baked shelter and a finish index. The shader reuses the existing dock grain, the island pad's seven punches and `Kit.LIVERY`. No external images, fonts, processes, autoloads, save properties or new input actions are required in game.

## Rebuild

Use Python 3 with NumPy and SciPy, and Godot 4.7.2. Start in this directory and supply a **new** scratch directory outside Git. This creates a disposable headless packing project with its own caches.

```sh
GODOT=/path/to/godot bash rebuild.sh /scratch/winch-job
```

The seven compressed meshes in `/scratch/winch-job/ready/` correspond to `res://assets/frontier/cargowinch/`. Keep the raw streams and temporary project outside the game.

## Checks

In a disposable stage with the common avatar SDK, run `res://tests/frontier_cargowinch.gd` with `--headless --fixed-fps 60`. It covers the complete biome and role grid, linkage geometry, 1,001 poses, reverse seeking, parking, teardown, the sightline through the portal and the SDK motor walking to and from the wheel.

Use GL compatibility at 960 × 540 and set `FRONTIER_SHOTS` to a scratch directory for `res://tests/frontier_cargowinch_views.gd`. Optional shot names after `--` limit the pass. Use `deck` for a matched empty and mounted pair, `helm lift crossing swing lower uncouple night` for the motion views, `manifest` for the six docked loads, and `far` for distance. The fixture mounts the landing and lighter scripts when present, otherwise marks their footprints with simple decks. It reports which are present in the log. Lighting uses the clear daytime and night endpoints of the island field. The scene does not run the host's travel or quest flow.
