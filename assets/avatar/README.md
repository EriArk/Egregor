# Shared Trainer avatar pack

## Sundress revision 22

The Pier 03 double skirt replaces the original `sundress` and
`sundress-skirt` meshes. Existing appearances, slot rules and dye roles
stay valid. The complete outfit uses `shirtColor`. The separate skirt
uses `shortsColor` and can be combined with the unchanged `sundress-top`.
Both share the same folds, inset ribbon, rolled edges and motion masks.
The fitted upper retains its existing skin and shoulder corrections.

The SDK pose clips include knee lift for native playback. After movement
and IK, the Godot garment layer responds to the palms, knees and heels in
pelvis space. A gentle ripple runs on the GPU. The compatibility fallback
keeps pose and movement response and lets the cloth settle at rest.

To reproduce, use a pristine revision 21 pack from `47cb70ef` and an
independent writable copy of it. Run
`python3 tools/avatar/orchard_sundress.py "$source21" "$pack"` with NumPy,
SciPy and Pillow. Run the face, eye and collection checks documented in
[the SDK](../../sdk/AVATAR.md). For each cut run the Godot
`tests/garment_motion.gd` check with its resolved descriptor and
`--valance`, then repeat with `--cpu`. Regenerate the two icons with
`tools/avatar/render_clothing.gd` and the ship atlas with
`package_ship_garments.wardrobe_icons()`.

## Wardrobe revision 16

The original denim breeches keep their profile ID and tint. The higher-cuffed
women’s cut is a separate bottom with the same dye channel. Both are available
to every character. Both racing helmets now carry fitted versions of the four
existing hairstyles.

To rebuild the shipped wearables, run `tools/avatar/fit_racing_helmets.py PACK`
and then `tools/avatar/finish_wardrobe.py PACK` on the revision-15 or revision-16
pack. The finishing step reads the retained collection masters. The new denim
cut uses the shared jeans pattern with its own hem and cuff heights. Render the
changed catalogue icons from the finished pack with the Blender script
`tools/avatar/render_wardrobe_icons.py -- --items ITEM ...`.

[Denim in motion](../../docs/evidence/wardrobe-20261120/breeches.jpg) ·
[Helmets and clothing details](../../docs/evidence/wardrobe-20261120/wardrobe.jpg)

## Eye fitting in pack revision 12

The prepared face blends the former painted eye relief into the cheek and
forehead. Both lids follow one aperture per style and use the existing skin
palette. Its tapered lash and iris placement follow the neutral anime reference. The original head reference, eye choices, iris artwork and animation
controls remain available. To rebuild from a revision 10 pack, run
`python tools/avatar/fit_eyelids.py SOURCE_PACK NEW_OUTPUT_DIRECTORY`.
[Render comparison](../../docs/evidence/2026-11-20-avatar-eyelids/README.md).

## Garment fitting rule

The approved body contains a baked shorts underlayer. Its hems, seams and other
small clothing details must not be copied into longer outer garments. Keep the
approved mesh as the skin/corrective donor; build a separate fitting guide for
the affected band with [`fitting_surface.py`](../../tools/avatar/fitting_surface.py).
Recompute guide normals before the fabric offset and do not project that offset
back onto the original hem. Paired smoothing preserves volume; ordinary repeated
Laplacian smoothing can shrink the garment into the body. Check the exported
contour, body clearance and animated poses, including front and side views.
The golf collection's [`validation.json`](collections/golf-v1/validation.json)
records bounded section checks; this does not imply universal collision handling.

**28 October: golf collection prepared for art review.** Ten separate wearables,
including socks, shoes and headwear, share the existing rig. The skirt uses the
body's existing shorts. [Models, Blender source and review](collections/golf-v1/README.md)
are kept outside the live revision-6 pack; wardrobe/SDK slot integration and
device installation are not part of this authoring delivery.

**28 October follow-up: runtime revision 6** reduces irises to 78%, adds a
cat smile and half-lidded expression, closed arcs and cartoon squint/heart/shock
eyes. All 14 IDs remain; round/almond now use separate modular eye surfaces.
Open mouths include teeth. There are 9 mouth poses and 14 expressions; the
[new review and evidence](../../docs/AVATAR_CARTOON_20261028.md) supersede the
revision-5 appearance below. Retained approved source files are unchanged.

**28 October: runtime revision 5** adds the shared facial rig: eight mouth poses,
nine expressions and four transient reactions. The procedural source is
[`build_expressions.py`](../../tools/avatar/build_expressions.py); the
[authoring and check record](../../docs/AVATAR_EXPRESSIONS_20261028.md) distinguishes
this new work from the approved originals below. Those editable originals are
unchanged. Revision 5 needs the matching updated resolver and SDK presenter.

The corrected **standalone base body**, without wearable clothing, shoes or hair,
is [`approved/base-body/trainer-body.glb`](approved/base-body/trainer-body.glb).
Its [Blender source and verification](approved/base-body/README.md) preserve the
approved smaller head and shorts repair. This is the original corrected body;
the separate eye-ready face revision is documented alongside the eye components.

**27 October: runtime revision 4** imports these approved body, tank, hair and eye
assets into the shared resolver. The authoring files remain separate; see
[the current SDK contract](../../sdk/AVATAR.md#approved-art-pack-revision-4-27-october-2026)
for all fourteen eye IDs, palette handling and legacy-profile compatibility.

The owner-approved 26 October authoring revision is preserved separately in
[`approved/2026-10-26`](approved/2026-10-26/README.md): an original thin-strap
sports tank, editable Blender source, and a head/hair scale of 0.92. Runtime
revision 4 includes it, the corrected shorts seam, the approved
[anime hairstyles](approved/2026-10-26/anime-hair/README.md) and
[12 chibi eye variants](approved/2026-10-26/chibi-eyes/README.md).
The downloaded tank below belongs only to historical runtime revision 3; its
geometry was not used for the current tank.

TrainerOS owns this pack. Games load a resolved character through
[`avatar.local`](../../sdk/AVATAR.md); they do not redistribute a copy in each
game. The owner authorized adding the prepared models to this repository on
24 October 2026. Intermediate sculpting files are not included.

This art is separate from the GPL source-code license. Inclusion is not a blanket
GPL relicensing of third-party meshes. The pack is still undergoing visual and
redistribution review, not a final public asset library.

| Component | Source / attribution | Changes |
| --- | --- | --- |
| Body, round/almond face | Owner-created AI-generated body, based on an image generated for the owner by the assistant; origin confirmed by the owner on 3 November 2026 | Approved head scale 0.92 and shorts seam repair; skin and 46 correctives retained; sparse packing, face patches, palette masks |
| Swept hair | [Anime Hair 19](https://sketchfab.com/3d-models/anime-hair-19-b0a497ba4aad4b9aadb37a60b7a6c24a), neutralize, CC BY 4.0 | Fitted, simplified, recolorable, head binding |
| Ponytail | [Anime Hair 17](https://sketchfab.com/3d-models/anime-hair-17-bb43ed9ad59c4216a09c89557fdf0ee4), neutralize, CC BY 4.0 | Fitted, simplified, recolorable, head binding |
| Crop / bob | [Anime hair style 20](https://www.cgtrader.com/free-3d-models/character/man/anime-hair-style-20-female-character-hair) and [Anime hair style 14](https://www.cgtrader.com/free-3d-models/character/woman/hair-anime14), only3dstock, CGTrader Royalty Free License (no AI); owner-supplied Hair Anime20.fbx / Hair Anime14.blend | Fitted, simplified, recolorable, head binding |
| Historical tank (revision 3 only) | [Tank Top](https://sketchfab.com/3d-models/tank-top-d6b2561de39f423f9c7a2e7944485beb), Shift4cube / Mohan M, CC BY 4.0 | Loose fitting, reduced polygons, skin/corrective binding; source garment openings retained |
| Current sports tank / modular eyes | Owner-approved original authoring | Separate fitted tank and 12 eye pairs; shared rig and palette |
| Facial rig / mouths (revision 5) | Original procedural geometry and morph authoring for TrainerOS | Eight mouth poses, eye/brow expressions; visual owner acceptance pending |
| Flip-flops | [Flip Flops](https://sketchfab.com/3d-models/flip-flops-ac0eaae976a545caa52908e977f59ae0), Remie07, CC BY 4.0 | Simplified soles, fitted and mirrored pair, rebuilt straps, foot binding |

[CC BY 4.0 terms](https://creativecommons.org/licenses/by/4.0/) apply only to the
components explicitly marked CC BY above and their adaptations. No endorsement
by their authors is implied.
The body origin above is an owner statement, not an independent audit of an
unnamed generation service. On 3 November 2026 the owner supplied both CGTrader
links above; their author and displayed licence were checked on the product pages.

[CGTrader terms](https://www.cgtrader.com/pages/terms-and-conditions), definition 8,
sections 21A, 21B and 24, distinguish incorporated software use from standalone
model redistribution and require reasonable safeguards against extraction.
The No AI variant prohibits model-training use. These meshes are not GPL/CC assets.
The earlier loose GLB/BLEND delivery is superseded in new CMake installs by TAV1
resources with in-memory readers; see [the storage/SDK contract](../../docs/AVATAR_RESOURCES.md).
Original private source assets are retained. This is not blanket asset/license clearance;
the source question is resolved, but the release's redistribution review stays open.
Keep the approved originals intact; this record does not authorize deleting files,
rewriting repository history or changing the accepted hairstyles.

`packs/trainer-avatar-1/manifest.json` contains source and output hashes, rig,
palette/material roles and action mapping. `template.glb` is the shared body and
wardrobe; the other files are face patches and color atlases. Authored runtime
outputs and per-profile caches belong in user data, never in game packages.
