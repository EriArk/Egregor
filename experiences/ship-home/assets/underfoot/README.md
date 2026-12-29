# Underfoot

Original Egregore artwork and code, 27 December 2026. The models, baked
geometry tables, contact maps, relief tile, shaders, recipes and tests
are available under GPL-3.0-or-later, like the game. No downloaded assets or image
sources were used. Runtime lighting also samples the current island's
existing ripples and canopy occlusion maps. Neither is copied into these files.

| Shore | Specimens | Source |
| --- | --- | --- |
| Ash caldera | Split clinker, glass blister, peeling cinders | [Minerals](../../tools/underfoot/mineral.gd) |
| Glass reef | Hollow geode, stone rose, mica scales | [Minerals](../../tools/underfoot/mineral.gd) |
| Ochre mesas | Spiny rosette, foxtail awns, sandstone chips | [Minerals](../../tools/underfoot/mineral.gd) |
| Orchard | Flowering and budding wood sorrel, fallen shoot | [Groves](../../tools/underfoot/grove.gd) |
| Amber grove | Lobed maple leaves, paired winged seeds, copper curls | [Groves](../../tools/underfoot/grove.gd) |
| Reed marsh | Banded horsetails, shell valves, split straw | [Marshes](../../tools/underfoot/marsh.gd) |
| Hollow fen | Gilled caps, water cups, unfurling croziers | [Marshes](../../tools/underfoot/marsh.gd) |

There are two separately modelled arrangements for each of the 21 families.
The [forms](../../tools/underfoot/form.gd) describe the silhouettes, folds,
bevels, tapered stems, painted veins, warm seams and glaze in metres.
The shared [192 × 192 relief tile](../../tools/underfoot/relief.gd) has
independent channels for chipped veins, vesicles and growth bands. Each
biome mixes them differently. Both the ink and the relief are original.

## Rebuild

Use a staged copy of the game with the avatar SDK and `tools/underfoot/`
present. Godot 4.7.2 can bake the resources without an editor. Supply an
existing output directory and optionally one or more biome identifiers.

```sh
godot --headless --rendering-method gl_compatibility --path "$SHIP" --script res://tools/underfoot/bake.gd -- "$OUTPUT"
```

Copy the seven compressed meshes and `relief.res` into this directory.
The [baker](../../tools/underfoot/bake.gd) packs each set of six into
a single mesh. The first sculpture also supplies the mesh preview.
Each pair of rows in `variants` stores the local points, gloss, pigments
and inlay strength of one sculpture in half floats. Unused triangles
collapse to points. Each RGB channel in the two rows of `contact` packs
one model's occlusion over 19 sky directions. Both textures are embedded
in the mesh. No runtime baking or import step is required.

## Placement and checks

[Field dressing](../../scripts/frontier_underfoot.gd) owns two nearby
MultiMeshes for the solids and their contact prints. Both use the same
triangle frame, range and scale. The ring covers the maximum distance plus
1.5 m of eye motion before refill. Each visit retains at most 64 cells.
Each 4 m cell has room for nine specimens, including fragments around
split Ember clinkers. The opaque material fades with screen-door coverage
and the footprint fades with alpha. Near, Normal and Far end
at 8, 10.7 and 12.5 m. Ground cover scales the population, Particles also
thins the finer pieces. Density changes preserve the retained placements.

[Placement](../../scripts/underfoot/patches.gd) reads the generated top
faces through the shelf's planting plane. The visible surface sits 28 mm
below the walking floor. A candidate's root and normal come from the
actual high-detail face. Reject the root if any corner of a surrounding
square deviates more than 1.7 mm from its plane. The headless test
independently checks the projected low points of all six shapes. Leave the landing grade, boat, stakes, future
village, lookout, boarding routes and actual yawed ship clear. A display
change or a relocated hull invalidates the selection. During manual
landings, read `parked` and `starboard` from the field's own soil for the
outer edge of its penumbra. No soil parameter is written. Nothing is added to
the borrowed island. There are no interactions, bodies or persistent records.

Run `res://tests/frontier_underfoot.gd` headlessly to check placement against
the independent landing contact query. For GL views set `UNDERFOOT_SHOTS`
to a private directory and run `res://tests/frontier_underfoot_views.gd`
or `res://tests/frontier_underfoot_lift.gd`. The second uses the descent
test's Ember request with the on-foot camera and local traveller for scale.
The captures use the game's Medium settings in memory. Add `-- portable`
to the lift test for the handheld preset on the host renderer. No device
performance result follows from a software GL capture.

The view script takes optional comma-separated island and shot lists.
For example, pass `-- ember,reed patch,quiet,slope,walk,night,detail3 portable`.
It searches natural patches near the pad and a clear cell at each site.
`slope` looks uphill at a specimen when there is a clear incline nearby.
`-before` hides both detail batches for the same view. A quiet cell can
still overlook neighbouring growth. The patch test inspects actual GL
transforms and paint across an 8 m walk, eviction and return.
