# First Shift · Chartroom

The island surveyor works at a sloped chart table. Two geared arms keep a pen over the current island's headlands. On the counter the surveyor checks a radius with a small pair of brass dividers. The seal press registers the lower corner. Ink, stock and tied charts reflect the current shift.

All designs, scripts, mesh recipes, generated parts and finishes here are original work for Egregore under GPL-3.0-or-later. The builder uses the existing Pier 03 geometric primitives and Frontier native mesh packer. The survey samples Atlas Coast after landing pad grading and erosion. No external images, lettering, sampled maps or fonts.

## Mount

Add scripts/chartroom/stall.gd as a Node3D at the gallery's cartography bay, slot 1. Its local front is +Z. Leave collision and the worker with the hall and visit. Call build(spec) once and tick(0., eye_global, state) before reveal. Drive tick(dt, eye_global, state) on the active visit, skip on pause and call drop() before freeing. A second build releases the first set of resources. No shift time, progress, stock or completion is written back.

- Pass the actual AtlasRegionPlan island as spec.entry including the final land.form, land.radius and land.angle. The district supplies biome, style, layout and craft. Seed, day and light follow the gallery contract.
- Pass phase, work, stock, ready, focus, staffed and day. Paper stands on the right. The rack at left holds the exact display count of sealed rolls. Each display count spans 0 to 3. Phase 0 lowers the canvas, 1 reveals the slate, 2 exposes the empty striped register, 3 drives the pen while staffed, 4 displays the stamped chart and 5 retains the working reference sheet. The host decides whether the result can be collected.
- During travel keep staffed false even if phase is already 3. The slate stays out and the tools stay parked. On arrival the colour wash follows the pen at the supplied work fraction.
- The worker faces +Z behind the counter at (−.63,0,−.82). During staffed drawing, call Stall.hand_target(work,side) and add the palm thickness to Y. Side is the sign of stall X. Negative follows the brass grip, positive braces at (−.437,.846,−.344). The counter is .800 m high and the proof lies at .822 m. Keep resting hands above the proof between jobs.
- The four-second cycle uses normalized host time. Pen contact runs from .06 through .76. The pen lifts by .811. The seal arrives under the press at .817, strikes at .88 and clears by .943. Both tools return home at the wrap. No timer or queued callback can outlive a visit.

## Survey and motion

The chart uses all 112 sectors of the final island, including the overrides for terraced sites. A 112 × 16 RG8 strip is sampled once on build using the heights-only coast. Red encodes radius. Green samples elevation at every second or fourth real row, depending on the island. The sea threshold preserves tidal cuts and open calderas. Each projection uses the same pad offset and 0.9 northing scale. The prototype on the worker's side is turned 180 degrees to be read from the opposing seat. The plot is a generalised field chart, with no route or collision authority.

The pen follows linear segments between consecutive full-precision rim points. The elbow uses the upper intersection of the two link circles. Their lengths stay fixed at 598 and 632 mm. The 24-tooth driver and 16-tooth pinion have a 225 mm axle separation. The follower starts half a tooth out of phase. Restoring any fraction of a shift recomputes the same linkage directly.

## Build and inspect

From experiences/ship-home, supply a fresh directory outside the repository for BAKE and an isolated copy of the game for SCRATCH. Use the game's Godot 4.7.2 binary and standard Python 3. The builder runs without the editor or resource import.

~~~sh
GODOT="$GODOT" bash tools/chartroom/bake.sh "$BAKE"
mkdir -p "$SCRATCH/assets/frontier/chartroom" "$VIEWS"
cp "$BAKE"/ready/sounder_*.res "$SCRATCH/assets/frontier/chartroom/"
"$GODOT" --headless --path "$SCRATCH" --audio-driver Dummy --script res://tests/frontier_chartroom.gd
CHARTROOM_SHOTS="$VIEWS" "$GODOT" --path "$SCRATCH" --audio-driver Dummy \
  --rendering-method gl_compatibility --resolution 960x540 \
  --script res://tests/frontier_chartroom_views.gd -- terrace estuary basin hands missing ferry tracing impress waiting
~~~

The fit test uses a fresh Atlas. It checks the compressed parts, moving tools, counter and worker clearances, actual registration, host-supplied quantities and release. When the headless renderer returns an empty MultiMesh buffer and identity transforms, the fit test uses the original slot poses for all six rolls. The view test requires actual transform readback in GL. It uses plain proxy walls and floor. The three matching close shots measure visible changes at a fixed angle. Compare ferry and impress to see the desk at the same work fraction before and after arrival. Character, interaction, collision and the full gallery remain with the host.
