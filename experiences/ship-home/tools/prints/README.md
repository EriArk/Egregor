# Frontier footfall impressions

The relief map and both shaders are original work for Egregore under GPL-3.0-or-later. No photographs, external brushes, game rips or third-party textures are used to make the relief. The private studies use the game's existing Atlas land and water materials as their backdrop.

## Authoring

In an isolated, staged Ship Home project, run Godot 4.7.2 with `--headless --script res://tools/prints/press.gd`. Keep the generated `assets/frontier/prints/pressed.res`. This is an ImageTexture with a full mip chain. Its channels are data, so the sampler has no colour conversion.

The rig uses a single **right** soft boot. The extended inner toe, flex cuts, narrow inside waist, loaded outside edge and divided heel are built in metres from rounded contours. A seeded noise field breaks up the compressed floor and displaced grains. R and G carry the two signed relief gradients, B the loaded sole, A the rim. Negative pressure mirrors both the silhouette and the gradient across the boot. The untrimmed patch is 228 × 342 mm, including the feather and room for spilled grains. Front is local −Z.

## Host

Mount one `res://scripts/prints/shore.gd` beneath FieldLanding at identity after the terrain, lagoon and Underfoot survey are ready. Pass the field to `mount`. Forward a single `touch(material, at, up, land, crouch, speed, right, forward)` per accepted contact in field metres, including the existing lateral offset, speed in m/s and tangent facing. Landing is one contact. The kit makes a staggered pair on soft ground and a single broad splash in water. Keep interiors, moving vehicles, station and ship events outside this path.

Call `tick(dt, eye_global, day, tide, feet)` on the outdoor clock. Day and tide are normalized. Feet are field-local or Vector3.INF if absent. Skip the tick on pause. Use `clear()` before repositioning or starting a new visit and `drop()` before release. No independent processing, textures attached to borrowed scenery, collision writes, audio, save keys or game RNG calls.

## Seating and cost

- The fitter shares Underfoot's ordered vertices. It selects a radial sector, finds the two bounding chords including the offshore rows, then uses the render mesh diagonal. The physical sole is 28 mm above the visible terrain. The projected mark sits 4 mm above that visible face. Fifteen per-contact samples follow small grade changes. A break over 61 mm rejects the patch.
- Water crests follow the lagoon plane. Tide increases the erosion band and saturation. Rain can leave a short, facet-fitted meniscus on level leaves and sand. A landing throws a short connected crown and individual beads with different flight times. A moving foot carries water for a few seconds. On service decking only transient chips, fibres or beads are allowed.
- Two shadowless MultiMeshes share one live prefix each, with 24 impressions or rings and 44 airborne or rooted shapes. Both meshes use 16 triangles per instance. The fit block has 96 vec4s and changes on seat replacement. Distance fades, tight bounds and empty-batch hiding limit draws. No simulation of off-screen scenery is required to place a new foot.
- Run `--headless --script res://tests/frontier_prints.gd` for the Atlas lattice, contact, aging, budget and handover checks. For paired GL comparisons point `PRINTS_SHOTS` at an existing private directory and run `--rendering-method gl_compatibility --resolution 960x540 --script res://tests/frontier_prints_views.gd`. Use `-- --audit` to run the matching numerical and collision checks in the same GL visit. Optional labels after `--` select individual views. The fixture uses the real climate and terrain from AtlasRegionPlan with synthetic tangent contacts. It omits the full game, the player and its controller. The orchard study verifies five contact rays against the actual trimesh. The district study uses the 96B service survey, tests both raised and coincident surfaces and shows grass farther inland. The wet study picks a daylight shower on 8A, then compares the paused frame at the same camera pose.
