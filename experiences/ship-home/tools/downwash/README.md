# Off-apron downwash

The four sockets disturb material just above their contact triangles during
vertical flight. The existing island drives the palette, wind and rainfall.
A glass reef sheds facets, a caldera sheds charred scales, and the marshes
shed reed heads or wet husks. The orchard has winged seeds, the amber grove
has curled leaves and the steppe has split straw. None are pickups.

## Source and provenance

Original Egregore work, 27 December 2026, GPL-3.0-or-later.
[`matter.gd`](../../scripts/downwash/matter.gd) is the source for all seven
hand-defined silhouettes, their folded spines, companion grains, the two
sheets of fines and the colour recipes. It constructs one small indexed mesh
at acceptance. [`runout.gdshader`](../../shaders/downwash/runout.gdshader)
shapes the rolling fines and spins and settles the fragments. It samples the
existing shared [procedural sky noise](../../scripts/field_noise.gd) for
breakup. There are no imported models, external textures or generated asset
files to redistribute.

## Lifetime

After successful `kit.build`, add [FrontierDownwash](../../scripts/frontier_downwash.gd)
under the new kit. Call `wash.build(v, ground)` before the site selector
discards its height index. In `pose_hull`, call `wash.tick(progress, rising)`
after `legs.tick(dock)`. Pass the raw approach fraction, 0 aloft and 1 seated,
decreasing on departure. Also call `wash.tick(1., false)` from `settle` for
instant landings. The field owns teardown. Leave the regular apron alone.

[`paths.gd`](../../scripts/downwash/paths.gd) samples the real ground in
field-local metres, lowers the visual paths by the same 28 mm as the island,
and rejects bad relief, water and missing samples. The track tangent stores
the slope. Three intermediate samples restore local curvature in the shader.
The animation follows vertical clearance, the pressure at each leg and
the directional shot clock. No private clock, physics edits, retained survey,
per-frame instance uploads or screen reads are required.

## Cost and quality

The render node uses one instanced draw, with shadows disabled. Each
instance combines a few low sheets of moving fines with three separate
ballistic trajectories. Reduced, Normal and Full inspect up to 7, 14 and
20 radial tracks per foot respectively. Each candidate costs at most
11 height queries, once during acceptance. The accepted paths supply
at most 28, 56 and 80 visible instances. The largest variant has 33
triangles per instance. A change to a higher setting can release extra
clumps along surveyed paths without retaining the height index.

The existing particle setting controls density. Flight effect intensity
controls opacity. Zero gain or an Off value hides the draw, as do a
locked kit and both ends of the shot. There is no new setting or UI.

## Local checks

Use a staged game and an isolated user directory. The test mounts the real
Atlas islands and verifies the two exteriors, ground contact, pressure,
increasing motion time in both directions, settings and skipped shots.
The quality test extends it with counted surface reads, mid-flight
changes, night lighting, wind and a passing shower.
The gallery renders the field camera and visor. The separate `detail` shot
looks at one shoe. Append `portable` after the shot list to apply the
game's Portable Low profile in memory without touching preferences.
The optional `down` and `up` sequences use 24 samples/s.

```sh
"$GODOT" --headless --rendering-method gl_compatibility --fixed-fps 60 --path "$STAGE" --script res://tests/frontier_downwash_quality.gd
FRONTIER_SHOTS="$OUT" "$GODOT" --rendering-method gl_compatibility --audio-driver Dummy \
  --resolution 960x540 --path "$STAGE" --script res://tests/frontier_downwash_views.gd \
  -- autumn,ember approach,lift,low,detail,settle,depart,landed,away
```
