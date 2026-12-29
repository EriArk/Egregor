# Coasters at Skyharbour

Place `res://scripts/skiff/ferry.gd` under the approaching hull transform.
+Y is up, the bow faces −Z, exhaust goes to +Z and starboard is +X.
The protected box is ±(4.5, 3, 6.5) metres, including moving parts and
plumes. The dock owns flight, time, signal state and transfer. This module
adds no characters, collision shapes, input or changes to pilot ships.

Call `build(spec)` once. Six native surfaces represent one craft. The
family defines the working hull, windows and nozzles. The shared airlocks
include the three pads. The two deck fittings use `work` and `gallery` from
the Crown layout. `biome` from slot B after terracing specifies the cargo
frame and stripes. Supply `seed`, `stage`, `hand` (±1 facing the gallery)
and `light` (visual mask). `castings(spec)` returns the resource stems.
Include `assets/frontier/skiff/`, both shaders and the script in exports.

| Key in `sockets(spec)` | Pad centre | Outward | Lamp |
| --- | --- | --- | --- |
| port | (−3.60, 0, .70) | −X | 0 |
| upper | (0, 2.00, 0) | +Y | 1 |
| starboard | (3.60, 0, .70) | +X | 2 |

Each pad has .37 m of usable flat radius. The 24-sided face and rubber
bevel keep the same geometry across all detail levels. The open cylinder
beyond each disk has radius .72. Contact occurs at the plane of the disk.
Transform centres and normals through the ferry when the hull is banked.

Call `tick(dt, eye_global, state)` with visit seconds in `clock` and unit
fractions in `run`, `lock`, `thrust`, `door` and `pulse`. `lamps` is a
Vector3 in pad order. `selected` is −1 for idle, or the lamp index.
`stage` is 0, 1 or 2. `hold` cuts thrust and freezes the rotating shaft.
Skip the call when the host clock is paused. Call `drop()` before removal.

* Trim jets fire over .62–1.0 of the run. The main bells ease back at the
  same time. The clamps settle the cooling vanes.
* The sill lies at (hand × 2.584, −.912, −2.35). From door 0 to .57 the
  first board turns outward. From .17 to .78 the leaves separate. From
  .42 to 1 the outer tread unfolds about the moving knuckle. Closing
  runs the same trajectory in reverse.

## Source castings

* Redwing, Cinder. An iron prow below a screened wheelhouse, two
  copper-bound boilers on fork trusses and hinged baffles. Four afterdecks
  carry a recovery winch, air scrolls, crane or return coil.
* Petal, Prism. Diamond prow, wedge glazing, refrigerated side cases and
  solar louvres between articulated ribs. The transfer ward, heliostat,
  harmonic forks and seed vault share the upper shoe.
* Nautilus Bell, Sounding. Forward observation bell, pressure floats,
  lateral hydrophones and shrouded impeller. The aft platform carries a
  dewar bank, acoustic horns, manifold or sample carousel.

The exterior uses the units and light palette of Wayfarer and Pier 03.
A little steering station sits behind the canopy. `rib.py` reuses the
wharf forge to build lofted sections, swept skins and rolled frames.
`shade.cpp` takes 32 orthographic sky samples per surface for contact
shading. Only baked colours are stored. The high four bits of vertex
alpha select a mechanism, the low four select its finish.

## Rebuild

From Ship Home use Python 3.11+, a C++17 compiler and Godot 4.7.2. Choose a
new directory outside the checkout.

```sh
GODOT=/path/to/godot bash tools/skiff/build.sh "$scratch"/castings
```

Optional trailing keys such as `cinder` and `gallery_freight` restrict
the bake. Review `castings/ready/*.res` and copy them to
`assets/frontier/skiff/` in staging. The fixture uses the kit and tests.
The optional Atlas phase requires the real plan scripts and their imports.

```sh
"$GODOT" --headless --rendering-method gl_compatibility --audio-driver Dummy \
  --script res://tests/frontier_skiff.gd -- atlas
SKIFF_SHOTS="$scratch" "$GODOT" --rendering-method gl_compatibility \
  --audio-driver Dummy --resolution 960x540 \
  --script res://tests/frontier_skiff_views.gd -- \
  cinder:run:1 cinder:watch:1 prism:lock:-1 sounding:under:1
```

The geometry check reads every native index buffer. It checks motion
bounds for each vertex, the swept bounds of triangles near the three
approach cylinders, the inscribed radius of every contact sector,
steering state and teardown. The raw streams also work with the ship
contact checker. For example, after compiling
`tools/wayfarer_hull/joints.cpp` as `$scratch/joints`, run this from the
external `castings/raw` directory to inspect a stowed assembly.

```sh
"$scratch/joints" 1 cinder.bin airlocks.bin cinder_glass.bin \
  cinder_derricks.bin gallery_freight.bin hold_ember.bin
```

The paired drydock views show braking and berthed states at a fixed pose
from (hand × 25.6, 2.75, −7.2). The deck datum is −4.52. The fixture
omits station, gallery and clamps. The default captures use equipment
and registration seeds from sectors 140/A, 170/A and 48/A. A view
suffix of `-closed`, `-half` or `-open` overrides hatch state. Additional
shots accept `family:view:hand:job:gallery:biome`, such as
`prism:side-open:1:harmonic:watch:orchard`.
