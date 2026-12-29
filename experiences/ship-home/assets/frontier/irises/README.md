# Flowering banks

Original Egregore geometry, pigments, folded poses, contact masks, shaders
and tools. GPL-3.0-or-later. No external models, photographs or fonts.
All seven resources are generated locally. The terrain supplies the same
fine grain and canopy shade that the rest of the island uses.

| Habitat | Four arrangements | Sculpture source |
| --- | --- | --- |
| Reed marsh | Bearded flag, paired marigolds, emerging sword fan, blue twins | [Marsh](../../../tools/irises/marsh.gd) |
| Hollow fen | Pendant lamps, bead spike, low anemone, turquoise bells | [Marsh](../../../tools/irises/marsh.gd) |
| Orchard | Briar rose, hips, pinnate runners, ivory pair | [Grove](../../../tools/irises/grove.gd) |
| Amber grove | Ribbed paper lanterns, wine asters, bronze fronds, umbrella fruit | [Grove](../../../tools/irises/grove.gd) |
| Ochre mesas | Flowering paddle tree, two poppies, fruiting pads, straw spray | [Dry slopes](../../../tools/irises/dry.gd) |
| Ash caldera | Torch ginger, ember berries, striped rosette, golden twins | [Dry slopes](../../../tools/irises/dry.gd) |
| Glass reef | Fluted shell fans, pearl orchids, fan nursery, curled frond | [Reef](../../../tools/irises/prism.gd) |

Each [sprig](../../../tools/irises/sprig.gd) is drawn in metres. A single
half-float vertex table stores two poses, articulation and linear colour.
The [vertex shader](../../../shaders/irises/blossom.gdshader) unfolds each
flower along its own axis. Fen, reef and caldera crowns open toward dusk.
The wind bends tall stems with a phase lag up the shoot. Rain cups the
petals and adds glints along the folds. A [second pass](../../../shaders/irises/shade.gdshader)
uses four channels of baked, low-leaf occlusion at the same root angle.

## Field contract

Mount [Meadow](../../../scripts/irises/meadow.gd) once on a distant
island as an identity child of FrontierField, after Underfoot and Littoral.
The field supplies the **global** camera position during outdoor updates.

```gdscript
var meadow := Meadow.new()
field.add_child(meadow)
meadow.mount(field)
# On each outdoor step, before the slower lighting update
meadow.stir(camera.global_position, dt)
# Optional, once the pilot has heard both local springs
meadow.awaken()
```

The last call opens the second set of flowers over 4.3 outdoor seconds.
It is safe to repeat. The game owns the aquifer state. No save, collision,
controller, navigation, terrain or borrowed landmark changes are made.
The node and its survey disappear with the field.

[Beds](../../../scripts/irises/beds.gd) use the existing planting lattice
and shoreline crossings. The two mature forms compete according to
moisture, elevation, exposure and slope. An 8 m cell may carry a loose
colony of up to five. In sparse caldera cells, a low line of torch
ginger can take root on the exposed shoulder of a gully. It follows
the contour across the slope, with the tallest bloom on a broad face.
Every plant follows the visible triangle, including
the 28 mm gap under the walking surface. The approach, village, summit,
lookout, spring, stakes, tree trunks, rocks and vents have clearances.
[Corridors](../../../scripts/irises/corridors.gd) additionally protect the
current walking routes and the accepted path to a relocated ship.

The pool holds at most 144 plants and 144 nearby cells. A camera move of
3 m updates the selection. Each call can develop at most four new cells,
checking a soft 810 µs allowance between them. Distance presets give 22,
31 and 38 m reach. Ground cover changes the subset of the same sites.
A stationary, settled camera only needs the visit clock and light inputs.
Both batches are hidden when empty. The vertex stage rejects distant or
off-camera crowns before fetching their data. One surface submits up to
248 triangles per plant, plus two triangles in the soil contact batch.

## Reproduction

Use Godot 4.7.2 in an isolated staged project with the avatar SDK,
`tools/irises` and tests present. Supply an existing output directory
outside the worktree. An optional list of habitat names after the
directory limits the bake.

```sh
godot --headless --rendering-method gl_compatibility --path "$SHIP" --script res://tools/irises/bake.gd -- "$OUTPUT"
godot --headless --rendering-method gl_compatibility --path "$SHIP" --script res://tests/frontier_irises.gd
godot --headless --fixed-fps 60 --rendering-method gl_compatibility --path "$SHIP" --script res://tests/frontier_irises_views.gd -- reed,steppe,fen
IRIS_SHOTS="$OUTPUT" godot --rendering-method gl_compatibility --audio-driver Dummy --resolution 960x540 --path "$SHIP" --script res://tests/frontier_irises_views.gd -- reed,steppe,fen wide=reed motion=fen close=steppe
```

[The shelf fixture](../../../tests/frontier_irises.gd) checks independent
ground contact, clearance, pose bounds, quality changes, repeated visits
and pool limits. [The field fixture](../../../tests/frontier_irises_views.gd)
selects naturally occurring colonies, checks a reversible approach with
the walking sweep and measures the physical floor and sightline. Headless
mode walks the last segment with the real pilot motor. The GL run saves
matched images with the garden present and hidden, requires pixel-identical
restoration and counts draws. The optional detail lens stays at the same
standing eye. Add `host` to require the actual field hook. Without it a
standalone test may attach the module to the same field for review.

For the off-pad arrival, include `bison` in the site list. The
[ridge fixture](../../../tests/frontier_irises_bison.gd) recreates the
manual unassisted landing on EG–0167 B, checks the actual accepted bends
and boarding envelope and uses the walker camera on the locked lift.
It requires a clear ray to a plant within 12 m in the middle 80% of
the frame and at least three clear rays within 20 m.
The shelf test includes the 79 m bench on 4B and a cut from high above it.
For that same area with full vegetation, add `cape` after the site list
when `fen` is selected. The camera crosses from the low hollow to the
high shelf in a single update.
