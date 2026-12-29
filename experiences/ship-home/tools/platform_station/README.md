# Departure instruments

The passenger shelter uses the front left bearing of the flight office.
The new return spans the existing seats between that bearing and the side
windscreen. The other end of the flight desk, the officer, original ferry
sign, reader and two inlaid paths have their old positions.

* Prism has a ridged amethyst fanlight and an open orrery. Three planets
  travel around a counter-rotating sun.
* Cinder has a louvred canopy and an exposed gear train. The 20-tooth and
  10-tooth wheels share a pitch and turn in opposite directions at 1:2.
* Sounding has a curled deep-sea canopy, tuned metal pipes, a turbine and
  a swinging tide gauge.

## Host

Mount `scripts/platform_station/stop.gd` at identity under a landed station.
Pass the field and its live destination slots to `build(shore, destinations)`.
Call `tick(dt, camera)` on the existing field clock. The host attaches its
own passenger at `guest`, then assigns the field layer. Both `guest` and
`portrait` are stop-local transforms. Compose them with the stop transform
when using world coordinates. The optional speaker view takes a vertical
field of view of 50 degrees.

The left-end departure rail is bolted to the unoccupied part of the counter.
It shows the host's actual slots in order. Each card is a pair of engraved
plates with its own rocker. The wheel, overhead vanes and moving indicator
are decoration. Their positions imply no wait, deadline or selected ride.
Passing an empty list removes both pieces while leaving host children alone.

The kit has no controller, actor, light, collider, automatic clock or game
state. Two opaque surfaces use the existing quay material on the structure
and a local vertex drive on the mechanism. Six pre-cut cards share one
mesh with the wheel and traveller indicator. Unused cards collapse to a
point inside the housing. No fonts, labels or mesh rebuilding at runtime.
The frame uses Lantern projection LODs. The drive retains the hinge and
gear detail up to the whole stop's 108 m visibility limit.

## Original art

From the source directory containing `tools`, run the bake with a new,
empty destination path outside the source tree.

```sh
GODOT=/path/to/godot-4.7.2 tools/platform_station/rebuild.sh /tmp/boarding-art
```

The script creates its own small project in that directory. It uses Python
3, the existing Lantern and anchorage joinery, and a headless invocation of
the Godot compatibility renderer. Optional additional arguments select
`prism`, `cinder` or `sounding`. Review the native meshes in `ready/` and
copy them to `assets/frontier/platform_station/`. The working streams and
project are disposable. The six exports in Git suffice at runtime.

## Checks

Use an isolated game stage and disposable user data. Run
`tests/frontier_platform_station.gd` headlessly at fixed 60 Hz for all
station addresses, the possible combinations of five other stops, the
swept mechanism, both walking directions and the passenger view. Run
`tests/frontier_platform_station_views.gd` graphically with GL compatibility,
960×540 and `FRONTIER_SHOTS` set. It uses the actual station landing,
officer and field cameras in the portable Medium profile. Before/after
images measure only the shelter and departure instrument. Where the rider
module is absent, the separate portrait check uses an existing standing rig.
The gameplay host owns the final identity, ride, journal and interactions.
