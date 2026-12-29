# Atlas station crowns

The two visible sections belong to the original `OuterPort` in the distant
Atlas. The only host hook is `Crown.mount(hub, entry, family)` at the end
of `Ports.mount_distant`, after the pavilion. Use
`res://scripts/anchorages/crown/crown.gd` for the preload. Leave the
hand-built ports, the original mesh, signal order, negative-X landing pad
and the pressure room alone.

## Sockets and profiles

All dimensions are metres in the existing hub frame, Y up. The gallery
looks out towards the apron along −X. Each address has one machinery
assembly and one trade balcony. The fourth column gives example public
addresses, including the station suffix.

| Host | Physical seat | Interchangeable sections | Examples |
| --- | --- | --- | --- |
| Prism | Upper collar around the 14 m radius mast at +82. Arms stay across the inclined meridian. | Timing wheels, glazed relay fans, a tuning comb and paired dials. | EG–0018A, EG–0069A, EG–0016A, EG–0014A |
| Cinder | Four caps on the 81 m diagonals at +61. Rotate by whole quarter turns. | Tug in a service cradle, blower with an open bearing, lifting jibs and paired pipe headers. | EG–0047A, EG–0138A, EG–0068A, EG–0015A |
| Sounding | Annular manifold on the +46 m pressure cap, clear of the dishes. | Separation drum, two spiral cold traps, flask bank and six collecting trays. | EG–0045A, EG–0012A, EG–0013A, EG–0097A |
| Transfer | Twin supports at X = −56, Z = ±3.8 over the existing transfer truss. | Winter garden, freight hoist or timing office, each with a veranda or weather post. | EG–0014A, EG–0012A, EG–0097A |

The existing workshop family selects the machine kit. Independent samples
of the versioned station key select its form and bearing. Every station A
has a settled island B. Its real export class determines whether this stop
receives provisions, machine parts or lab supplies. Its original survey
width and coast angle determine the balcony size and handedness. Neither
the current terrain modifiers nor the state of a personal project move
these sockets. The fixtures illustrate that locality without creating
a new dock, purchase, cargo, service, visitor or destination.

The vertex shader keeps the original Lantern finish numbers in the low
four bits of the colour alpha byte. The frosted panes and pilot lenses
use 12–14. A further 16 rotates the marked vertices about an X bearing,
32 about a Y bearing. UV holds the two perpendicular coordinates of the
centre in mesh space. Only the shaft contents move. The shader borrows
the hub grain and signal colours. There are no new lights, shadows,
physics objects, scripts ticking in the scene or retained mesh caches.

## Rebuild

Original Egregore artwork. The Python sources use the existing Lantern
foundry, Pier 03 mesh writer and Anchorage joinery. Python 3.11+ and
Godot 4.7.2 are sufficient. Run from the staged game's **source** folder
`experiences/ship-home` with a new scratch directory outside the checkout.
The script runs a separate, empty Godot project in scratch.

```sh
GODOT=/path/to/godot bash tools/frontier_crown/rebuild.sh "$SCRATCH/native"
diff -qr assets/anchorages/crown "$SCRATCH/native/ready"
```

Each packed mesh has one opaque surface and two explicit reduced index
sets. Keep the major support paths and recognisable openings in every
tier. Add new sections to the corresponding Python `PARTS` list and
`Crown.WORKS` or `Crown.GALLERIES`. Recheck every address before
changing the stable selector or the radial, draw or triangle limits.

## Verification

Use a disposable imported project with the Avatar SDK and isolated XDG
directories. Run the following scripts via Godot's `--script` option,
using the compatibility renderer. Visual tests use the portable Medium
settings on the host. They do not measure the handheld GPU.

* `res://tests/frontier_crown.gd` checks all native vertices, revolutions,
  apron clearance, sockets, neighbours, passenger lanes, repeated mounts
  and object release. Use `-- isolated` only for a worktree awaiting the
  single host call. Also run `res://tests/anchorage_atlas.gd` to sweep the
  hull, park Wayfarer and walk to the desk.
* `res://tests/frontier_crown_budget.gd` needs a display. It measures paired
  draws and primitives on the same approach in both directions, ending
  with a complete sweep of the live catalogue.
* `res://tests/frontier_crown_views.gd` uses Frontier Scout for fixed
  orbit, flank, underside, quay, walk, arrival, desk and cruise pictures.
  Set `CROWN_SHOTS` to an output directory. Optionally select cuts with
  `CROWN_VIEWS=orbit,quay` and addresses with `-- 18 47 97`. Each pair
  toggles just the added assembly. Use `CROWN_AFTER_ONLY=1` for a gallery.
* `res://tests/frontier_crown_pilot.gd` uses the actual cockpit, landing
  and passenger cameras with the HUD hidden for captures. Use
  `--fixed-fps 60`, `FRONTIER_CAPTURES_ONLY=1` and `FRONTIER_SHOTS`.
  Addresses use the same one-based numbers as the gallery. The separate
  `frontier_passenger.gd` fixture checks the physical walk, aborted ride,
  failed save and return trip.
