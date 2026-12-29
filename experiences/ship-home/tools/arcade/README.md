# The office arcade

A covered street below the council office. The three roundels show an oven
loaf to the west, a compass ahead and a seedling to the east. Each light has
a smaller copy at the end of its counter. Look back for a pair of illuminated
pull doors under the sun dial. They are the way out.

## Mounting the kit

Add a Node3D with `res://scripts/arcade/hall.gd` at the gallery origin. Call
`build(spec)` once, then `tick(dt, eye_global, state)` before drawing. The host
supplies local daylight in 0…1 and `state.phases`, a PackedInt32Array in the
same order as the stalls. No additional clock, visits, people, currency, input
or saves are started here. Time stops with the supplied delta. The sun hand
reads available daylight. Two pendulums swing under
intermeshing gears with fifteen and nine teeth.

The columns carry short sliding hoods in brass guides. The chart counter
operates its two post lamps together. At rest the glass is closed.
An opportunity shows one band, a shortage exposes two vermilion bands, work
opens the shade and brightens the glass to the four-second work rhythm. A
ready result shines mint. An established service shows three blue bands.
The first state, including arrival in a paused visit, sets the cover positions
immediately. The host owns the purpose, action and any instructions at each shop.

| Local anchor | Position in metres, X and Z | Look |
| --- | --- | --- |
| Arrival | 0, 4.75 at y .05 | −Z |
| Flower mosaic | 0, .10 | toward the shop |
| Bread | −2.59, .10 | −X |
| Charts | 0, −1.94 | −Z |
| Seedlings | 2.59, .10 | +X |
| Regulator | 0, 2.31 | +Z and up |
| Benches | ±4.18, 4.43 | +Z |
| Round windows | ±5.58, 4.09 | outward |
| Departure | 0, 5.27 | +Z, door face at 5.68 |

`Hall.bay(i)` is the transform for each shop and its host-owned worker.
The position for a visit is the transform of (0, 0, 1.41) in that frame.
Each solid block extends from −2.65 to 2.65 across the counter, −2.40 to
.50 in depth and 0 to 2.65 in height. Under the arch the shop has a clear
volume of ±2.61 across, −2.38 to .545 in depth and 3.54 high. The separate
fanlight starts at 3.56. The floor is a single body at y=0. The ceiling
stops the pilot at 4.2. Make the last few steps out by proximity, allowing
for the .25 m radius of the walker. The normal spring arm retracts against
the closed double door. Approach the side windows along the south aisle
between the returns and benches. Call `drop()` to remove only the hall.

## Architecture

* The terrace carries a glazed ridge on timber trusses. The porcelain ribs of
  the basin support a barrel vault. Woven rafters in the estuary form two
  deep curves leading into a high central sail.
* The street plan supplies a hanging brass ring in the gallery, folded lamp
  covers in the mews and two diagonal lines of festival colours at the elbow.
* Each biome has its own paired stained-glass drawing and glaze palette.
  A single picture runs through both windows. Its coloured shadow falls onto
  the walking surface from the south. The smaller rose windows carry the
  village craft mark. The supplied settlement seed adjusts the dye mixture.
* Baked contact and spill, two solid shaders and one batch of soft lamp
  edges keep the gallery independent of post effects. There are no uploaded
  geometry changes during play. The counter silhouettes used to bake floor
  contact and the stature gauges in the view test are absent from the room.

## Art sources and checks

The drawing, carving and assembly instructions are original to this kit.
Use Python 3.11+, a C++17 compiler and Godot 4.7.2 in a fresh directory
outside any worktree, with GODOT set to the executable. The tools reuse
the Pier 03 forge, the Loft stock profiles, the Anchorage tracer and the
Lantern native mesh packer. The only shared surface map at run time is the
Pier 03 grain. The soft lamp batch uses the existing Lantern lens.

```sh
bash tools/arcade/rebuild.sh "$SCRATCH/arcade"
```

The output directory contains thirteen meshes, one contact map, seven
picture windows, a stamp sheet and an encaustic pattern under `ready/`.
It also contains the three deterministic script and shader UID sidecars.
The bake checks vertices and clips complete faces against the protected
spaces. It traces from nine positions through the closed wall and floor
assembly before baking the contact and spill maps.

In an isolated, staged game with the avatar SDK, use the equivalent of

```sh
"$GODOT" --headless --rendering-method gl_compatibility --audio-driver Dummy \
    --fixed-fps 60 --script res://tests/frontier_arcade.gd
ARCADE_PHOTOS="$SCRATCH/views" "$GODOT" --rendering-method gl_compatibility \
    --audio-driver Dummy --resolution 960x540 --fixed-fps 60 \
    --script res://tests/frontier_arcade_views.gd -- entry active vault night chimes river oven rose
```

Create the absolute output directory first. The comparison views insert a
single batch of neutral counters, equipment limits and head/hand volumes.
They check readability at the expected scale without loading another kit.
The headless test uses fresh addresses and verifies all street plans in
each climate, all twelve stamps, the three independent shutters, named
volumes and direct routes. It drives the SDK motor at the visit height with
a rotating spring arm, walks back from the counters and checks the ceiling.
