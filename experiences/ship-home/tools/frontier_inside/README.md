# Frontier mill interiors

The field host owns the visit. This kit draws one workshop, places its floor
and animates a local craftworker. There is no process loop, input binding,
profile read, quest, timer, money transfer or stock change in the room.

## Visiting

Use the built district's `Survey`. Its plots, trade and climate already account
for the differences between old ports and newly established colonies. No second
survey, worker registration or change to the street is required.

1. `Workshop.door(plan)` gives the field-local transform of the door leaf, to the
   left of the goods window. Its +Z points out onto the porch. Check reach on
   foot. Save the entry transform for the visit.
2. Attach `Workshop.new()` to the field on entry. Set its position to
   `Workshop.OFFSET` before calling `build(plan, Field.FLOOR)`, then assign the
   field's visibility layers with `Field.layer(shop)`. The room fits below
   even a crown island's collision mesh.
3. Place the walker at `shop.position + shop.spawn` with `shop.yaw`. Keep the
   field floor mask and the player's chosen view and boom length. Centre the
   third-person arm on X and use a short indoor far plane (22 m).
4. Pass room-local feet to `tick(delta, feet)`, `outside(feet)` and
   `nearby(feet)`. The room's recovery check replaces the island bounds during
   a visit. Pass the existing daylight fraction to `illuminate(day)`.
   `nearby` returns `"desk"`, `"gate"` or `""`. Local markers are `desk`
   (bell), `approach` (customer feet) and `gate` (inside sill).
5. Call `react()` for a successful interaction. The button yields, the worker
   looks up and slides a sample forward. The host owns all text and outcomes.
   Use the site key as identity. `worker_name` and `Workshop.craftsperson(key)`
   are localized display names.
6. Restore street camera settings and return onto the porch at
   `door * Vector3(0,.08,1.54)` facing away from the building. Hide and
   free the room on departure, recovery or visit teardown. Do not persist
   an indoor position as an island spawn.

## Work bays

| Survey craft | Moving equipment | Hand sample |
| --- | --- | --- |
| mine | forge hammer | billet |
| council | orrery | book |
| nursery | seedling lamp | potted start |
| research | indexing specimen rack | test tubes |
| exchange | gear and weighing station | spare part |
| fishery | catch on a hanging gaff | fish |
| range | spinning wheel | skeins |
| lodge | hanging trail lantern | bedroll |
| homes | oven and rotating bread stone | loaf |
| loom | shuttle | folded bolt |
| glass | suspended cut glass | prism |
| coolant | condenser fan | capsule |

The sill carries a miniature of local geology or plants. A fen willow, reeds,
a crystal outcrop, basalt, ochre mesas, a flowering tree or an autumn crown
accompanies the appropriate district roof and dyed trim. Two side pendants
and the indoor mat lead back to the door.

## Rebuilding and checking

From the Ship Home source directory use Python 3, a C++17 compiler with
OpenMP, Embree 4 and Godot 4.7.2. Point `GODOT` to the executable. Run
`bash tools/frontier_inside/rebuild.sh /absolute/path/to/new-scratch-dir`
with the output directory outside any game or source tree. The default is two
threads and 24 samples. Copy only the resulting `inside/` contents into
`assets/frontier/inside/`. Import and run tests on a staged game with its
normal SDK and isolated user directories.

The recipes use Lantern's foundry, the atelier and pier fittings, village
joinery and actual district window stock. Lighting, compressed meshes and
distance LODs are built offline with Lantern's integrator and packer. The
moving pieces carry their own pivot. Keep array attribute compression and
save the resource itself without a second compression pass to shorten entry.
The floor light map is shared. Each work mesh embeds a 256×160 luminance map
of the two benches and worktop. No Python, Embree, build tools or source
meshes are required in the game.

* Run `--headless --fixed-fps 60 --script res://tests/frontier_inside.gd` to
  exercise the real generated field, porch, walker, cabinet, camera, exit,
  reaction, jetpack clearance, localized names, re-entry and teardown.
* Set `INSIDE_SHOTS` to an output folder and use the Compatibility renderer
  at 960×540 with `--script res://tests/frontier_inside_views.gd`. Select
  individual shots after `--`, e.g. `loom-entry homes-bell mine-spring`.
  Include an address for a second version of a craft, e.g. `mine-244E-entry`.
  Optionally set `SHIP_TEST_DESCRIPTOR` to a local synthetic SDK pilot for
  third-person views. The gallery uses the portable Medium preset and includes
  `door`, `spring`, `aisle`, `back`, `entry`, `night`, `bench`, `bell`, `left`,
  `right` and `exit` for each trade.

These fixtures emulate the host's placement calls. The host's prompt,
admission, business logic and cancellation paths need their own checks.
