# Gathering · residents at supper

All new source and generated mesh resources use GPL-3.0-or-later. The lathed cup, glaze, and shoe rail are original. The joint weights in knuckles.res are derived from the existing SDK empty-hand mesh, authored in sdk/tools/chubriki/hands.gd. They use the same wrist coordinates, skin colours and triangles. Only these local actors acquire four extra finger joints. The portrait, hair, clothing, ear profile, face expression and body proportions come from the same port resident as on the platform. The lap uses the six existing apron folds from riders/guest.gd plus a separate fold for the back on the seat.

## Use

Add scripts/gathering/party.gd at identity under the room, then call build(spec). Supply spec.people in host, left, right order. Each entry has the traveller key, model, role and uniform colour already selected for that person. Supply the light and collision masks in spec.light and spec.layer. Only the standing cook has a body. The chairs own their existing occupancy.

Call tick(0., eye_global, state) when revealing a visit. Advance with tick(dt, eye_global, state) while active. State fields include guests (0 to 2), talking (-1 or seat 0, 1, 2), toast (0 lowered to 1 raised), ready and tending. Optional voiced=false keeps the gaze and silences mouth animation during a held page. Pause by skipping tick. Use party.global_transform * party.lens(seat) with a 42-degree vertical projection, KEEP_HEIGHT and near .04. The portrait reference stays still through head and wrist motion. Call drop() before freeing.

## Bake and verify

Use a prepared **scratch** Ship Home project with the matching SDK and Godot 4.7.2. Run the commands from experiences/ship-home. The cup and rail have one surface each. The hand mesh keeps the SDK skin channels and the bake expects Rig.JOINTS in their current order.

~~~sh
mkdir -p "$SCRATCH/tools/gathering" "$BAKE" "$VIEWS"
cp tools/gathering/bench.gd "$SCRATCH/tools/gathering/"
GATHERING_BAKE="$BAKE" "$GODOT" --headless --path "$SCRATCH" --script res://tools/gathering/bench.gd
cp "$BAKE"/{cup,knuckles,rail}.res "$SCRATCH/assets/frontier/gathering/"
"$GODOT" --headless --path "$SCRATCH" --script res://tests/frontier_gathering.gd
GATHERING_SHOTS="$VIEWS" "$GODOT" --path "$SCRATCH" --audio-driver Dummy \
  --rendering-method gl_compatibility --resolution 960x540 --script res://tests/frontier_gathering_views.gd \
  -- table cook left-toast right-toast side
~~~

Review the new resources before copying them back into assets/frontier/gathering. The view fixture uses synthetic addresses, the rider palette rule, two proxy chairs and an oval table with placeholder settings. Try the same plates at 4:3 and at small 16:9 resolutions. Check both ear tips, both wrists, chair clearance and the transition from the lap to the raised cup. The room host owns the final framing with service and dialogue.
