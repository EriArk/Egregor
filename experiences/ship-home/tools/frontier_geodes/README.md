# Atlas lower caverns

The [room](../../scripts/geodes/cavern.gd) is built at entry and released
with its visit. The host places it at `Cavern.OFFSET`, calls
`build(island_entry, Field.FLOOR)`, attaches any local ecology and calls
`Field.layer(room)`. Use the ordinary ShipWalker with the same floor mask
on its body and arm. Centre the arm, set camera far to 120 m and restore
both settings when leaving. The surface threshold, actions, language,
progress, map and return anchor belong to the host.

## Coordinates

Everything except the room's placement is local. Place the pilot once at
`spawn` with `yaw`. Pass the local feet to `tick`, `nearby`, `outside` and
`next_point`. The optional `illuminate` takes the surface daylight fraction.
The station keys are `exit`, `vein` and `spring`. The positions `gate`,
`vein` and `spring` are on the dry tread. Use `next_point` as a walking
bearing. Unknown targets and invalid positions return `Vector3.INF`.
Neither the guide nor the geometry moves a visitor.

The dry `trail` runs from the gate past the vein to the spring. `banks` and
`shallows` contain bed contacts. Query `ground_at(Vector2(x,z))` for nearby
roots, skipping non-finite heights. It interpolates the bed triangles
beneath any outcrops. `ceiling` points are on the roof. Wall transforms
have local +Z facing in. `ore`, `mouth`, `apertures`, `pool`, `fall` and
`lip` locate the crystal foot, exit, skylights, water surface, impact and
source. These points can drive art and sound without another terrain model.
Use `key` and an independent seed stream for additional decoration.

## Spring and vein views

After the room has entered the physics world, pass the stopped visitor's
local feet to `tick`. Sample `room.reveal("spring", u)` or
`room.reveal("vein", u)`. Advance `u` linearly from 0 to 1 over 4.8 s.
The pose eases internally. To place a camera outside this subtree, use
`room.global_transform * room.reveal(which, u)`. Inherit the field cull
mask and environment. Set `Camera3D.KEEP_HEIGHT`, vertical FOV
`Cavern.REVEAL_FOV` (56 degrees), near 0.06 m and far 120 m.

The first sample selects a short arc with sight lines to the stopped
pilot and the contact. A preview away from the station uses its centre.
The room never takes the camera, moves the pilot or changes input. The
host decides when to play, restore the visible pilot and interrupt.

## Reproduction

The generator uses the Atlas address and its habitat. The lagoon sweeps
around a cenote, the rift descends through a joint and the vault crosses a
saddle between two chambers. Rock, water and spray are three batches. All
three use room coordinates. No world fog, depth copy or screen texture is
required. Each sky cut has a physical rim, a shaft and a solid sky cap.

Use a staged Ship Home project with the SDK and imported assets, isolated
user directories and Godot 4.7.2. Keep generated project files out of Git.
The following paths are relative to the staged project.

- `tests/frontier_geode_atlas.gd` checks every island survey, dry grade,
  determinism and guidance. It checks shell edge incidence for each family.
- `tests/frontier_geode_shells.gd` assembles cavities one at a time and
  sweeps an oversized capsule along the tread. Append `-- full` to
  construct the entire island distribution.
- `tests/frontier_geode_walk.gd` drives the production motor through all
  three stations and back. Use `--headless --fixed-fps 60`. Optional
  address arguments follow `--`. For the walk or views, optionally set
  `SHIP_TEST_DESCRIPTOR` to a synthetic avatar from the native resolver.
- `tests/frontier_geode_reveal.gd` samples both arcs at the stations
  and on the two approaches, checking lens clearance, contact and pilot
  visibility, framing and continuity.
- `tests/frontier_geode_views.gd` uses the ordinary first and third person
  cameras. Set `GEODE_SHOTS` to an output folder and use OpenGL compatibility
  at 960×540. Examples of individual views after `--` include `4B-entry`,
  `5B-shore`, `6B-roof`, `7A-vein`, `8A-spring`, `8B-exit` and `14F-night`.
  For a reveal, append a percentage of 0, 25, 50, 75 or 100 to the
  contact name, for example `4B-spring-0` and `5B-vein-100`.

[paint.gd](paint.gd) bakes the original four-channel tile. Run the script by
absolute path with the staged project, then copy the generated
`assets/frontier/geodes/oxides.res` back. It stores pigment, brush grain,
stone joints and chips with mipmaps. No generator runs at startup.
