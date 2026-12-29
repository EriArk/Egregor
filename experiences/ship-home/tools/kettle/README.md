# A place at the table · Kettle

Attach an instance of `res://scripts/kettle/service.gd` directly to the room
at local identity. The service reads snapshots. The host owns interaction,
food choices, sound, time and save state.

* Call `build(spec)` once on entry. Supply `biome`, `seed`, `light` (a visual
  mask), `day` (0–1 brightness) and `stage` (0–2). Optional `craft` and
  `style` influence the paint. Only the current household loads.
* Call `tick(dt, eye_global, state)` while active. Set `day`, `stage`,
  `flavour` (−1 unchosen, 0 sweet fruit, 1 aromatic leaves, 2 tart berries),
  `heat` (0–1), `stirring` (fraction of a full turn), `tending`, `ready` and
  `toast` (0–1). Optional `degrees` gives the current thermometer reading
  in °C. Otherwise the needle reads 100 × heat. Stops are at 55, 72 and 90.
  Hold the chosen flavour through service for the matching garnish.
* Supply the current snapshot on the first tick, even at zero delta.
  A restored supper is settled. A transition to ready tips the balance pot,
  fills the bowl and returns the pot to rest in 2.55 seconds. Skip ticks to
  pause the entire animation. Call `drop()` before freeing the service.

## Physical layout

The hob at (−3.52, .885, .80) faces the stove lens. From smaller to larger
Z, the three baskets at X 3.52 have centres .104, .800 and 1.496 on the
.885 m counter. Each has a tasting plate in front. Table centre is
(0, .761, −1.38). The last 14 cm of the oval belong to hands. The common
pouring bowl belongs to the balance stand. Guests bring their own cups.

`hob.py` draws the vessels, `pantry.py` the harvest, `bakery.py` the pastries
and serving garnishes, and `table.py` the cloth, place settings and balance
stand. The names in MIX and DISH follow the kitchen recipe book. Each native
bundle has eight meshes. Each mesh has a single surface with paint in RGB,
finish in the low four alpha bits and motion group in the upper four bits.
`pack.gd` generates distance reductions and compresses the arrays. The
clocked ribbons, pour and soft contact shadows share one extra surface
built on entry. Five surfaces are visible before serving and six with the
chosen garnish. The service creates no light nodes or collision shapes.

## Rebuild and inspect

From Ship Home, with Python 3, the existing Pier 03 wharf forge and Godot
4.7.2, pass a fresh destination outside the checkout. The bake reads the
source and writes only under that destination. No editor import is needed.

```sh
GODOT=/path/to/godot bash tools/kettle/build.sh "$scratch"/kitchen
```

Optional trailing biome names limit the bake. Copy the resulting
`kitchen/ready/*.res` to `assets/frontier/kettle/` in a staging project.
A minimal project with that directory, `scripts/kettle/`, `shaders/kettle/`
and both tests suffices. Run the following in staging with isolated user data.

```sh
"$GODOT" --headless --rendering-method gl_compatibility --audio-driver Dummy \
  --script res://tests/frontier_kettle.gd
KETTLE_SHOTS="$scratch" "$GODOT" --rendering-method gl_compatibility \
  --audio-driver Dummy --resolution 960x540 \
  --script res://tests/frontier_kettle_views.gd -- \
  orchard:stove:0 autumn:shelf:1 prism:table:2 reed:meal:0 ember:pour:2 \
  fen:handle:1 steppe:small:0 prism:low-shelf:2 ember:low-walk:2
```

The headless test checks native vertices, hand and crank clearance, occupied
seats, lens marks, deterministic re-entry, heat, rotation, serving, pause and
release. The GL test uses neutral supports,
two light pools and the room's stove, shelf and table camera marks. Other cuts
inspect the work from above and from the side. The fixture excludes actors,
room art, UI and game state. The last number selects the flavour. Pick
`cold` and `handle` for the same kettle with the heat off and on. Pick
`covered` and `meal` for the matching table views. The short pour is
sampled at .84 s in `pour` and `table`.

The normal fixture uses a 960×540 window, 100% scale, 2× MSAA and LOD
threshold 1.0. Prefix a view with `low-` for the initial portable Low scale
of 75%, MSAA disabled and threshold 1.5. The `small` view uses a separate
640×360 window. Camera rendering is fixed while capturing each plate.
