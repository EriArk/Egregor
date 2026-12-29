# Frontier waterline

Original Egregore meshes, shaders and recipes, 27 December 2026.
GPL-3.0-or-later. The wash reads the visited island's existing ripple
texture. No external assets, extra light, simulation or saved state.

The visual node belongs to FieldLanding on distant islands. Mount it beside
Underfoot before assigning the field layer. Call `build(field)` once and
`tick(coast.clock, camera)` from the outdoor part of `stir`. Its two local
materials join the field's light filter. Only the field owns the node.
Release needs no callback. The borrowed Atlas island keeps its existing
mesh, materials, obstacles, transforms and children. The existing Frontier
shoals use shader `TIME`. Their duplicate has no `flow_time` uniform. The
new foam and pieces use the outdoor visit clock so they pause together.

## Two surfaces

* [Waterline](../../../scripts/littoral/waterline.gd) selects the faces that
  cross the water or lie in the first 1.6 m below it. The
  [wash](../../../shaders/littoral/wash.gdshader) projects those faces onto
  the visible lagoon with a 5 mm depth offset. The original Y is affine in
  each projected triangle, including in channels, around small offshore stacks
  and inside a caldera. Its zero relative to the lagoon is the actual edge.
  Only the referenced corners are uploaded. A single layer prevents darker
  overlapping wedges at tight bends. Grade,
  exposure to the wind, rain and the local palette change the breaking wave.
  The material ends before the lip where the island waterfalls start.
* [Drifts](../../../scripts/littoral/drifts.gd) samples that intersection
  separately from the island generator. The reed marsh has split green pads
  and cream flowers among the existing pink lilies. The fen grows blue-green
  cups with luminous margins. Orchard blossom and fallen maple leaves collect
  in eddies. Glass fans, charcoal rafts and pale salt seams follow the reef,
  caldera and mesas. Four arrangements per habitat fit in one opaque
  [batch](../../../shaders/littoral/drift.gdshader). The unit envelope includes
  the animated excursion. Reject the dry side, ambiguous tips, narrow water,
  existing trees, stone and lily footprints, the landing grade, future
  district and lookout. Nothing can be collected, stood on or targeted.
* The water directly below a cluster darkens. A short glint travels around
  the silhouette with the wind and rain. The
  [imprint](../../../tools/frontier_littoral/imprint.gd) comes from the
  sculpture's triangle projection, softly filtered at bake time. Four
  silhouettes share one 48 × 48 RGBA texture per habitat. The wash mesh
  includes two triangles per slot. A single vec4 per slot gives it the
  same pose, scale and variant as the opaque sculpture. Empty slots
  collapse and the two surfaces taper together with distance.

The [wave phase](../../../shaders/littoral/swell.gdshaderinc) is shared in
world coordinates. Wind tips the loose edge of a leaf. Salt plates,
splintered glass and scoria follow the local bank with smaller fragments
turned across it. Pieces farther into the channel ride lower. The broken
caldera crust sits 12–39 mm below the datum at unit scale and rocks gently,
while reef and mesa fragments are almost fixed. A dark wet margin and a
brief, broken highlight meet the printed silhouette at the water.

At most one projected sheet and one nearby MultiMesh are drawn. The
MultiMesh holds up to 72 pieces of at most 144 triangles each. The
contact allowance is 144 triangles in the first draw. There are no
shadows or screen/depth texture reads. Only the nearby cells develop their
clusters. Scenery distance and ground cover select reach and density. A move
of 2.5 m refreshes the visible set. Beyond the band or while hidden, neither
material needs a running animation callback.

## Rebuild and inspect

Use an isolated, SDK-prepared game copy with the
[tools](../../../tools/frontier_littoral/) folder present. Run Godot 4.7.2
from outside the checkout with an existing private output directory.

```sh
godot --headless --rendering-method gl_compatibility --path "$SHIP" --script res://tools/frontier_littoral/bake.gd -- "$OUTPUT"
```

Optionally append biome IDs. Compare two independent bakes before replacing
the seven compressed meshes here. Each embeds a half-float table with two
rows per arrangement, local points and linear colours. Unused triangles
collapse at the origin. The first arrangement supplies a mesh preview.

* [Headless checks](../../../tests/frontier_littoral.gd) use the original
  shelf indices and independent landing and seabed queries. They also
  exercise regeneration, footprints, caps, clock, camera cuts, continuous
  movement and visibility. The headless driver discards MultiMesh instance
  data, so these compare the packed contacts with their source placements.
* [GL comparisons](../../../tests/frontier_littoral_views.gd) use a private
  `LITTORAL_SHOTS` folder. Example arguments after the script name are
  `-- autumn,reed,fen,ember near,above,detail,night,rain`. The portable Medium
  preset runs on the host. Each control toggles only this node, checks
  real instance transforms, sampled colour changes and draw counts and
  requires an identical restored frame. Append `host` to require the
  integrated mount. A single view can be selected by name, for example
  `reed-rain`. Gates, working facilities, the quay and the lookout use
  `gate,work,quay,look` on a settled site.
* Append `motion=reed-detail` to advance only the waterline clock and
  check the rewind against the original image. Optional
  `timing=reed-near,fen-detail` alternates full-frame redraws including
  readback. These figures describe the selected host renderer and cannot
  predict handheld frame time.
