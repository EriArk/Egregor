# The kettle on the quay

After `FrontierDistrict.build`, parent one [Street](../../scripts/promenade/street.gd)
to that district at identity. Call `mount(town, entry)` once, then `stage(0)`,
`stage(1)` or `stage(2)` for an ordinary visit, preparations or supper.
The host supplies the camera's global position and the district's daylight
ratio to `tick(dt, eye_global, day)`. Call `drop()` before discarding the
street. The kit owns no inputs, saved state, simulation or light sources.

## Getting there

The first quarters lot is the gathering house. `door.origin` sits at the
centre of the glazed door panel on the actual deck plane. Its unscaled
`basis.z` points out. `route` runs from the west side of the cargo console
to `door * Vector3(0, 0, .70)` in Field-local metres. Reverse it to return.
The last turn comes from the house's own road node. On a gallery the
workshop and depot can both be behind you by then.

For an on-foot visitor on the floor, a suggested proximity check uses
`q = street.door.affine_inverse() * field.to_local(walker.global_position)`.
The host can require `q.z >= .10`, `absf(q.y) < .43`, `absf(q.x) < .84`
and `q.length_squared() <= 1.30 * 1.30`. This keeps passing traffic on the
street centreline outside the entry zone. The kit never opens a door.

The porch borrows the original scaled frame so the door, hatch and wrought
hinges stay registered. The rug clears the nail heads. Everything above it
hangs from the wall. The original parcel, access, light and trusses remain
in place. A second residence carries washing lines. A glasshouse gets a
fruit trellis, a pair of dew collectors or a folding shade.

## Models

| Local name | Upper storey |
| --- | --- |
| Orchard | Curved gable with an apple-blossom window box |
| Amber grove | Staggered drying lofts and strings of fruit |
| Ochre mesas | Square wind tower and tensioned wool sunshade |
| Reed marsh | Curved pilot-house roof and cork floats |
| Hollow fen | Octagonal lantern room with hanging vines |
| Glass reef | Faceted conservatory and two fans above the gutter |
| Ash caldera | Round brick oven, vaulted window and twin flues |

The upper works use a common 3.4 × 2.6 m plan. On these meshes the
village packer's two-component `span` metadata records the vane socket's
X and Y. Z is −.12 m. The bearing inherits its fitted position, while the
twelve local trade symbols stay round and upright under yaw.

All meshes originate here and use the project's
[Pier 03 forge](../pier03/wharf/forge.py), [village kit](../village/kit.py)
and [packer](../village/pack.gd). Shared vertices carry the nine existing
material numbers in UV2.x. Colour alpha selects local dyes or a cloth
weight for [the single opaque finish](../../shaders/promenade/porcelain.gdshader).
The original village supplies the wood grain. Each model has an independent
bake seed. Runtime variation reads the plot, craft and weather without
advancing the world's generators. The main house uses four opaque batches.
The sill dressing disappears at 58 m, the moving vane at 96 m and the
porch at 112 m. The roofline shares the district's 250 m horizon. Other
houses and greenhouses each add one batch within 125 m.

## Rebuild

Use Python 3.11+ and Godot 4.7.2 from `experiences/ship-home`. Choose a new
scratch path under an existing directory outside the checkout.

```sh
GODOT=/path/to/godot bash tools/promenade/rebuild.sh "$scratch/promenade"
diff -qr "$scratch/promenade/out" assets/frontier/promenade
```

Pass module names after the output directory for a partial bake, for
example `loft_reed porch_estuary supper`. Keep binaries under
`assets/frontier/promenade` and streams outside Git.

## Native checks

Run the scripts below in a prepared game stage. Use a disposable XDG
profile, `--fixed-fps 60` and the Compatibility renderer.

* `tests/frontier_promenade.gd` checks all settled and eligible Atlas addresses,
  actual porch heights, turns, clearance and separation from workshop doors.
* `tests/frontier_promenade_art.gd` reads the packed surfaces, lower tiers,
  material tags, moving bounds and roof seats.
* `tests/frontier_promenade_walk.gd` uses the pilot, quay footing, landing
  disc and full district. Optional site codes follow `--`.
* `tests/frontier_promenade_views.gd` uses an isolated GL display and
  `FRONTIER_SHOTS`. For example, `-- 70D:before 12B:blue 173D:oven` takes
  a matched comparison followed by a dusk and a preparation view. Each
  address builds its own real Atlas landscape and lighting. `70D:dawn`
  shows the two sides of the cross street. Use `173D:pilot` last at its
  site for the ordinary walking camera with the anonymous pilot.
