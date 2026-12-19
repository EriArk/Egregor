# Optional Godot character movement

The Godot SDK includes `character_motor.gd`, `avatar_locomotion.gd`, `limb_ik.gd` and the CC0
[Quaternius animation pack](godot/animations/provenance.json). Bazaar consumes the
same files under `addons/traineros`; it no longer owns a private retargeter.
No host API change, online account or bundled personal avatar is required.

## Integration

Copy all three scripts and the `animations` directory alongside the existing avatar
client/presenter. Create a motor, add it to a `CharacterBody3D`, then call
`motor.bind(body)` once. Set its speeds, height and radius before binding. The
body's origin is at its feet; Y is up and units are metres. The motor creates its
capsule. Do not also create a second character capsule or call `move_and_slide`.

From the body's physics callback:

```gdscript
motor.step(delta, camera_relative_direction, sprint, crouch, jump_pressed,
           controls_enabled, walk)
# Actual velocity after collisions, not input magnitude, drives the animation.
motion.advance(delta, motor.actual_speed, controls_enabled,
               motor.crouched, body.is_on_floor(), motor.gait)
```

Map raw left-stick input once with `TrainerCharacterMotor.stick_direction(raw)`.
Its default radial inner dead zone is 18%; the outer dead zone is 20%, so full
speed is reached at 80% travel. The remaining range is linear, with diagonal
magnitude capped at one. Do not apply another magnitude/dead-zone multiplication.
Both thresholds can be supplied explicitly; this helper does not change camera input.

`direction` is a horizontal world vector of length 0–1. The caller owns key/pad/
touch mappings, camera, permissions, networking and spawn/respawn. Full input
runs; a light stick walks. `walk` forces walking and `sprint` requests sprinting.
Crouch takes precedence. Resolved travel up to 2.4 m/s selects the walking clip;
partial input no longer plays a running clip in slow motion. `jump_pressed` is an edge, not a held button. A short
jump buffer and coyote time tolerate input near the edge of a step. Crouching
changes the capsule, and standing queries clearance before expanding it. Call
`motor.reset()` on teleport or input revocation to discard velocity/buffered jumps.

Load the avatar through `TrainerAvatarPresenter.from_descriptor`. Add it under
your scene anchor before calling `motion.bind(presenter)` on a new locomotion
node. Recreate that node when replacing/revoking the presenter. Uniform anchor
scale is supported; do not alter the SDK's bones, skin or saved appearance to
change a world's scale. Retargeting validates required joints and preserves the
approved arms-down bind silhouette, fingers and shoulder helpers.

Supported states: idle, walk, run, sprint, crouch idle, crouch walk and airborne
jump. Games can also request [jetpack thrust, a grounded slide or a bullet jump](GAMEPLAY.md), each with its own skeletal clip. AnimationPlayer blends transitions once; an additional pose filter is not
applied. At bind time, stance foot travel calibrates cadence for the actual
skeleton. At runtime cadence includes uniform world scale and resolved travel
speed. Pelvis translation preserves crouch depth and walking support height. By default jog and sprint
retain the donor's flight clearance above the floor; the physics capsule remains
on the ground during the ordinary running cycle.
The world still owns gameplay: these are optional helpers, not mandatory avatar
protocol behavior. They do not replace a game's existing character controller.

## Independent facing and stride

`motor.ground_velocity` is the horizontal velocity after sliding and removing
platform motion. Its length is `actual_speed`. For a camera-facing tool, turn
the visual once, then pass the local horizontal direction as the optional final
argument to `advance`. In the SDK rig +Z is forward.

```gdscript
var travel := motor.ground_velocity.rotated(Vector3.UP, -visual.rotation.y)
motion.advance(delta, motor.actual_speed, enabled, motor.crouched,
               grounded, motor.gait, Vector2(travel.x, travel.z))
```

Omitting the direction preserves forward playback. Set `motion.compact_stride`
to true for the [Ship Home gait](../docs/evidence/2026-12-16-running/README.md).
The local player and crew share the same timing. Forward running fits the
foot path to leg length, with heel recovery, toe-off and a brief airborne
phase. The arms and legs use the same clip clock. Forward speed and facing
blend in the foot path so that sideways and reverse travel retain the
directional step. The walk and run clips align at mid-support as input
crosses the gait threshold. Collision, avatar scale and speeds stay unchanged. Use `motion.pose_at_rest("Sitting_Idle")` when
attaching to a seat and `motion.pose_at_rest()` before resuming walking.

## Optional parkour

For Y-up worlds with static scenery, add [avatar_parkour.gd](godot/avatar_parkour.gd)
and create one instance per motor. Pass world-space movement intent,
held jump, the jump edge, drop and a game-owned permission flag to
`parkour.step(motor, dt, intent, held, pressed, drop, enabled)` **before**
the normal motor step. A true result means the capsule already moved.
Reset both objects on teleport or loss of character control.

The helper tests the face, lip, standing room and landing. A jump at
a low rail can vault it. Holding jump can catch a ledge or start one
wall run. A fresh jump pulls up. Moving away or tapping drop releases
the grip. Static walls support runs of up to 0.86 s each.

Set `parkour.auto_mantle_ratio` to adjust how far above the feet a
reachable lip can be for an automatic pull-up. The default is 0.79 times
standing height. Egregore uses 0.65 so a high jump still allows hanging
from the practice wall and launching back out.

The optional final request to `parkour.step` enables combinations.
Use `wall_kick` while `can_kick()` is true, including the 0.18 s window
after release. Keep jump held to transfer once to a facing wall. Use
`air_dash` with a horizontal direction for one burst per airborne interval.
The game owns stamina and bindings. If a game charges for a move, use
`motor.started_mobility` so only accepted actions incur a cost. Egregore
allows all traversal at zero energy.

For crouch + jump while hanging, call `parkour.launch_direction(intent)`
and pass the result and `ledge_jump` request to the regular motor. This
uses the existing bullet jump and its start signal. If the player cannot
pay the cost, send `hold_grip` to parkour instead. On touchdown, resolve
damage first, then try `motor.slide_landing(intent)` before the automatic
roll when crouch is held. See [combination tests](../experiences/ship-home/tests/parkour_chains.gd).

For an SDK avatar, sample the running cycle for `wall_run` and the airborne
cycle for `vault`, `hang` and `mantle`. Apply `Parkour.pose` after behavior
and before garment correctives. See the [walker](../experiences/ship-home/scripts/walker.gd)
and [field tests](../experiences/ship-home/tests/parkour_field.gd).

## Floor contact, jumps and gestures

For uneven terrain add `avatar_footing.gd` alongside `limb_ik.gd`. Create a
footing helper and call `footing.setup(motion.target, body)` after each successful
bind. Set `motor.gait_on_surface = true` to use slope speed for gait thresholds.
Positive `slide_gravity` (m/s²) and `slide_steer` (radians/s) enable grade response
and steering respectively. The defaults keep the original slide.

After the motor step, use the following sequence in the physics callback.

```gdscript
var vertical := -motor.landing_speed if motor.landed else body.velocity.y
motion.advance(delta, motor.surface_speed, enabled, motor.crouched,
               body.is_on_floor(), motor.gait, local_travel, vertical)
footing.apply(body, delta, motion.current, motor.radius)
```

The optional vertical input enables takeoff, airborne and impact phases. The
footing pass uses two short floor traces and a two-link solve. It expects an
upright character with a uniform visual scale. Skip it for mounted and seated
poses. Reset `motion.reset_air()` and `footing.reset()` on teleports.

Call `motion.gesture()` for an interaction or `motion.gesture(true)` for a pickup.
These gestures yield to movement. A game can cancel them with
`motion.cancel_gesture()`. Keep item ownership independent of pose playback.

## Optional body language and joint correction

Copy `avatar_behavior.gd`, `avatar_correctives.gd` and `limb_ik.gd` next to the
presenter and locomotion scripts. After binding an OctoFox rig, initialize once.

```gdscript
var behavior = preload("avatar_behavior.gd").new()
motion.balance_joints = true
behavior.setup(presenter, motion.target)
equipment.animate_switches = true
```

Use one instance per avatar. The optional joint pass shares trunk bending between
spine and chest, counters shin roll at the ankle and limits wrist and forearm
twisting. The original skin, bone lengths, capsule and control bindings stay intact.

```gdscript
# Before motion.advance(), if the game has a facing direction or a conversation
behavior.face(delta, world_direction, standing_still)
motion.advance(delta, speed, enabled, crouched, on_floor, gait, local_travel, vertical)
behavior.advance(delta, motion)
footing.apply(body, delta, motion.current, motor.radius)
if motion.gesturing():
    behavior.interact(motion, world_point, optional_sample)
var belt = equipment.advance_switch(delta)
var item = equipment.presented_item
if item and item.action == &"scan":
    var basis = behavior.carry_device("R", camera.global_basis, belt)
    equipment.orient_model(basis, 1.0 - belt, behavior.palm_offset("R"))
elif belt > 0:
    behavior.carry("R", null, belt)
behavior.correctives.apply(delta)
```

Call `attend(point_or_null)` for attention, `greet(eye_position)` for deliberate
conversation and `interrupt()` on movement or a competing action. The game decides
when to call `discover()` or `hurt()`. Reset on teleport or seat changes, finish
any visual switch and call `correctives.apply()` after posing a seated rig.
Logical selection changes immediately. `use_item()` finishes an interrupted draw.
Games without this opt-in retain instantaneous item replacement.

The behavior layer follows arm elevation and forward reach in chest space.
It rotates the existing clavicle to move the shoulder socket, preserves the
upper-arm direction, then updates the cap helper. Run this once after sampling
a fresh motion pose. For a hand constrained to a control, call
`reach_arm(side, world_target, world_pole, weight)` from the shared limb solver.
It sets the socket before the elbow and blends the entire chain into contact.
The general two-link `reach` remains available for legs. Native animation clips
already carry clavicle rotation and need no second shoulder pass.

The corrective pass samples the avatar's own pose and morph tracks once at bind.
It matches local arm, elbow and thigh directions after IK and sends the same
weights to matching body and garment targets. Unknown shapes are ignored.
The compatibility path reuses the presenter's per-instance CPU weights, quantized
in 0.05 steps and refreshed at most 20 times per second during continuous movement.
Native AnimationPlayer clips drive their own tracks, so skip this pass when playing
them directly. The SDK tests `behavior.gd` and `retarget_body.gd` accept the same
`--descriptor` argument as the locomotion test.

## Bazaar tuning and verification

Bazaar uses a 1.8× visual anchor and a 1.8 m standing capsule. Walking is 1.5 m/s,
normal running 4.4, sprinting 6.2 and crouch walking 1.05. NPC bounding heights
range approximately 1.41–1.66 m, below the visitor; the stall canopy remains 2.23 m.
The original stall model and size are preserved. No profile asset was rescaled.

`godot --headless --path sdk/godot --script res://tests/character_motor.gd`
checks stopping, walking/running/sprinting, crouch clearance, jump/landing,
wall-blocked velocity, disabled input and the linear inner/outer stick zones. `tests/locomotion.gd` takes a synthetic
`--descriptor=/absolute/path.json` and `--output=/absolute/report.json` and checks
seven states over complete cycles, reference silhouettes, unchanged bind data,
finite rotations, shoulder helpers, lowered crouch pelvis, support feet and both
stance/flight phases for jogging and sprinting.

For compact forward runs, the pelvis pitches back relative to the donor pose.
Counter-rotation at each thigh preserves foot placement. The neck compensates
part of the change to keep the gaze forward. See the [side views](../docs/evidence/2026-12-16-posture/README.md).

The compact runner also steers the elbow and wrist along separate narrow
lanes relative to the rig's leg length. The opposite foot sets the swing phase.
For seat transitions, call `avatar_transition.gd`'s `capture(model, motion)`
before moving the anchor, fit the destination pose, then call `begin(entering, lying)`.
The transition affects presentation only. The motor's optional `bullet_exit_speed`
enables deceleration during a leap. Leaving it at zero preserves constant speed.
[Motion samples](../docs/evidence/2026-12-16-movement/README.md).

For [ground transitions](../docs/evidence/2026-12-16-transitions/README.md),
pass measured speed as the optional third argument to `behavior.advance`.
The added braking and turn poses never steer the capsule. A ground sample
uses `behavior.interact(motion, target, prop, true)` after foot contact.
For a vehicle, pass the world position of the running board as the third
argument to `transition.begin` after choosing a safe dismount point.
Call `motor.roll_landing(intent)` on the landing tick after resolving damage
to opt into a moving recovery. A failed clearance check preserves the normal
landing. It uses the existing roll gait and requires no additional network event.

These are controller/pose checks, not physical handheld gamepad acceptance.
Terrain-specific two-foot IK, stairs, network prediction, swimming, climbing and
combat are not supplied by this increment. The single support-height correction
is not full foot locking on uneven terrain. Original clip sources and CC0 terms
are retained with the animation asset.
