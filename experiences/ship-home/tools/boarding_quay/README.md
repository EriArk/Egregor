# The floating market

An original floating island landing in metres, with a common walk and three west-side markets. The stable island key chooses the silhouette, prevailing colours, gusts and fan angle. The climate favours local trades. Language, staff and completion state never move the landing.

| Market | Roofline | Side bays |
| --- | --- | --- |
| Seine | Two curved cloth spans stepped up to a fish vane | Woven pots, glass floats and a drying rack |
| Kiln | Boiler, twin flues and a copper vault with a seven-bladed fan | Valve wheels, necked flasks and barrels |
| Bough | Swept orchard eaves rising to a lantern gallery | A plant nursery and trailing hanging beds |

## Visit

Mount a fresh `res://scripts/boarding_quay/wharf.gd` node at identity under the common deck, then call `build(spec)` before applying the Field visual layer. Pass the island `key`, `biome`, integer specialist `role`, previous delivery `open` and positive floor bit mask `layer`. Use `tick(dt, eye)` with seconds and a deck-local eye. The caller owns distance visibility, travel, passengers, mechanism, boats and the delivery record.

Use `set_open(true)` after a successful delivery. The slatted shutters give way to nursery cuttings, a pump and seals, charts, bread, letters or a refractor, in the order of the passenger manifest. Work light rises and the kiln fan speeds up. Reversing the value restores closed shutters. Switching changes neither collision nor the host-assigned layers.

The planks are level at Y 0 on four pontoons, with the water surface at −0.85. The floor covers X ±6.20 and Z −5.90 to 6.40. The low rail boxes occupy the outer 0.192 m, including both visible boarding gaps. The west cupboard, including its handles and life rings, occupies X −6.04 to −3.52 and Z −4.54 to 5.04. A 1.168 m passage remains at each end. The stern arrival at (0, 0, 5.10) looks down the brass-edged walk towards the helm at (0, 0, −2.80). There is no overhead geometry in that lane or above the crane.

## Assets

Each visit uses three opaque, single-surface meshes with three authored detail levels per mesh. Only one market and one specialist set load alongside the decking and shutters. The display retires at 93 m and the shell at 360 m. One local shadowless work light fades from 10 to 19 m. Motion updates stop beyond 48 m.

The salt finish reuses the pier grain map and the island livery. The vertex alpha byte encodes the finish and motion group. The fan uses UV for its shaft centre, pennants and leaves use U for flex, and planks use UV to follow the timber. The inlaid rose, traffic wear and contact darkening are part of the opaque decking. There are no decals, action targets, saves, new input bindings or autonomous simulation.

## Rebuild

Run in the game source with Python 3 and Godot 4.7.2. The exporter uses the existing pier forge, Lantern mesh writer, outer station joinery and crown spindle helper. It creates a small Godot project at a new scratch path and writes only there. Supply optional piece names after the path to rebuild a subset.

```sh
GODOT=/path/to/godot bash tools/boarding_quay/rebuild.sh "$SCRATCH/market"
diff -qr assets/frontier/boarding_quay "$SCRATCH/market/ready"
```

## Checks

Use a staged game copy with the usual avatar SDK. The headless fixture checks the seven climates, three market designs and six occupations, inspects all mesh tiers and motion bounds, sweeps two capsules and walks the SDK motor from the ferry through the helm and stall and back. The fixture reserves a 0.80 m square around the guest and the full 5.08 m × 5.18 m block around the mechanism. The visual fixture isolates the market and uses a plain surface at water height.

```sh
"$GODOT" --headless --fixed-fps 60 --path "$SHIP" --script res://tests/frontier_boarding_quay.gd
QUAY_PICTURES="$SCRATCH/photos" "$GODOT" --rendering-method gl_compatibility --audio-driver Dummy \
    --resolution 960x540 --path "$SHIP" --script res://tests/frontier_boarding_quay_views.gd
```

Append a list such as `-- seine-water kiln-stall bough-counter` to restrict the visual study. The other angles are `overview`, `deck` and `shutter`.
