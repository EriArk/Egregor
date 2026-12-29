# First Shift · Bakehouse

Original Egregore meshes for the baker at bay 0. Coordinates are in metres.
The aisle is on +Z. The host mounts a Node3D with
`res://scripts/bakehouse/stall.gd` at the bay transform, calls `build(spec)`,
then `tick(0., eye_global, state)` before the first frame. Continue with
`tick(dt, eye_global, state)`. Call `drop()` to remove this assembly.

## The work

The host supplies the person, their hands, floor, navigation, time, shift and
all actual quantities. The art has no timers, collision, inputs, business logic
or save access. Give the stall the same island key, seed, craft, biome, style
and layout throughout one visit and on return. `light` is the geometry layer
mask and `day` the daylight ratio.

The worker stands at (−.63, 0, −.82). The counter is .8 m high and the board
surface is .822 m. In phase 3, `Stall.hand_target(work, side)` gives the palm
contact point in bay space for side −1 or +1 along X. The two pieces of dough
stay on the board, spread under load and rebound. Keep the palms above the
board outside this phase. The narrow pin at the front leaves the hands clear.

| Phase | Visible work |
| --- | --- |
| 0 | Both shutters down and fire out |
| 1 | Shutters cracked open over the cold fixtures |
| 2 | Flour shelves fully exposed, cold oven and empty board |
| 3 | Fire bank, hands and rack drive follow the four-second host turn |
| 4 | Hot oven coasts down and the order slides forward |
| 5 | Staff can keep the oven warm between jobs |

The drawer has exactly `ready` occupied plates, centre first. Three empty
plates are visible when there is no result. `focus` brings an available order
to the near edge. The upper carrier shows one turn of the local recipe during
staffed phase 3, including when the last measure has already been debited.
Only the host's shelf counts towards output. The rack has exactly `stock`
tied sacks, bottom up. A stopped shift does not remove remaining supplies.
Both counts are clamped to 0–3.

## Local variations

| Island | On the moving carrier | Baked display |
| --- | --- | --- |
| Orchard | Two half-moons with currant vents | Crimped turnover with currants and leaf |
| Autumn | Three fluted pumpkin buns | Lobed bun with leaf |
| Reed | Four pleated dumplings in individual leaf cups | Paired dumplings in a folded leaf boat |
| Prism | Three stacks of star-stamped hexagons | Crystal wafers with cream and three starberries |
| Fen | Three reed-bound cakes with plum centres | Plum, cream and cloudberries |
| Steppe | Two long, scored loaves with exposed millet | A scored millet loaf |
| Ember | Three scalloped cakes with split figs | Hearth cake finished with a honey spiral |

`pastry.BATCHES` places each recipe on the same 40 mm-high paper surface.
The shop loads only the matching one-surface casting. Its contents move
with the tray and share the contact bake. The original `carrier` key is
the orchard pan. The others use `carrier_<biome>`. The choice of flour
affects the host's stores and schedule, while the island determines the dish.

The three oven tops are a lime-washed beehive, a seamed glazed dome and a
twin-flue copper hood. Each fits the same arch. The three wall kits hang
copper pans, steamers and peels, or a rack with proofing baskets. The local
trade colours the apron and tiles. A deterministic address variation sets
the dye mix, flour sack turns and the arrangement on the saucers.

## Rebuild outside the checkout

The tools reuse the existing Echo Orchard, Lantern, Anchorages, Crown and
Keel geometry helpers and the Anchorages contact-light tracer. They need
Python 3.11+, a C++17 compiler and Godot 4.7.2. Supply an empty *new path*
on a scratch volume. From the Ship Home project directory run

```sh
GODOT=/path/to/godot bash tools/bakehouse/rebuild.sh "$scratch/new-bake"
```

The resulting native meshes and two-channel brush are in `new-bake/ready`.
Only those files go under `assets/frontier/bakehouse`. Optional trailing
part names rebuild individual castings. Use `bench carrier` for the rails and
all seven pans, or e.g. `carrier_reed` for one named variant. Each casting
has one opaque surface.
The upper nibble of the finish byte selects the transfer gear, thermometer
or shutter track. The lower nibble selects finish and fire response. Only
fixed surfaces contribute to baked contact darkness. UV2 holds the baked
values, UV the brush coordinates or the flame taper and root.

Run these fixtures from an isolated staged project. It needs only the
Bakehouse assets, shader, stall script, and two test scripts.

```sh
"$GODOT" --headless --audio-driver Dummy --rendering-method gl_compatibility \
    --path "$stage" --script res://tests/frontier_bakehouse.gd
BAKEHOUSE_SHOTS="$scratch/views" "$GODOT" --audio-driver Dummy \
    --rendering-method gl_compatibility --resolution 960x540 --path "$stage" \
    --script res://tests/frontier_bakehouse_views.gd -- \
    orchard-3-kiln autumn-3-kiln reed-3-kiln prism-3-kiln fen-3-kiln \
    steppe-3-kiln ember-3-kiln autumn-3-kiln-in reed-3-kiln-first prism-4-offer
```

The view test uses a simple bay surround with five neutral surfaces. The
reported GL draws include that surround. Use `visit` at player height or
`offer` for a close model inspection. Suffix `-in` catches the withdrawn
carrier, `-first` leaves the lower plates empty, and `-stored` retains three
sacks in a cold shop. No other shop, character or save data is required.
