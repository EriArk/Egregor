# Anchorages

The three working stations use one joint between the pad, the pressure
vestibule and the service hall. Their skyline, roof and instruments are
interchangeable. The original Lantern meshes and scripts stay in place.

| Site | Exterior reference | Inside the forward hall | Aft service |
| --- | --- | --- | --- |
| Prism Anchorage, 2 | Inclined meridian, paired relay lanterns and armillary transmitter | Glazed vault, optical timing shutters, plotted orbits | Signal office and salvage foundry |
| Cinder Anchorage, 4 | Heat exchangers, glowing impellers, overhead pipes and radiators | Service bells, cutaway bearing and insulated ceiling | Service shop and salvage foundry |
| Sounding House, 16 | Two offset receivers, buoy keels and a radome | Depth columns, nested sounding contours and acoustic baffles | Hydrography lab and survey contracts |

## Coordinates and gameplay

All dimensions are metres. Y is up. The walking plane at the centre of 01
is the origin. The station continues along +Z, with the interlocked leaves
at 9.35 and 13.00, the through passage at 20.72 and the service bench at
24.40. The old station node places its origin 3.9 m above the plane.

* `scripts/anchorages/port.gd` owns the exterior, clearance boxes and optic
  batch. The 16 m Prism hoop keeps its inclination, centre and open bore.
  The game still supplies the flight deck collider and the amber guide lights.
* `scripts/anchorages/rooms.gd` mounts the closed vestibule, hull colliders,
  scanner glass, counters, three local spots and interior details. The room
  owner still runs the leaves, interlock, stock, actors, production and use
  prompts. Room details follow regional staging. No extra real-time lights
  are added outside.
* Keep pressure surfaces in the same coordinates across both pieces. When
  changing any fitting, check the corresponding walking shape, the hull
  clearance test and the real third-person route.

## Sources and rebuild

Original geometry for Egregore. The Python recipes use Lantern's foundry,
apron plates, metalwork, turned profiles, fittings and the Pier 03 mesh
writer. The game also mounts Lantern's working leaves, cases, seals and
light sprites and shares the existing grain texture. Every other new mesh
and its local illumination can be rebuilt with Python 3, a C++17 compiler
and the game's Godot 4.7.2 executable. No downloaded meshes or Python
dependencies are required.

From the repository root, set `GODOT` and choose a new directory on local
disk outside the checkout. The shell script builds its own isolated Godot
project there. It never writes to the game project.

```sh
export GODOT=/path/to/godot
export PC_SCRATCH=/path/to/local/workspace
kit=experiences/ship-home/tools/anchorages
bash "$kit/rebuild.sh" "$PC_SCRATCH/anchorage-bake"
diff -qr experiences/ship-home/assets/anchorages "$PC_SCRATCH/anchorage-bake/anchorages"
```

`bake.py` seeds each piece by path. `joinery.py` contains the common profiles
and metalwork. `pier.py` and `cabins.py` build the shared vessel.
`meridian.py`, `facilities.py` and `instruments.py` contain the distinct
mechanisms. `habitats.py` makes three distant Atlas silhouettes.

`light.cpp` builds a triangle hierarchy and traces occlusion and light spill
into UV2. A 320 × 640 contact map covers the pressure rooms, with four
local reflection panoramas in a single 256 × 512 image. The floor contact
map and the shader share a 10 × 20 m projection beginning at (-5, 8) in XZ.
Finish numbers use the alpha byte. Slot 8 selects the station's enamel.
`pack.gd` uses Lantern's native mesh packer and stores compressed geometry
with projection-selected levels of detail. A separate index set preserves
the landing stencil and the tops of the steel plates from orbit.

## Checks

Run the tests in an isolated, already imported copy of Ship Home with the
SDK and vendor resources present. Give it fresh XDG data, cache and config
directories. The route test enters the actual staged game, checks the
registered hull against the artwork and walks a pilot all the way back
onto the lift at each station.

```sh
"$GODOT" --headless --path "$STAGED_SHIP" --fixed-fps 60 --script res://tests/anchorage_visit.gd
export ANCHORAGE_SHOTS=/path/to/local/frames
"$GODOT" --path "$STAGED_SHIP" --audio-driver Dummy --resolution 960x540 \
  --script res://tests/anchorage_gallery.gd -- 2-approach 2-final 2-gallery 4-gallery 16-gallery
```

The gallery uses fixed cameras inside the game and hides overlay layers.
Crew members still follow the active shift. Frame counters include the
visible game scene. Use the same renderer, settings and camera stops for
comparisons.

## Atlas transfer apron

Load `res://scripts/anchorages/port.gd` as `Ports`. The caller supplies the
Atlas echo dictionary and retains ownership of its ship, navigation,
camera, walker, passengers and interactions.

```gdscript
var hub := Ports.mount_distant(model, entry)
var plane := Ports.berth(entry)
var pad_in_model := hub.transform * plane
# On arrival, mount a disposable physics root at that same plane.
var on_foot := Node3D.new()
hub.add_child(on_foot)
on_foot.transform = plane
var stops := Ports.board(on_foot, entry, walk_layer)
var passenger_start := on_foot.to_global(stops.spawn)
var counter := on_foot.to_global(stops.desk)
```

* `mount_distant` adds exactly one child of the signal model. Its yaw and
  translation come directly from `entry.turn` and `entry.p`. It includes a
  fixed skyline, an outboard truss and all visible landing geometry.
* `berth` is a local transform from the pad into that root, offset
  (-112, 0, 0). The bow points along -Z. The pilot exits on the +X side.
  The rectangular landing surface is 24.4 × 27 m. Approach vertically.
  The largest raised paint, bolt and guidance detail in the 20 × 20 m
  clear area is under 2 cm. The walking plane is continuous at y = 0.
* `board` expects its parent already placed at the pad. It creates one
  static body on the supplied layer. Both anchors are in pad coordinates.
  From (10.15, 0.08, 1.40) walk along +X to (17.26, 0, 1.40). The reader
  is at (18.2, 0.94, 1.40). Free `on_foot` on departure. The parent model
  keeps its one signal and its original geometry.

`outpost.py` authors the apron, passenger bay and connection to all three
outposts. Its illumination is baked separately from the pressure rooms.
The 320 × 448 contact map covers the terminal from (12, -5.6) in XZ.
`cruise.py` builds a second, deliberately simpler version of each complete
silhouette. The packer puts both index sets in one ArrayMesh so a distant
ring stays connected. The outboard plates are embedded in the skyline.
Near the station, three sections add the actual apron and its fittings.
The region sampler selects a profile from each public station key without
adding a field to the echo or to saved state.

The Atlas check places every public outpost in an extra translated and
rotated model frame. For one example of each profile it sweeps a
20 × 18 × 20 m box through temporary triangle colliders, fits the actual
Wayfarer at the normal hover height and walks a capsule to the counter
and back. Set `ANCHORAGE_SHOTS` and run with a display to record views
such as `prism-moored`, `sounding-exit` or `cinder-skyline`. The ship in
the moored and return views belongs to this test only.

```sh
"$GODOT" --headless --path "$STAGED_SHIP" --fixed-fps 60 --script res://tests/anchorage_atlas.gd
```
