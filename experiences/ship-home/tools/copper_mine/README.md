# Copper Gardens · mine

The headframe, cage, winch, returning car, pump, gauges, deck, portal and survey equipment are original measured parts in metres. The authoring helpers extend the existing Reed ferry workshop for its pressed panels, tubes, swatches and rivets. No external models or textures are needed. Runtime rock and water use the existing geode grain and indexed surface builder.

## Mounting

Add an instance of `res://scripts/copper_mine/scene.gd` to the field first. Call `build(spec)`, then apply `FrontierField.layer` to the completed subtree. Supply the floor layer in `spec.layer`. The four feet in `points()` share a level apron. Spawn at (0, 0.06, 5.8) facing −Z. The clue, station and vista transforms returned by `lens(key)` use 50° vertical FOV. Multiply by the scene's global transform once for a world camera.

Call `tick(dt, eye, pose)` from the host with a scene-local eye. Pass the current state on entry, including when dt is zero. Skip it while paused. The first tick places a previously dispatched cart at the adit. Subsequent departures roll across the trestle once the lift has locked at rail height. Changing the host state reverses the motion. Detaching and freeing the instance needs no extra cleanup.

The clue reads from the bottom up. There are `notch + 1` lit stripes, distinct from the moving float. The pointer starts at twelve o'clock for index zero and turns clockwise in eighths. The sight column follows water while the crank and pressure needle respond to effort. The temporary circuit has amber unions and a visible return jet. The permanent circuit lights green. Research adds a telescope, sample cores and a survey sweep. Steward access adds a barrier, derrick and two strapped ore bins. These are visual states only.

## Authoring

Use a separate prepared Ship Home project with the SDK present and an isolated output directory. Copy `tools/copper_mine` and `tools/pier03/ferry/atelier.gd` into that stage. Run the following there under the local test limits with Godot 4.7.2.

```sh
MINE_BAKE=res://assets/frontier/copper_mine "$GODOT" --headless --rendering-method gl_compatibility \
  --audio-driver Dummy --path "$STAGE" --script res://tools/copper_mine/bake.gd
```

An optional list after `--` rebuilds only the named assemblies, for example `-- head wheel`. Each compressed resource contains one material-free indexed surface with a stable UID. UV carries roughness and metalness. UV2 carries a finish number plus emission, sequence or stripe index. Reuse a part at its authored pivot with the local works material. Keep dimensions shared with `scripts/copper_mine/survey.gd`. The heads and crew stations are alternatives. The moving parts are separate to keep all rigid bearings aligned without rebuilding geometry.

## Focused checks

In the same isolated project, use the same headless settings with `--fixed-fps 60` and each test script in turn.

- `res://tests/frontier_copper_mine.gd` checks the chart, poses, sight lines, mechanism travel, layout and active mesh limits.
- `res://tests/frontier_copper_mine_walk.gd` checks floor contacts, two-way capsule sweeps, the entrance camera and continuous walking with the stock field motor.
- For a short visual pass, use a separate Xvfb compatibility display at 960×540 with `MINE_SHOTS` pointing to a private directory. Run `res://tests/frontier_copper_mine_views.gd -- 96E-entry 96E-clue 96E-pump 96E-reveal`. Additional poses include idle, bypass, load, dispatch, face, guard, return and night. The numeric prefix is the zero-based region index followed by its chart letter. The fixture uses the real biome light and an anonymous pilot against a flat sky.
