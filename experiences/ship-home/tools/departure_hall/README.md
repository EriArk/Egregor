# The departure garden

A pressurised passenger conservatory overlooking a real Atlas station.
The floor is 41 m above the pad at `(46,41,32.5)`. In hub coordinates
this is `(-66,41,32.5)`. The 29.6 m walk runs in the +X direction.
The lift opens onto the central walk. At the opposite end a tall
window frames the real harbour mast. The sky, ground crew, transit clock and services remain
with the existing visit.

## Mount and release

Attach one `scripts/departure_hall/hall.gd` to a station field with an
identity basis and position `Hall.OFFSET`. Leave the station, its
machinery and apron visible. While the room is occupied, hide the outside
version of the conservatory alone and restore its previous visibility
when leaving. The freight exchange occupies a different location.

* Call `build(entry, walk_layer, art)` after parenting. An address
  deterministically chooses an arrangement, a uniform and the enamel.
  Add the appointed traveller at `guest` when present. Apply the normal
  field layer to the room and actor. The address on the aperture uses
  the same local station number as the Atlas.
* All points and transforms are local. The visitor arrives at `spawn`
  facing `yaw`. From the lift there is a straight line to `approach`.
  Keep the existing interaction distances at `desk` and `gate`.
  Elsewhere `turn(local_position, to_lift)` returns the next clear
  point on the way to the lift or to the counter. The high window,
  binoculars, flower beds and benches are freely accessible.
* Call `tick(dt, local_position)` on the field clock. The clerk holds
  the ledger and looks up at the visitor. Six beds leave room for two
  lateral walks and an open circuit around the counter. A waiting
  traveller has a reserved space beside the counter.
* To speak to the guest, compose the hall global transform with
  `portrait` at 50° vertical. An optional 64° viewing shot uses
  `lookout(t)` with t advancing from 0 to 1 over about eight seconds.
  It moves between the plants and the hanging instrument to the
  service window. Keep the far plane at least 260 m for the outside view.
* The host owns the lens, visitor, appointment, offer, input and
  restoration of the outer view. Free the room on departure. It holds
  no persistent data or global cache.

## Architectural vocabulary

| House | Section and ornamental ironwork | Botanical collection |
| --- | --- | --- |
| Prism | A pointed glass nave rises to a ridge at 15.6 m. A brass armillary turns between the crystal pendants. | Wisteria is trained around an iron trellis. Hanging clusters change from violet to pale rose. |
| Cinder | Riveted copper lattice, glazed clerestory and a warm rotating impeller under the monitor roof. | An orange grove and long bronze-backed cycad leaves. |
| Sounding | A shell vault with a changing span. Suspended silver tines ring a revolving tide bell. | Reeds, hammered lotus bowls, flowering lilies and a floating lamp. |

Prism has a formal avenue with paired rows. The copper plant bays
follow the pitch of a sawtooth on Cinder. On Sounding the banks curve
away from the central passage. The projected light and shadows turn with each bed.

The planting order, offsets, regional exchange bed, livery and winding
are keyed by the original address. Profiles share a deck height and
fitting sockets. In each room the visitor can see both the local station
and the stars through actual glass. The mobile, clerk and book move.
The small lamp halos share one depth-tested pass. The reading light by
the counter is the only new live light.

## Authoring

All sources and geometry are original work in the existing Egregore
Lantern and Pier 03 foundries. `frame.py` defines the seven load stations
of each house, physical liners and sockets. `vault.py` and
`promenade.py` cover the hull and the walking surface. `office.py`
builds the iron leaves of the lift, service kiosk, ledger and reserved
guest bay. `mobiles.py` supplies three spindle assemblies. `botany.py`
grows seven separate plant and furniture tableaux, including individual
leaf ribs, branches and petals.

From the directory containing `tools`, with Python 3.11+, a C++17
compiler and Godot 4.7.2, use a fresh scratch destination outside Git.

```sh
GODOT=/path/to/godot tools/departure_hall/rebuild.sh "$SCRATCH/winter-garden"
```

The tool works in its own disposable project. `light.cpp` uses the
single-threaded Anchorage triangle hierarchy for vertex visibility and
light spill. The fixed furnishings cast shadows through the glazed ribs
onto a 384 × 256 floor field. A separate 256 × 128 panorama per house
carries highlights on brass, fired tile, water and glass. A separate
512 × 256 two-channel atlas stores floor contact and skylight coverage
for seven displays. It is traced on each actual bed, including foliage,
trellis and canopy, then sampled using the socket's exact centre and angle.
One sample covers the nearest exhibit on the tiled floor. At the counter,
an enamel screen behind the clerk blocks the bright centre of the sun
and a brass-edged fabric mat marks the waiting position.

The Lantern packer writes native projection LODs. The metadata on each
mesh carries its collision shapes and real lamp positions. Review the
25 native resources in `ready` and copy them to
`assets/frontier/departure_hall`. A part name after the destination,
for example `mobile_cinder`, isolates a single part. Selecting a bed
rebuilds all seven beds for the shared lighting atlas. A vault or
promenade selection includes its shell, walking surface and office for
the light bake. Rebuild all three houses after editing shared office
geometry.

## Verification

* In a disposable staged game with the SDK, run
  `res://tests/frontier_departure_hall.gd` headlessly with fixed 60 Hz.
  It checks real Atlas entries and the physical motor, glass, bearings,
  deck, turns, hand contact and camera path.
* With `FRONTIER_SHOTS` set to an empty local directory, run
  `res://tests/frontier_departure_hall_views.gd` at 960 × 540 with the
  compatibility renderer. It uses the existing field, mounted station,
  real guest and first-person visitor camera. Optional one-based
  station numbers after `--` select a subset. Default examples are
  EG–0018 A, EG–0047 A and EG–0097 A.
