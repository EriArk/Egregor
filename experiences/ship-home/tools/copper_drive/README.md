# The water clock

The two-tier orrery is a separate intake room at a relic. During normal operation the waterwheels turn the secondary pinion and the astronomical rings. At a failed intake its carriage is out of mesh. A pilot can see daylight between the teeth, set the brake and use the starboard crank. An independent centre sluice can carry temporary relief. The caller owns the story, chosen setting and persistent result.

## Mounting

Add one `res://scripts/copper_drive/scene.gd` instance to the active field before calling `build(spec)`. Use identity rotation and unit scale in a clear volume from X −16.4 to 16.4, Y −2 to 18 and Z −20.4 to 12.9 metres. Allow the sky through the oculus. The caller assigns visual layers after the build and supplies the light and sky already used by the relic. Only the sun at the heart of the armillary adds an unshadowed local light.

Call `tick(dt, eye, pose)` once with current data before showing it, then while active and unpaused. Both the eye and the points are in room coordinates. Free the room on departure. There are no independent clocks or callbacks.

* `spec.key`, `seed` and `biome` set the fallback seed, crown profile, surviving weights, initial phase, local colour and the emblem shared with the island. `spec.layer` is the field floor layer. `notch` is the observed sector. The fork sits at that sector even on an untouched visit. `target` supplies a fallback angle on a repaired visit. The instrument never labels an answer.
* `pose.angle` is **continuous**, one turn in eight steps. Zero and eight both point up. One points to the upper right. The large hand and its wheel turn together. The starboard input and engaged pinion travel twice the angle in the opposite direction.
* `brake` sets the calipers and lever and holds the free motion. The hand still takes the host's angle while the brake is engaged. A fixed drive seats the sliding pinion and opens the sun's rays. Temporary relief raises the bypass gate and the small crested shutter beside the dial together. Three flowing bars appear behind the shutter. The host's water value controls the pool and level indicator. `found`, `progress` and `effort` drive the observation and load lamps.
* `points()` returns four feet positions. Enter at (0,.06,5.8) facing −Z. All four sites share one level and straight connections in both directions. The optional circuit passes either side of the wet well, up a continuous ramp and across the high gallery at Y 6.26, returning down the other ramp. Use three-dimensional distance for interactions and `contains(at)` for room recovery. The two decks overlap in plan.

| Key | Floor position in metres | Subject |
| --- | --- | --- |
| door | (0, 0, 7) | Return lift |
| clue | (−3.65, 0, −3.75) | Displaced shaft and brake |
| station | (2.8, 0, −3.85) | Alignment wheel and hand crank |
| vista | (4.9, 0, .35) | Both galleries and moving orbits |

Use `room.global_transform * room.lens(key)` at 50° vertical for each observation. On station the axis is parallel to the camera, preserving a true circle in pixels. At 960 × 540 the hand projects around (350,204). At a different size use the projected centre of `Room.FACE + Vector3.BACK * .334` and preserve the aspect ratio. A pixel offset `d` from this centre corresponds to `fposmod(atan2(d.x,-d.y)*8./TAU,8.)`. The scene itself has no input, overlays or labels.

The clue lens is just high enough to clear the brake pivot even if a pilot remains on the marker. The vista looks along the upper bridge from the west landing. Both orbits, the dial, the twin falls and the open sky share the frame. For an additional front view from the entrance, place a 50° camera at (0,1.15,9.82) with +.198 radians of pitch. The `meridian` check uses this alignment.

## Source and rebuilding

All geometry is authored for this room with the existing Lantern, Anchorage and Echo Orchard foundries. The kit uses the existing quay grain and pad emblems. The ornament orientation, pitched edges, carrier shafts, ramp inclines, front windows and pressure stops are in metres.

| File | Responsibility |
| --- | --- |
| bronze.py, walks.py | Common ironwork, flight of the ramps, supports, return lift, collision schedule and glazed water trench |
| arcade.py | Two circular galleries, radial clerestory, lanterns and three roof profiles |
| dial.py | Involute gears, enamel scale, pointer, observation clip, cradle, calipers and water gauge |
| skyworks.py, raceway.py | Armillary, celestial bodies, axle supports, two paddle wheels, sluice and bent water curtains |
| bake.py, glaze.cpp, pack.gd | One mesh per moving assembly, short-range vertex occlusion, dual-height floor lighting and native mesh LODs |

Run from `experiences/ship-home` with Python 3, a C++17 compiler and Godot 4.7.2.

```sh
GODOT=/path/to/godot bash tools/copper_drive/rebuild.sh /scratch/fresh-drive
```

The command creates an isolated headless packing project. A fresh directory outside Git is required. The compressed resources in `ready/` correspond to `assets/frontier/copper_drive/`. Optional part names after the path select a smaller bake. Selecting one fixed member of the light bake includes the other five automatically.

## Checks

Run `res://tests/frontier_copper_drive.gd` in a disposable stage with the avatar SDK and imported island texture. Use headless GL compatibility and fixed 60 Hz for deterministic motor steps. The check uses the actual Atlas orreries at EG–0097 D, EG–0013 C and EG–0018 C with varied drive states.

For an optical check, use `res://tests/frontier_copper_drive_views.gd` under GL compatibility at 960 × 540 with `FRONTIER_SHOTS` set to a scratch directory. Select individual names after `--`. The `sky` baseline is automatic.

* `entry meridian approach clue station turn relief fixed` covers the lower court and controls.
* `vista well return ramp transit bridge` covers both galleries.
* `fault bypass repair` uses the same camera to compare different water conditions.
* `reed prism` visits two additional real Atlas addresses with contrasting architectural recipes.

These fixtures use local visit poses. The host owns the complete field transition, the character, the menus and commitment of the repair.
