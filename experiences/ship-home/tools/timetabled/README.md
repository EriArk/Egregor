# Atlas observation service

[Train](../../scripts/timetabled/train.gd) is scenery for distant flight.
The host supplies the loaded region, its operational slots, an absolute
clock and the pilot camera. It owns admission to the passenger service,
including the choice of origin, eligibility and all actual rides.

## Hook

Wait for a complete expedition model in flight. Find the first source with
nonempty `book.lines(trip.plan, source)` and include that source in the
typed list of destination slots. A pilot can have a relic selected while
a train passes. Keep the service independent of selection.

```gdscript
var train := preload("res://scripts/timetabled/train.gd").new()
trip.model.add_child(train, false, Node.INTERNAL_MODE_BACK)
var slots: Array[int] = book.lines(trip.plan, source)
slots.push_front(source)
train.build(trip, slots)
```

Add it as an internal child after the signals so a landing can still
borrow, move and replace a signal by index. When stops change, call
`build` again on this node. A rejected set leaves no active service.
Freeing the model frees the train with it.

After the expedition updates its view, during ordinary distant flight,
call `train.tick(world.now + world.fraction, walker.pilot_camera)`.
Hide the train when leaving the helm, including the player's own tram
ride. The next valid tick restores it. It has no process callback, input,
navigation, lights, camera, collision, audio or data storage of its own.

## Schedule, clearance and appearance

A single observation car and luggage tender visit the supplied stops in
letter order. A seed offsets the run from other regions. Both motion and
moving parts seek directly to local simulation time. The shared
[Lane](../../scripts/tram/lane.gd) plans and times each through leg,
including any detour. The 55 m arrival and 106 m outbound holdings
share a local elevation. The transfer rotates around the tilted axis at
that elevation while easing between the radii. For two stops it circles
the coast before leaving. The whole annulus must fit with Lane's safety
margin inside the flight area and outside every other signal sphere.
A failed clearance disables this decorative service.

The exterior uses the observation tram's nose, saloon bays and twin
axle positions. New meshes carry the cabin, rotating induction vanes
and smaller baggage launch in one surface. A second, reduced silhouette
takes over at 19–32 projected pixels with complementary coverage.
A separate additive surface carries lamps and twin wakes. At long range
only its optical signature remains. Its centre retains the actual
projection depth so a coast can hide it. Close to the pilot both hulls
fade without changing either flight path.

## Rebuild and inspect

Use an isolated, prepared Ship Home copy and Godot 4.7.2 with the OpenGL
compatibility renderer. Set `FLYER_BAKE` to an existing scratch output
directory. Run [forge.gd](forge.gd) by absolute path with `--headless`
and copy the three reviewed meshes into `assets/frontier/timetabled/`.
Only the baked exports load in game.

- `res://tests/frontier_timetabled.gd` is a short headless fixture. It
  checks the real book and route code, new island connections, tilt,
  endpoints, convoy bounds, seek, cockpit clearance, level changes and
  host isolation.
- `res://tests/frontier_timetabled_views.gd` draws a selected staffed
  corridor with the real A station and B island of EG–0097. The remaining
  echoes contribute avoidance bounds only. Set `FLYER_SHOTS` and run at
  960×540 under GL. Pass frame names after `--` to narrow the capture.
  Choices are `96B-pass`, `96B-scope`, `96A-turn`, `96A-approach` and
  `96B-crossing`. The fixture moves a disposable pilot using the ordinary
  and magnified flight projections. It does not draw the cockpit or HUD.
