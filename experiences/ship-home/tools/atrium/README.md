# Outer-station concourses

Egregore, 27 December 2026 · distant ports ([13 §6](../../../../docs/history/issues/280.md), [30](../../../../docs/history/issues/307.md), [31](../../../../docs/history/issues/308.md)).

## Mount and return

The lift owner creates the room **only on entry**. Keep the pad, field
environment, directional light and camera configuration. The skyline can
remain visible. Mount at `Atrium.OFFSET`. The centre of the station at
x = 112 crosses both the Sounding mast and the tip of Prism's lower beacon,
even a hundred metres below the pad. The chosen offset clears the entire
panoramic bay, including the space behind the working track.

```gdscript
const Atrium = preload("res://scripts/frontier_atrium.gd")
var room := Atrium.new()
field.add_child(room)
room.position = Atrium.OFFSET
room.build(entry, field.FLOOR, art)
field.layer(room)
# For the existing FieldLanding visit loop
room.tick(delta, room.to_local(walker.global_position))
```

The positions below are local to the room, in metres. Transform the
markers into the same space as the walker before checking distance. The
host owns transitions, actions, menus, saves and teardown. Free the room
on departure. It has no autoload, audio, independent frame loop or input.

| Name | Value | Purpose |
| --- | --- | --- |
| `spawn`, `yaw` | (0, 0.08, 3.82), 0 | Facing the exchange, clear of the lift |
| `gate` | (0, 0, 6.58) | Return to landing, radius 2.06 m |
| `desk` | (0, 0.79, −3.28) | Exchange reader, radius 2.43 m |
| `approach` | (0, 0, −2.45) | Standing point in front of the reader |
| `waypoints` | spawn to approach | Central aisle, level in both directions |
| `train()` | Car position | Follows the reversible carriage |
| `machine()` | Pivot over the market | Fixed centre of the rotating instrument |

The two position methods return `Vector3.INF` before construction. The
host can read them after each tick and use `room.to_global(point)` if
its emitters take world coordinates.

## Construction

The signal key selects the same family as `anchorages/port.gd`. Separate
samples select enamel, upholstery, the two planters, luggage cart placement,
drive speed and tram phase. Existing Chubrik identities are derived from
the address and job. The station plate displays the one-based journal
address. The works car runs on a captive track outside the pressure glass.
It is scenery, with no ticket, passenger, network or inventory state.
Each clerk keeps a matching pattern on the blotter, a signal crystal,
a toothed bearing or a miniature buoy. These are part of the vault mesh.
The scale is set to the left of the return camera path. Its upper collision
follows the beam so the arm can pass above the shallow weighing pan.

| Family | Structure and work |
| --- | --- |
| Prism | A fan vault and optical cage above the exchange. A technician calibrates a smaller gimbal beside a rack of signal prisms. |
| Cinder | Steel gantries, insulated lines, a driven impeller, a pressure manifold and a compressor rack. |
| Sounding | Shell ribs and acoustic baffles. The watch stand faces a depth chart and three sounding buoys. |

All new geometry comes from the recipes in this folder. The bake reuses
the game's Pier 03 forge, Anchorage joinery, Lantern metalwork, Embree
integrator and native mesh packer. The runtime shares the existing grain
texture, light sprite material, resident rigs and hand solvers. Only the
selected vault, instrument and foliage become resident. The rigid meshes
carry material ID and tint in vertex colours with visibility and spill
in UV2. A 512² deck atlas covers the square from (−8, −8) to (8, 8) in
XZ. Its channels hold local visibility, lamp spill, window penumbra and
aisle pools. A 384 × 192 box-projected probe per family supplies reflections.

## Rebuild and check

Run from `experiences/ship-home` with Python 3.11+, a C++17 compiler
with OpenMP, Embree 4 development files and the game's Godot 4.7.2.
Use a fresh scratch directory outside the checkout.

```sh
export GODOT=/path/to/godot
bash tools/atrium/rebuild.sh "$SCRATCH/new-bake"
diff -qr assets/atrium "$SCRATCH/new-bake/atrium"
```

Run the following tests on a separate staged copy with the game SDK
and tests present and XDG data, cache and configuration isolated.
The first builds all 58 real Atlas entries, checks the floor, marker
locations, room bounds, collision registration and exterior clearance.
It also checks both workers’ hand contact, the two host position getters,
and the spring arm throughout the outward and return walk. ShipWalker
follows a circuit from the lift past the exchange, around the promenade
and both side bays, and back. It walks one example per family by default
or all 58 addresses with `ATRIUM_WALK_ALL=1`.

```sh
ATRIUM_WALK_ALL=1 "$GODOT" --headless --fixed-fps 60 --path "$SHIP" \
  --script res://tests/frontier_atrium.gd
ATRIUM_SHOTS="$SCRATCH/frames" "$GODOT" --rendering-method gl_compatibility \
  --audio-driver Dummy --resolution 960x540 --path "$SHIP" \
  --script res://tests/frontier_atrium_views.gd
```

The gallery mounts the actual field, exterior model, sun and environment.
Views named `spring`, `aisle`, `trade`, `turn`, `terrace`, `lounge`, `work`,
`back` and `gate` use the ShipWalker camera and spring arm with the
anonymous pilot. `wide` uses the maximum 3 m preference at spawn. The
`entry` and `reader` views use the real first-person setting at 1.15 m.
The others use the field lens at fixed review positions.
For individual frames append e.g. `-- prism-spring sounding-aisle cinder-reader`.
These checks cover local geometry and movement. The host integration
covers the actual lift round trip and trade transaction.
