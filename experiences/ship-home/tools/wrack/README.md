# At the wrack line

The island's own waterline decides where salt can reach the vegetation. On
the wet side, Littoral keeps its floating leaves. On the dry side there
are scattered family groups. The colour of each grove survives in the
washed-up timber and in the living plant above it. Look for a double-sided
spiral held in a three-leaf cup.

| Grove | Living edge | Among the tangled roots |
| --- | --- | --- |
| Orchard | Round wax leaves and hanging bunches of sea grapes | A torn leaf and loose red and yellow fruit |
| Autumn | Antler-shaped wrack with paired air bladders | Serrated orange forks |
| Reed | Creased rushes and three velvet cattails | Short green blades and a split head |
| Fen | Drooping tassels on bent willow knees | Water-polished twigs and lantern buds |
| Prism | Salt facets in an open blue fan | A spray of small crystals |
| Steppe | Four leaning heads with folded oat barbs | Straw, pale awns and a little chaff |
| Ember | A rose of blackened scales and hot tips | Coals in split driftwood |

## Field contract

Add an identity `res://scripts/wrack/shore.gd` node under the island field
after Underfoot, Meadow and Littoral. Call `mount(field)` before layering.
During outdoor play call `tick(dt, eye_global, day, tide, feet)`. Day and
tide are normalised. Feet are field-local or `Vector3.INF`. Skip the call
when paused. Lighting follows the existing material list. Rain, gusts,
seed release and the travelling salt stain use only the supplied weather,
outdoor clock and tide. The skin deforms without moving the collider.

Only the directed intersections of the existing full-resolution mesh are
sampled. A private seed distributes groups along the strand with at least
6.8 m between marks. A chosen mark can be bare, have up to two root
fragments, or support a mature whorl. A local query follows the exact
triangles through the first four lagoon bands, checking for a dry
connection to their inner edges. A second nearest-bank test handles
thin spits. The model's low edges must fit its supporting plane. A mature
plant also needs dry footing across a 1.41 m approach checked at the
centre and both shoulders. The fixture offsets the physical floor
28 mm above the visual ground, as in FieldLanding.

The eye loads a moving disc. At most two marks are developed per update
with a time check between them. Two opaque batches hold up to 12 primary
plants and 24 fragments. Distance, cover, travelling lanes and a parked
hull control selection. The plants are permeable and own no physics,
actions, persistent state, log entries or rewards.

## Optional discovery

- `anchors()` returns copies of the loaded, available pods within view
  distance, including those behind the eye.
- `nearest(feet, radius = 1.55)` returns a record or an empty dictionary.
  Call after the tick, allowing local growth to settle after a camera cut.
  The host owns the interaction's grounded, line-of-sight and save guards.
- A record contains `key`, `biome`, and field-local `point` (the whorl centre
  at rest), `ground` (the collider under it) and `stand` (dry soil about
  one step inland). It describes a short local approach. It makes no route
  promise from an arbitrary landing or across an inlet.
- The key is `<entry.key>/wrack/v1/<directed crossing>/<slot>`, both
  indices zero-based. It survives quality changes, weather and eviction.
  Supply known keys to `set_taken(key, true)` after mount or after a
  successful interaction. The boolean result recognises a surveyed mark.
  Only a current selection establishes the presence of a specimen.
- Picking changes one instance's custom alpha. The husk, seam, kernel
  and airborne seeds fold away together. Stalk, cup and neighbours remain.
  `set_taken(key, false)` restores the pod without rebuilding geometry.
  The host may omit the hooks altogether.

## Field observations

These examples come from the Atlas terrain and district plans. Coordinates
are rounded field-local metres in X, Y, Z order. The dry shoulder gives a
place to look from. The last two parts of the key identify the whorl in
that view. Always resolve the active record again after landing or moving
the ship. Keep these examples out of placement and save logic.

| Island | Grove | Key end | Shoulder | Whorl centre |
| --- | --- | --- | --- | --- |
| EG–0006 B | Orchard | 291/0 | −25.06, −0.13, 31.93 | −24.78, −0.22, 32.95 |
| EG–0019 B | Autumn | 294/0 | −33.08, −0.28, 12.81 | −34.06, −0.21, 13.07 |
| EG–0009 A | Reed | 250/0 | −0.27, −0.25, −22.99 | −0.29, −0.17, −24.03 |
| EG–0008 B | Fen | 87/0 | −229.63, −0.52, 140.54 | −230.52, −0.43, 141.00 |
| EG–0007 B | Prism | 410/0 | 33.71, −0.41, 24.44 | 34.13, −0.31, 25.36 |
| EG–0008 A | Ember | 57/0 | 5.65, −0.22, −22.69 | 5.76, −0.20, −23.71 |
| EG–0009 B | Steppe | 124/0 | −24.26, −0.33, 15.05 | −24.97, −0.21, 15.76 |
| EG–0097 B | Council orchard | 281/0 | −23.78, −0.38, 94.48 | −23.58, −0.32, 95.48 |

## Original geometry and checks

From the game root run `GODOT=/path/to/godot bash tools/wrack/rebuild.sh /new/scratch/path`.
Use an empty staging location that does not exist yet, outside the project.
Python and the local Echo Orchard pier forge generate each indexed model in
metres. Godot 4.7.2 packs a single opaque surface with a stable resource ID.
The baker checks the low edges and the maximum reach of rooted parts
under gusts, tilt and brushing by a passing pilot. The 14 compressed
resources in `ready/` correspond to
`assets/frontier/wrack/`. The vertex colour alpha byte selects the part.
The two instance seeds vary hue and wind phase. The third channel gives
ground height above sea level, scaled by 0.75.

Run the following on a private staged project with the normal avatar SDK.

- Headless, fixed 60 Hz, `--script res://tests/frontier_wrack.gd` checks
  twelve biome and landform pairs, collider rays, both parked hulls,
  returning and cancelled routes, existing and newly surveyed village roads,
  vessel paths, pause, cache eviction and one two-way SDK walk per biome.
  The output includes reproducible field positions. An optional list
  after `--` limits the test to zero-based Atlas labels such as `96B`
  (EG–0097 B).
- GL Compatibility, 960×540, with `WRACK_PHOTOS` set to an isolated directory,
  use `--script res://tests/frontier_wrack_views.gd -- 96B:proof 7B:night 8A:small`.
  The proof holds the camera and other animation still for tide, wind,
  picking and pixel restoration. Additional modes are `stand`, `group`
  and `drift`. The scenery, light, wind and island surfaces use the
  selected Atlas entry. This is a local visual fixture.
