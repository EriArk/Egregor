# Hearth · the window under the row

One local gathering room for a real residential address. The porch, guest
selection, supper, dialogue, controls, persistence and return belong to the
visitor host and the other room kits. This kit draws the house and supplies a
single walking body. It never reads the player profile or the wall clock.

## Walking through the house

From the porch arrive on the long runner facing the planted court. A pair of
pull rings, an amber rosette and the narrow rug mark the way back. The
gathered cloth in front of each well makes the serving recess easy to read
from the door. The work surfaces face each other with a clear crossing
between them, so the visitor can go to either one first.

* Turn left to the open grate. The hob sits on a low copper and iron range.
  The local trade is impressed into the hood. When the host heats the
  kettle, the grate, needle, embers, light on the planks and warmth on a
  nearby character all change together.
* Cross to the pantry on the right. Three baskets fit along its bare maple
  counter. The regulator reads the island's actual daylight fraction. The
  pendulum, leaves, fire and floating motes move with the supplied clock.
* Come back to the long side of the table. Leave the end chairs to the
  neighbours and the far side to the cook. The glazed court lights the
  diners from behind, with a pool of warm light from the wheel above.
  The wide table lens keeps the party in the left side of a 16:9 picture.
  Individual speaker portraits belong to the party.
* Either end of the table leads into the window aisle. There is room
  beyond the host against the sash. Look past the herbs to the stepped beds,
  lamps and stream, then continue round the opposite chair. No room prop
  needs to be moved. The walk remains open after both neighbours arrive.
* Back at the door the two recessed presses and the matching trade emblems
  frame the return point. The host chooses the moment to take the visitor
  back upstairs.

Use these shared local marks in metres. The uninterrupted floor is at zero,
the inside of the walls at X ±4.4 and Z ±4.0. The rear window faces −Z.

| Place | X | Z | Contact or clearance |
| --- | ---: | ---: | --- |
| Arrival / leave | 0 | 3.14 / 3.60 | Floor, door behind the visitor |
| Stove / pantry | −2.57 / 2.57 | .80 | Visitor on floor |
| Hob | −3.52 | .80 | Top .885, plate radius .335, clear square ±.42 |
| Buffet | 3.52 | .80 | Top .885, clear X ±.375 and Z ±1.1 |
| Table | 0 | −1.38 | Top .761, oval radii 1.48 × .825 |
| Table approach | 0 | .09 | Floor on the near side |
| Chairs | ±1.90 | −1.38 | Seat .45, backs at least .22 behind root |
| Cook | .48 | −2.78 | Reserved floor radius .32, body owned by party |

## Integration

Add a fresh `res://scripts/hearth/room.gd` at identity below the room root.
It is safe to translate the whole room, including to a field height of 580 m.
Use the host's `layer` collision mask and `light` visibility mask. Keep the
camera's walking collision probe on that same floor layer. Call
`build(spec)` once with the surveyed biome, style, layout, craft, address seed,
stage and day. Pass `tick(dt, eye_global, state)` with the live visit values.
A paused motion clock uses zero delta. Stage 1 hangs the pennants. Stage 2
keeps the pennants and adds a pressed-flower chain and hanging lights to
each side window. No outcome is stored here.

`lens(key)` returns a local camera transform. The host composes this with
the room's global transform, uses 50° vertical FOV and hides the player
for a counter or conversation cut. Use `stove`, `shelf`, `table` for the
left-hand subjects and `window` for an unobstructed wide study. A near
plane of .04 m, far plane of 30 m and no outdoor fog work well here.
The room supplies its own light on the architecture. Retain diffuse room
light on the people and dishes. Two small shadowless lights warm them.

Call `drop()` before freeing the room. This closes its collision layer
and hides the house right away. No signals, singleton or independent
process callback survive the visit.

## Making the kit

All pieces are original models built with the Echo Orchard mesh writer,
the single-threaded Anchorage light tracer and the Lantern surface packer.
The existing wharf grain map is shared while it is resident. Mesh colour
alpha identifies a finish for the opaque shader, never transparency.
The actual sash bars, sill, service cases, chair legs and table throw
shadows into a 288 × 320 map of the floor and worktops. The runner and table rug
share a mipmapped atlas of three original weaves. Each address picks
stepped lozenges, braided shuttles or a compass rose. Daylight is independent of
the warm light, so changing illumination never requires another bake.
Each wall and work surface has its own bounds. The foyer view can skip
the kitchen and back wall without a script visibility loop.

| Source | Role |
| --- | --- |
| `studio.py`, `shell.py` | Carved wood, fittings, double doors, open presses, mullions and plank floor |
| `vaults.py` | Terrace masonry lunette, estuary bent timbers and pointed lights, basin mineral coffers and faceted lights |
| `furniture.py` | Planked oval, two upholstered chairs, drawer pulls, grate, clocks and both work surfaces |
| `garden.py` | Blossom tree, autumn maple, reed fans, crystal cuts, willow, mesa grasses and caldera beds |
| `keepsakes.py` | Twelve district tools repeated as small impressions on each overmantel |
| `textiles.py`, `weaving.py` | Folded blinds, curtains, pennants, flowers and figured rugs |

Run from the game source using Python 3.11+, a C++17 compiler and Godot
4.7.2. Use an unused **absolute path outside the checkout**. The script
isolates its project and caches, builds one piece at a time and never
imports this game.

```sh
GODOT=/path/to/godot bash tools/hearth/rebuild.sh "$SCRATCH/hearth"
diff -qr assets/frontier/hearth "$SCRATCH/hearth/ready"
```

Optional names after the scratch directory select a subset, for example
`vault_estuary garden_fen trade_loom cloth_gallery wool`. A change to one
fixed piece regenerates the whole shared lighting group. Runtime requires
only the native resources, scripts and shader.

## Focused checks in a staged copy

* Run `--headless --fixed-fps 60 --script res://tests/frontier_hearth.gd`.
  It mounts real packed meshes across all seven biomes, three layouts and
  twelve trades, checks contacts and the four lenses, sweeps the reserved
  surfaces and walks with the SDK motor and a live spring arm. Reserved
  cylinders stand in for the other kit's bodies only during the walk.
  Both directions, the occupied rear aisle, ceiling and release are covered.
* For pictures set `HEARTH_PHOTOS` to an existing absolute scratch folder.
  Use Compatibility, Dummy audio, `--resolution 960x540 --fixed-fps 60
  --script res://tests/frontier_hearth_views.gd`. Select short lists after
  `--` such as `orchard-entry-day reed-window-dusk prism-stove-hot`.
  Available light states are `day`, `dawn`, `dusk`, `night` and `hot`.
  Other views include `table`, `shelf`, `chair`, `grate`, `exit`, `side`,
  `loft`, `aisle`, `floor` and `bed`. The fixture samples for holes in
  the hull against a saturated background and checks the bare tops at 315
  points on the native triangles. A hot stove shot includes a second, cold
  frame at the same instant to check the grate. It photographs only this kit.
  Host acceptance still needs the real people, service, prompts and return.
