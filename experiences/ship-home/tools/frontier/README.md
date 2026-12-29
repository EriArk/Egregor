# Frontier quay

Shore-local field hardware for Egregore issues 13, 30, 31 and 32. All new
meshes are original recipes in this directory. They use Pier 03's existing
[forge](../pier03/wharf/forge.py) modelling primitives. The runtime shares
its grain map and uses the existing SDK Chubrik rig, portraits and clothes.
The cast is loaded only for inhabited sites. Its palms follow the actual
desk lever and manifest handles without loading ship or cabin assets.
The kit adds no third-party art, fonts, models or downloads.

## Placement

```gdscript
var quay := preload("res://scripts/frontier_quay.gd").new()
shore.add_child(quay)
quay.position = pad_centre + Vector3(7.5, 0, 0)
quay.build(stage, key, biome, walk_layer)
var action_at := quay.to_global(quay.CONSOLE)
```

Use the same basis as the landing pad. Pass a stable place key, an
`IslandBiome` ID and the shore's collision **bitmask**. The host owns the
action, simulation, stage, saves and departure. Call `build` again on a stage
change. A repeat of the same call keeps the current pose and colliders.
Remove the quay with the shore. The animated parcels never enter inventory.

The deck top is Y=0, X=0…11 and Z=−4.5…4.5. Its west sill follows the edge
of a nine-metre circle at (−7.5, 0, 0). The flat collider includes the joint.
Leave an opening across the west face, with no overlapping pad fence. The
console's foot is (4.7, 0, 0), its screen faces −X at about 1.05 m and the
player approaches from (3.65, 0, 0). The central lane stays clear on rebuild.

| Stage | Composition | Moving parts |
| --- | --- | --- |
| 0 | Bare deck and portable survey console | Scope, opal beacon and balanced scanner |
| 1 | Two keyed canvas shelters, supplies and radio | Dish, operator, pennant |
| 2 | Open exchange, watch lantern, rail and two freight stops | Attendant, fitter, hoist, three circulating cases and two turntables |

The table centres are (8.99, 0, ±2.885) with a 0.628 m pickup offset.
The case remains above 2 m between the tables. Each nine-second leg
ends in a physical set-down, release, exchange, latch and lift. A complete
case circuit takes six legs. The trays return to the same absolute angle
after twelve. The moving unit, desk lever, reader and both workers share
a local clock with distance-based update rates. The seven biomes have
different roof profiles, tent pairs and paint colours. Only the active
assemblies are loaded. The game display settings scale visibility ranges.

## Rebuilding

Use Python 3.11+, NumPy, SciPy, Bash and Godot 4.7.2. From the game root
choose a new disposable directory outside the checkout.

```sh
GODOT=/path/to/godot bash tools/frontier/rebuild.sh "$SCRATCH/quay-bake"
```

The result in `ready/` contains compressed ArrayMeshes with projection
LODs and a 440×360 RGB ground-contact field. Each channel corresponds to
one stage. The slot in vertex alpha selects a finish and the UVs place
wood grain or fix the edges of the flags. Review the bounds and replace
`assets/frontier/*.res` together after edits. The bake is offline only.
If moving a prop, update both the local collision in `footing.gd` and its
placement in the contact bake. Use the same rail dimensions in
`freight.py` and `porter.gd`.

## Distant details

The same component has to hold its silhouette on a small screen. The
frontier, landing, launch, tram, district and village tools project the
original surface and its candidate triangle sets onto three 24 × 24 masks.
For a view with at least 28 covered samples, keep a reduced set only when
at least 67% of the source silhouette survives in every such view. A
failed level also removes coarser levels. This catches a deck which lost
its boards as it receded, and a short section of beacon left hanging
above an empty tripod. No mask or extra scene node ships with the model.

To verify compressed resources after rebuilding the sets, run the
following from the game source directory with an isolated staged copy.
The script is outside that copy so it is never part of the shipping pack.
Godot 4.7.2 stores mesh indices on the resource as pairs of thresholds and
byte buffers. The audit allows two percentage points for vertex quantization.
Review the ship approach in Vulkan Mobile at 960 × 540 as well. A projection
can miss a small support, a material or an overlap between separate objects.

    "$GODOT" --headless --path "$STAGE" --script "$PWD/tools/frontier/audit.gd"

## Focused checks

Stage the game with its SDK, tests and imported resources outside Git.
Use isolated XDG directories. The second command requires a graphical
display and a writable output directory.

```sh
"$GODOT" --headless --fixed-fps 60 --path "$STAGE" --script res://tests/frontier_quay.gd
FRONTIER_SHOTS="$SHOTS" FRONTIER_VIEWS=survey,camp,landing,transfer,evening \
  "$GODOT" --path "$STAGE" --audio-driver Dummy --rendering-method gl_compatibility \
  --resolution 1280x720 --script res://tests/frontier_quay_views.gd
```

The physics test uses the 1.30 m × 0.25 m pilot capsule, a rotated shore,
a non-default layer, both directions across the pad joint, an open stall
walk, every stage and habitat, rebuilding, mesh and texture reuse,
crew hand placement at all six SDK body widths, culling and a full freight
cycle. The captures use the actual quay with a simple reference apron.
Verify the final terrain fit and host action in the integrated landing scene.
