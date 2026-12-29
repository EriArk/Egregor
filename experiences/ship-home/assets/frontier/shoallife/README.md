# Shoals of the distant Frontier

Original Egregore miniature meshes, shaders and recipes, 27 December 2026.
GPL-3.0-or-later. Each island loads one compressed mesh for the visit.

| Habitat | At the surface |
| --- | --- |
| Reed | Brass sides and dark bars, a quick forked tail and fluttering pectorals |
| Orchard | Rose and ivory carp with longer lobes on the caudal fin |
| Autumn | Deep orange backs with a wide, pale fan and trailing gold marks |
| Fen | Blue lantern fish with paired whiskers and luminous flecks along the back |
| Prism | A blue cuttlefish with a line of moving turquoise light on either side |
| Ember | A dark mantle banded in amber, warm edges on the swimming ribbons |
| Steppe | Pairs or trios of basking terrapins with sunlit scutes and green paddles |

The [field attachment](../../../scripts/shoallife/shoals.gd) is a Node3D
child of FieldLanding. Add it after Littoral and Underfoot and call
`build(field)` on the island, then `tick(dt, camera, local_feet)` during the
outdoor visit. Feet are relative to the field. A missing pilot can be
represented by Vector3.INF. The host can call `awaken()` when both springs
have been heard. It brightens the markings and brings the animals slightly
nearer the bank. Repeating the call is harmless. The node never reads or
writes a player profile.

[Bank selection](../../../scripts/shoallife/banks.gd) reuses the original
shore segments and the upper terrain already held for planting. Each
potential bank needs a dry standing surface, room inland and a clear
swimming pocket beyond the foam. A sweep against the actual depth contour
includes short diagonals through a cove. Closed pockets, the hanging lip,
the district, lookout, landing, existing lilies, clustered leaves and
mineral rafts are excluded. The reserve covers the moving bodies. Small
ripples can travel beyond it.

[School motion](../../../scripts/shoallife/school.gd) follows a curved
feeding route. Each follower takes the turn a little later, banking
inwards. Approaching feet send a short acceleration and dive through the
group. Standing still lets it return. The visit clock controls motion.
A camera cut only changes the visible group.

The lagoon is opaque. In [the skin shader](../../../shaders/shoallife/skin.gdshader)
the upper body retains its height while submerged points are projected to
the water along an approximate refracted sight line. Depth, angle and the
local ripple texture attenuate the submerged colours. The animal leaves
a [curved wake](../../../shaders/shoallife/wake.gdshader) with a short
spreading ring and a soft contact shadow. Both use the field light filter.
No water replacement, depth or screen copy, new lights, collision or
audio. There are two shared batches at most, one for the skins and one for
the water. Up to four near, in-frustum schools use at most twenty instances
in each. Invisible groups perform no individual animation.

## Reproduce

Use a separate SDK-prepared copy of the game with the
[recipe folder](../../../tools/shoallife/) present. Supply an existing
output directory and compare two independent runs before replacing the
seven resources.

```sh
godot --headless --rendering-method gl_compatibility --path "$SHIP" --script res://tools/shoallife/bake.gd -- "$OUTPUT"
```

The [survey test](../../../tests/frontier_shoallife.gd) covers the
upper and submerged triangles, motion envelope, separation and culling.
The [field test](../../../tests/frontier_shoallife_views.gd) checks
each selected dry bank and its sight lines. Run it headlessly at a fixed
60 Hz to check short lift approaches where the existing landing and trail
queries permit one. With GL, set `SHOAL_SHOTS` to a private output
directory and append `-- reed,ember,steppe,fen motion=reed,ember`.
The control hides only this node and checks a byte-identical restore.
The optional `host` argument requires the integrated attachment.
