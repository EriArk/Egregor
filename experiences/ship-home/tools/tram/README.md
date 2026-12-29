# Atlas observation tram

Local scenery and ride camera for Egregore's frontier passenger service.
The ride takes 15.5 seconds. It has no input handler or independent clock.

## Host

Attach `preload("res://scripts/frontier_tram.gd").new()` directly under
Home after releasing the shore and restoring the normal expedition view.
Call `ride.build(ship, trip, target_slot)` with the **origin** still selected.
The caller checks eligibility and settlement status. A false result leaves
the current camera in place. Free the node on failure.

On success, advance with `ride.step(dt)` until `ride.elapsed >= ride.duration`
or a skip. The read-only handoff is `ride.destination`, in **trip.model
local metres**, at the destination radius plus the normal 55 m stop.
Call `ride.end()`, free the ride, and make the correct flight camera current.
Only the host may change the pilot's position, selected signal, attitude,
journal or save. An interrupted session can discard the whole ride and
resume at its original checkpoint.

## Geometry and motion

* Each endpoint faces the transfer corridor, above its own tilted horizon.
  This gives a view of the departure shore even when the real ship was
  holding on its far side. The existing signal models stay in place.
* A quartic bow around the cubic flight curve preserves the end tangents.
  Every sampled chord is checked against the region limit and all signal
  spheres with a continuous interpolation error bound. The swept envelope
  includes every camera position, the escort, markers and nozzles.
* The cabin looks along −Z and starboard is +X. Window frames follow the
  exact surfaces used by the glass. Seat anchors share Lantern's performer
  convention. The two counter-rotating bearings, wave, passing lights,
  camera movement and wake all derive their phase from elapsed seconds.
* The scope is one region. No network berth, public line, expedition
  discovery, inventory, fare or functional crew member is created.

## Artwork and rebuild

All four meshes are original recipes in `sculpt.py`. The driver and
passengers use the existing SDK Chubrik rig and Lantern's seated poses.
The convoy uses the current exterior scene, including the Bison variant.
The material uses Pier 03's grain texture. No new external assets.

Use Python 3.11+, NumPy, SciPy and Godot 4.7.2. From the game directory run
`GODOT=/path/to/godot bash tools/tram/rebuild.sh "$SCRATCH/new-directory"`.
This reuses the Pier 03 forge, Frontier's vertex shelter bake and compressed
mesh packer. Copy the four reviewed files in `ready/` to `assets/tram/`.
No game import takes place during this bake.

## Focused verification

Use an isolated, prepared game and SDK copy outside Git. Run the two
SceneTree scripts with `--headless --rendering-method gl_compatibility`.

* `res://tests/frontier_tram_lanes.gd` checks all ordered station and island
  pairs, including uninhabited sites as geometrical stress cases.
* `res://tests/frontier_tram.gd` creates a disposable pilot with the real
  Atlas builder, sky and port / island exteriors. It checks failed build,
  normal rides in each direction, camera ownership, marker clearance,
  sightlines, skip and teardown.
  For screenshots set `TRAM_SHOTS` to a scratch directory and use a
  graphical OpenGL compatibility renderer. Optionally set `TRAM_TIMES` to
  a comma-separated list of seconds in 0–15.5, `TRAM_REGION` to a zero-based ID and
  `TRAM_LEG` to a pair such as `1-4` for one specific crossing. Set
  `TRAM_BISON=1` to accompany the full ride with the industrial hull.
