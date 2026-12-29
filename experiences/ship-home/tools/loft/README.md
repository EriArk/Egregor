# Skyharbour · the watch loft

Original Egregore work for the 58 distant stations. The room is a pressure
vessel ten metres wide with three interchangeable sets of girders. Coordinates
are in metres on the watch socket, +Y up and −Z toward the receiving stage.

## Visiting

Fit `scripts/loft/gallery.gd` at watch with the closed lookout hidden. Keep
the vessel, visitor, officer and signalling equipment separate. The host drives
`build(spec)`, `tick(dt, eye_global, state)`, `lens(key)` and `drop()`. The last
call removes only the gallery's own assembly. Call it before freeing the visit.
The kit installs no input handler, independent timer, saving or quest logic.

Enter at (0, 0, 6) facing the panoramic seal. Two brass wires lead past a compass
in the deck to the console, then branch at the officer and survey. The operator
stands at (0, 0, 1.78). The bare top measures 1.72 by .64 at (0, .885, .84).
The top and the reserved instrument above it share one solid volume. Mooring
lights along the sill fill from the approach side. At the window jambs one
needle follows approach, the other measures clamp travel. The central viewing area
has no alpha blend, reflection texture, painted horizon or crossbar.

Turn left to the officer at (−3.25, 0, 3.20), speaking from (−2.18, 0, 3.20).
Cross directly to (2.72, 0, 3.20) and inspect the casting of the local B island.
The amber hole marks the actual landing pad. Height is exaggerated, with a
square root scale for low deltas. North on the dial is local −Z. The gilt
pointer runs on the upper meridian toward the centre as the vessel approaches.
The work displayed aboard the port and the export of its companion island
determine the two workshop niches beside the return lift. The lift emblem is
two downward chevrons in an illuminated gauge. Approach at (0, 0, 6.70).
The vanes over its two inspection lamps equalise with the actual clamp and
passenger hatch positions. These are repeaters without independent controls.

Use `gallery.global_transform * gallery.lens(key)` with KEEP_HEIGHT, 16:9, 50°
vertical and near .04 for signal, chart and door. Hide the pilot for cutaways.
Use the view lens at 34–50° for the berthed vessel or track the distant hull
from the same eye. The static signal view includes the final approach.
From ordinary walking height at the rear, the console screens the lower hull.
For an elevated establishing shot use (0, 2.84, 6.05), aim along (0, −.122, −1)
at 61° vertical. The tests check the full size envelope from this eye too. For
longer ranges the ferry is to the side of that fixed lens. Keep the host's
flight far plane, station sky and ambient fill. The metal, wood and pressure
glass have their own illumination, with two short shadowless fills for visitors.

## Castings

| Section | Seat and purpose |
| --- | --- |
| hull, deck, aft, lift, west, east, overhead | Watch-local envelope, x ±5, z 0…7, visual y 0…5. One continuous floor at y 0 |
| sill, laminate | Open to the dock across x ±3.60, y .70…3.72. Thin additive edge behind the guard |
| gauge, rail, shutters | Window barometers, escapement and sliding pressure vanes. Guide direction encoded in the vanes’ UVs. Maximum stroke .054 m |
| bracket | Signal pedestal. Top clear over x ±.855, z .53…1.15 |
| gimbal, relief, mini_* | Survey centre (3.755, 1.211, 3.20). Local surface normal (−.808, .590, 0), material-driven relief up to .173 m |
| prism | Porcelain fork ribs, refracting baffles, weighted astrolabe and suspension rods |
| cinder | Plate knees, punched trusses, pipe headers, pressure gauges and drum bearings |
| sounding | Curved copper vaults, pressure pipes, working lamps and radial diffusers |
| Crown works, gallery_* | The same 12 work and 6 export keys as the station exterior. Rear niches start at y .883 |
| pennants | A string of bunting at the lift beam on regular service |

Meshes are cast in final coordinates. Each section is a single material batch,
with stock projection LODs from the Lantern packer. The survey mesh keeps its
tessellation so vertex displacement can reveal the local coastline. The baked
shadow beneath the furniture is separate from the vertex contact and spill.
Only supplied state controls the pointer, light levels and pennants. Hold leaves
the hull in view with the moving indicator dimmed.

## Regeneration

Run from a source checkout with Python 3.11+, a C++17 compiler and Godot 4.7.2.
Use fresh scratch outside git, one thread and isolated XDG paths. Set GODOT
to the executable. The bake uses the project's existing Pier 03 forge, the
Lantern packer and the Anchorage light tracer. No external art or downloads.

```sh
bash tools/loft/rebuild.sh "$SCRATCH/cast"
```

A targeted recast can name sections after the path. For example, pass
`shutters rail gauge` to rebuild only the auxiliary mechanisms using the same
structural occluders. Rebuild everything after changing the fixed envelope,
light emitters or a floor contact. The rebuild never deletes the destination.

Copy the native meshes and shade image in `cast/ready` into
`assets/frontier/loft`. The four deterministic runtime UID files sit one level
above. The topographic image is a separate export. From an imported staging
copy of Ship Home with the avatar SDK present, run the following. Keep writes
and imports outside git.

```sh
"$GODOT" --headless --rendering-method gl_compatibility --path "$STAGE" \
  --script res://tools/loft/survey.gd -- "$SCRATCH/survey.res"
```

Install `survey.res` and the 58 `plate_*.res` files beside the castings.
Each station loads just its own plate. Moving the cursor updates the relief,
the palette and the brass landing mark without generating any terrain.
The 64×64 grid per island follows the real terrain sampler, including
terraces. The dispatch office owns route eligibility. A tile for a potential
colony only becomes selectable once the village has an operator. Regenerate
the survey when geography or the office catchment changes.

## Acceptance

Use an isolated staged game with the new resources in place. Run
`tests/frontier_loft.gd` headless at fixed 60 Hz. It checks the 58 real station
identities, support, open sight lines, contact volume, reserve for the officer,
both approach hands and actual motor walks. The test ends with pressure seal,
lift and jetpack recovery probes. Use `-- static` for the geometry subset only.

For stills, set LOFT_PHOTOS to an existing absolute output directory and run
`tests/frontier_loft_views.gd` in Compatibility at 960×540. Pass a few labels
from CASES after `--` to restrict the set. Pair `cinder-ready cinder-lift` to compare the two iris
positions under the same eye. This fixture uses the existing tram
to check framing against the sky and three pins to check the contact locations.
The fixture does not contain the new yard, switchboard, final ship, visor or
crew. Their combination needs a host visit. Captures and logs stay in QA.
