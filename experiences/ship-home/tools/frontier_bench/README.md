# Workshop pressure bench

An optional dry run for a settlement's public works. Join the pipe from the
gauge to the model under glass. Each handwheel turns one quarter at a time.
A seated fitting shows a check even if the preceding pipe is dry. Water only
passes through a continuous run. The gauge counts the three seated fittings.
The works start when the pressure front reaches the glass.

The 27 layouts come from the Survey key. Returning to the same bench gives
the same starting positions. Either direction works. The shortest solution
takes three to six turns. Clockwise-only play takes at most nine taps. There
is no deadline, penalty, resource requirement or change to the Survey.

## Host contract

Attach a new instance of `res://scripts/districts/bench/bench.gd` and call
`build(plan)` with the workshop's Survey. Its CanvasLayer defaults to 2.
Add localized instructions and a Back target above it. Reserve 80 canvas
units at top and bottom on a 1280 × 720 viewport. The drawing and hit tests
scale together about the centre, preserving the aspect ratio.

* Call `select(-1)` or `select(1)` to move left or right, wrapping. Call
  `turn(1)` for clockwise or `turn(-1)` for counterclockwise. `tap(position)`
  selects and turns clockwise in one action. Pass the event's logical
  viewport position once per gesture. These calls return whether a move
  happened. The host consumes misses and suppresses duplicate touch/mouse
  events. `dial_center(i)` returns a viewport point for dial 0, 1 or 2.
* Connect `pulse(cue, db, pitch)` to the existing `ship.sound.cue` if desired.
  The host remains in charge of the sound bank and preferences.
* Call `tick(dt)` with seconds of active play. Suspend dispatch and ticks
  during Start or interruptions. Read `selected`, `aligned`, `family` and
  `solved`. The last move latches `solved` and blocks further input.
  Wait for `done` (under two seconds of play) before removing the preview
  and offering confirmation. Early withdrawal is always safe.
* Hide and free the instance on departure, cancellation, recovery or teardown.
  The caller owns eligibility, the worker alternative, confirmation, save
  and real delivery. A preview has no authority to apply a transaction.

## Art and checks

The brass case and fittings are original Pycairo drawings. Run
`python3 tools/frontier_bench/engrave.py /path/to/new/scratch` from Ship Home
to reproduce the PNGs. Retain the two texture import settings for mipmaps.
The visible handwheel parts are drawn in four orientations to keep their
window highlights consistent. The glass encloses the real landmark meshes
and craft-specific moving parts from `assets/frontier/works`. A separate
360 × 416 viewport shares mesh data, uses private materials and renders
once on mounting, then only during the final motion. The miniature and its
seal use the same family as the outdoor works. Each shows a different
response to pressure, from dropping condensate to a rising load.

Use a staged Godot 4.7.2 project with its normal SDK and isolated user
directories. Run `res://tests/frontier_bench.gd` as a headless script. It
checks the address set, all 64 possible dial positions, mixed frame steps,
both controls, hit margins, out-of-order seating, interruption and teardown.
For each craft it projects the animated vertices at 41 phases and checks
their clearance inside both the viewport and the arched glass.

For the GL fixture use `--rendering-method gl_compatibility --audio-driver Dummy`
and `--resolution 960x540 --script res://tests/frontier_bench_views.gd`.
Set `BENCH_SHOTS` to an external directory. With no arguments this covers
all 12 trades. For selected frames append e.g.
`-- loom-desk loom-open loom-turn loom-one loom-two loom-flow loom-paused loom-powered loom-done loom-return`.
Compare the two desk pictures before and after the preview. The flow and
paused frames should also match despite two seconds of paused test input.
The fixture brings the walker to a real workshop desk and drives only the
instrument. Host menus, save transactions and physical controls require
their own checks.
