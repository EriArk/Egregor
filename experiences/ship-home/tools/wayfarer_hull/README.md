# Wayfarer exterior

The near view uses the native resources in `assets/ship/wayfarer_hull`.
`scripts/ship_exterior.gd` keeps the previous flight markers, distant hull
and Bison switch. Set `local_ship` before adding the local vessel to the
tree. An observer can request the same close view with `detailed_ship`.
Ordinary traffic continues to use the single original hull. The detailed
model hands over to that hull at 115 m. The seated pilot appears only when
`set_helm_occupied(true)` is active, on the exterior layer, within 32 m.

## Building the meshes

From `experiences/ship-home`, use Python 3.10 or later, a C++17 compiler
with OpenMP, Embree 4 with development headers and its TBB runtime, and
Godot 4.7.2. These build tools are unnecessary on player devices.

```sh
export GODOT=/path/to/godot
job="$(~/.local/bin/pc-scratch new)"
bash tools/wayfarer_hull/rebuild.sh "$job/bake"
diff -qr assets/ship/wayfarer_hull "$job/bake/wayfarer_hull"
```

The build writes only to a new directory. On other systems, use a fresh
disk-backed build folder for `job`. Review and copy changed `.res` files
before finishing that directory. Use the default 36 samples for a release
comparison. Lower `SAMPLES` for lighting drafts.

- `shell.py` and `keel.py` form the skin, lift aperture, lighting, ports
  and retractable projectors. `engines.py` makes the pylon, yoke and pods.
- `bridge.py` and `pilot.py` build the miniature room and occupant behind
  the curved transparent canopy. The walkable room has its own scale.
- `lock.py` generates the pressure tunnel, shutters, nested ramp and rails.
- `joints.cpp` checks mesh contact to 1 mm. The four fixed meshes must form
  a single connected assembly. Each moving piece is checked separately.
  The pressure shutter has ten separate panels. Billboard glints and signal
  flashes are excluded. This check allows the open shaft and stern hatch.
- The build shares the Pier 03 mesh writer and Lantern Station light baker
  and mesh packer. `polish.cpp` adds a directional and local light field
  to the cream and teal plating. `pack.gd` saves the meshes, mipmapped
  enamel and coarse collision envelope. The runtime materials also use
  the existing Pier 03 grain texture.

## Exterior coordinates

Dimensions below are in metres, with +Y up and the bow facing −Z. All
positions are relative to `exterior.tscn`. The equator follows
`x = 6.391 sin(a)`, `z = 0.26 − 6.550775 cos(a)`. Its axial extremes are
−6.291 and 6.811. The skin functions `crown(x, z)` and `keel(x, z)` in
`shell.py` give the reference curves away from the bridge and stern cutout.

| Part | X | Y | Z |
| --- | --- | --- | --- |
| Canopy foot, ellipse | ±3.150 | crown | −1.540 ± 2.590 |
| Roof lip, ellipse | ±1.918 | 1.365 | −1.374 ± 1.579 |
| Roof centre | 0 | 1.727 | −1.374 |
| Nacelles, radius about 0.85 | ±3.790 | 1.420 | 3.380 to 7.085 |
| Drive exits | ±3.790 | 1.420 | 6.990 |
| Lift emitters | ±3.920 | −1.490 | −3.720 and 4.240 |
| Visitor shaft axis | 0.560 | vertical | 1.140 |
| Sliding projectors | ±3.850 | −0.380 | −2.750 to −5.350 |
| Stern surround | ±1.970 | −2.752 to −0.448 | 5.830 |
| Load space, 0.233 corner radius | ±1.600 | −2.580 to −0.620 | 2.360 to 5.480 |
| Inner shutter | ±1.46 open | centred at −1.600 | 2.080 to 2.340 |
| Outer shutter | ±1.60 open | centred at −1.600 | 5.607 |
| Carrier rails | ±0.390 | −2.564 | along Z |
| Ramp hinge, `BAY_SILL` | 0 | −2.580 | 5.750 |
| Extended toe | 0 | ground | 11.600 |

`set_inner_door(t)` slides five nested panels per side.
`set_bay(doors, extension, ground_y)` feeds two linked shutters around
the corners, then extends the ramp. Both inputs are fractions from 0 to 1.
The caller sequences the pressure cycle. The ramp remains housed until
the outer shutters are fully open. For a flight launch leave extension at 0.

The three 2.390 m leaves have widths of 2.720, 2.524 and 2.328 m. Each
surface sits 0.047 m below the previous one. A 0.210 m bevel joins each
overlap, and a 0.250 m taper brings the last edge down to the landing pad.
The pitch and overlap adjust together to keep `BAY_RUN` at 5.850 m.
Sample `bay_height(z, ground_y)` at both axles on the extended ramp.
It returns the bay floor before the sill and pad height beyond the toe.

## Verification

Run `tests/wayfarer_hull.gd` from an imported, isolated game tree. The
graphical run also checks the deployed projector transform, which needs
real MultiMesh storage.

```sh
"$GODOT" --headless --path . --script res://tests/wayfarer_hull.gd
"$GODOT" --path . --rendering-method mobile --script res://tests/wayfarer_hull.gd
```

The test covers private and observer layers, traffic, occupied and empty
seats, EVA clearance, both pressure doors, 17 roller positions, five pad
heights, the return to stowed state, signals, projectors and switching to
Bison and back. Keep the numerical track in `scripts/wayfarer_hull.gd`
and its vertex deformation in `shaders/wayfarer_hull.gdshader` aligned.
After a geometry change, also run the boarding, EVA and lift tests and
inspect the vehicle path in the game.
