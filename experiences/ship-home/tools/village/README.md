# Island artisan kit

The runtime entry point is [Atelier](../../scripts/village/atelier.gd).
The existing island plan supplies the identity, ground height, width, depth,
yaw and footing in metres. Local +Z faces the street. The original settlement
builder still owns the boxes, road, bridge, entry and dispatch point. Echo
Orchard continues to use its own builder, meshes and sloping roof collision.

## A single outpost plot

Use a new builder for each installation. The parent supplies a surveyed,
unobstructed site. The third argument is the centre of the connecting lane
at ground level. This call builds the bridge to the door.

```gdscript
const Atelier = preload("res://scripts/village/atelier.gd")
var lot := {
 "id":"field/parcel/1", "center":[0.,0.,0.], "yaw":0.,
 "width":3.4, "depth":2.7, "footing":.25, "kind":"depot"
}
var kit := Atelier.new("basin")
var desk := kit.furnish(parent, lot, Vector3(0.,0.,2.75), walk_layer)
```

The result is a parent-local dispatch point. Switching `kind` to
`growhouse` or `quarters` gives the same approach and returns
`Vector3.INF`. The caller still owns flight exclusion, services and site
registration. A standalone building has no simulated workers, cargo or
trading rights. Keep the v1 parcel ranges of 2.7–4 m width, 2.2–3.3 m depth and at most
0.85 m of relief. Leave 1.4 m from wall to lane centre. Test the approach
with the walker. Do not overlap the previous installation.

## A commissioned street

Pass the real contact, district, climate, instruments and layout as in
`populate_island`. The selected profiles are limited to these three keys.

| Island | Profile | District | Working bay |
| --- | --- | --- | --- |
| Cinder Garden | terrace | nursery | Seed bank with twin water tanks |
| Reedwater Delta | estuary | fishery | Netting and paired smoking flues |
| Raincatch Basin | basin | fishery | Catchment roofs and smokehouse |

The first working growhouse carries the local trade. Additional greenhouses
continue to grow plants. The dispatch clerk uses the shared shift worker and
an ID derived from the depot parcel. The five sample positions fill in order
from the local output available for export, one position per whole or partial
lot. Existing orders reserve their stock first. Quantity and reservation
counts invalidate the display between ticks. Other changes refresh on the
next simulated second.

At the Basin the collector on the depot's left wall shows the mean of
twelve rainfall samples five simulation seconds apart. This is a local
weather gauge. The same weather front gives the same level on a revisit.
The street only reads the clock and director. There are no new save fields,
prompts, water inventory or transactions.

Each house loads as a single opaque surface. The street batches repeated
elements. At bends the edge vectors of two adjacent runs define a closing
board under the planks, keeping the original collision. On a streamed approach the berth queue owns each house until
reveal or cancellation. Full builds and individual plots assemble immediately.

## Rebuild

Use Python 3.11 or later and Godot 4.7.2. From the game directory, pass a
**new** path under an existing scratch folder outside the checkout.

```sh
GODOT=/path/to/godot timeout 90 bash tools/village/rebuild.sh "$scratch/artisans"
diff -qr "$scratch/artisans/out" assets/village
```

The script creates a disposable project, writes typed binary streams, then
runs the headless packer there. Install the resulting `.res` files under
`assets/village/` for an intentional art revision. Keep intermediate files
in scratch. The game does no procedural mesh building for these houses.

[produce.py](produce.py) seeds each module independently. The kit calls the
original [Pier 03 workshop](../pier03/) for the tile courses, doors, window
boxes, plant pots, vault, wharf till, packing crate, mesh primitives and UVs.
[pack.gd](pack.gd) reads the same vertex format. UV2.x selects one of the
nine finishes in the existing village shader. The packer assembles three
index sets on shared vertices. The six groups are common structure,
near and middle details, near only, middle and far proxies, far only and
middle only. The running game also loads Pier 03's original road mesh
and wood grain.

## Exercise in an isolated game stage

Run the staged project with a disposable XDG profile and a disconnected SDK.
Use `--headless --fixed-fps 60 --script res://tests/NAME.gd` for each test.

* `village_kit` checks the production plans against the ordinary builder,
  then fits three different uses to the same parcel in each style.
* `village_clearance` checks the standing capsule against the full artwork
  on a separate physics layer, including stock at every display position.
* `village_walk` cancels a partial load, walks all lanes and bridges,
  enters depot services, checks the stock, rain and lighting, returns to
  the spawn point and revisits each site.

For screenshots run `village_views.gd` in the same stage on an isolated
virtual display with `--rendering-method gl_compatibility`, a fixed viewport
and `--fixed-fps 60`. Pass `-- /absolute/output/folder compare pilot gauge night --compatibility`
after the script name. The existing folder receives JPEGs from the game
viewport. The comparison toggles the ordinary settlement on the same shore.
The pilot shot uses the walking camera with the anonymous offline avatar.
The other shots use a detached camera. Add `details` for the workshop windows
or a berth number (5, 9, 17) to limit the trip.
