# Workshop roofs and working bays

An Atlas workshop takes its trade from the district survey. The same code
also covers the three additional trades of established colonies. No choice
depends on the pilot, the visit count, the clock or the state of the yard.

| Trade | Section, daylight and equipment | Floor |
| --- | --- | --- |
| Fishery | Curved boat ribs, glazed keel, net loft and float davit | Planked slipway |
| Nursery | Ventilated glasshouse, hanging beds and a watering main | Tiled rosette |
| Mine | Stepped monitor with louvers, iron duct and ore hopper | Clamped pit cover |
| Council | Blue star vault, book galleries and a suspended armillary | Brass meridian |
| Exchange | North lights, travelling crane and case racks | Loading track |
| Lodge | Lantern ridge, split logs and carved hammer braces | Chevron planks and rug |
| Range | Barn trusses and a wool hoist between haylofts | Chevron planks and rug |
| Loom | Scalloped cloth roof and suspended silk valances | Fringed runner |
| Research | Asymmetric daylight boxes, specimen cabinets and optics | Grated drain |
| Homes | Brick vault, joined oven flue and pan rail | Earthen tiles |
| Glass | Folded prism lights, cut fins and twin rose windows | Tiled rosette |
| Coolant | Paired barrel vaults with pressure drums and overhead ducts | Grated drain |

## Mount and limits

`scripts/roofcraft/hall.gd` replaces four pieces of visual stock. It mounts
four native meshes under the existing MillFloor body. The floor, attic and
local post shoulders share the same opaque material as the fourth mesh,
which contains the existing entrance, compass window and three pendants.
All four are room-local, shadowless and released with the room. No script,
physics shape, light, signal or shader clock is attached to the new parts.

All coordinates are in metres. The visitor walks along −Z. The paired bays
turn away from the backs of the existing counters. Six kinds of return wall
fit the same front edge. Their depths range from 0.321 to 1.421 m. The nine
decorative floor layouts lie within 15 mm of the walk plane. The old
sloping collision ceiling, springs and lamp stops remain in place. The
higher trusses are visible through the enclosed flight volume.

The fixed access and instrument positions keep the original entrance,
sample, staff tread and speaker lens in register. The local sill, side
walls, furniture, contact maps, worker, moving instruments and bell remain
the workshop's own. Daylight comes from the existing room uniform.
Finish 12 is frosted glass coloured by the local sky. The new structure
uses baked vertex exposure in UV2. Metal, regional timber, textile,
glowing glass, parquet and the bench contact maps use the mill shader.

## Rebuild the original kit

Run from the staged source directory containing `project.godot` and
`tools`. The output directory must be new and outside any checkout.

```sh
GODOT=/path/to/godot-4.7.2 tools/roofcraft/rebuild.sh /tmp/roofcraft-bake
```

Python 3 generates the geometry from the section, wing and floor plans in
this directory, using the existing mill, village and Lantern joinery. It
seeds each piece by name. Pass one or more part names after the directory
to rebuild selected pieces, for example `fishery slipway estuary`.
`pack.gd` uses the existing Lantern LOD builder for the new geometry. It
also extracts the disconnected heritage fixtures from the existing
`room/endcaps.res` and `room/ceiling.res` with their own lighting, normals,
UVs and colour tags. The Godot process runs only in the new directory.
After review, copy its `ready/` contents to `assets/frontier/roofcraft/`.
The 25 checked-in native meshes are sufficient at runtime.

## Verification

Run these scripts in an isolated game stage with Godot 4.7.2, GL
compatibility, dummy audio, a fixed 60 Hz physics clock and disposable
user data. They do not need a live profile.

* `tests/frontier_roofcraft.gd` works headlessly. It covers all 20
  district house survey samples, the 12 trades and seven climates.
  It inspects the complete kit, checks triangle bounds against the aisle
  and portrait, checks joist vertices over the flight lane and releases
  each room.
* `tests/frontier_roofcraft_views.gd` uses a graphical display and
  `FRONTIER_SHOTS`. It pairs the original and new shell under one camera,
  measures visible draws and primitives, and captures a ceiling view at
  960×540 and a low-light near view at 854×480. `FRONTIER_PLACES` can
  select trades separated by commas.
* `tests/frontier_roofcraft_visit.gd` runs a main scene visit. It starts
  at the helm, lands at a real site, places the test pilot on the porch,
  then uses the game's own entrance, motor, speaker and return controls.
  Set `FRONTIER_CAPTURES_ONLY=1` and `FRONTIER_SHOTS` for the visitor and
  dialogue cameras. The default is region 96, slot 1, using zero-based
  indices. `SHOP_REGION` and `SHOP_SLOT` select another populated site.
* `tests/frontier_inside.gd` remains the full movement, contact, camera
  and jet pack regression suite.
