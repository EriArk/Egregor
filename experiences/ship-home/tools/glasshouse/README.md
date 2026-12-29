# The departure gardens

Original Atlas exteriors in metres, local to OuterPort. Each station keeps its existing family, tram, transfer jetty and crown. Its stable address selects one of two vaults within the family, bloom colour and instrument phase. The occupied room replaces the view of the same garden during a visit. The planted gallery and the spiral lift stair on this exterior are scenery.

The floor centre is **(−66, 41, 32.5)** in the hub and **(46, 41, 32.5)** in Field coordinates. The long axis runs along +X. The support springs from the existing gangway for Cinder and Sounding, and from the higher outer chord at Prism. The old moving clock, flues and suspended tug are kept clear. The underside veranda, spiral and lamps are visible from below the station.

| Port | Section | Planting and instrument |
| --- | --- | --- |
| Prism | One tall optical vault or two pointed bays | Cascades of wisteria, pendants and an armillary |
| Cinder | Central or paired stepped clerestories | Citrus and red palms beside the heat ducts and slow fan |
| Sounding | Tapered shell with two different wave profiles | Blue lotus pools, reeds, nacre and a rotating tide dial |

## Host

Preload `res://scripts/glasshouse/dome.gd`. After mounting the two original crown sections, add a fresh instance under the real station hub and call `build(entry, family)` with the same arguments. Hide only that instance during the matching indoor visit. Restore it on leaving. The materials carry their own periodic motion, as on the original crown. There are no light nodes, physics or script ticks.

## Reproduction

Run from the game source with Python 3 and Godot 4.7.2. The script creates a new, empty offline project in an unused scratch path. It imports the repository's Echo Orchard mesh writer, Lantern joinery and crown spindle helper. It never opens this game project in an editor.

```sh
GODOT=/path/to/godot bash tools/glasshouse/rebuild.sh "$SCRATCH/garden"
diff -qr assets/frontier/glasshouse "$SCRATCH/garden/ready"
```

An optional list after the scratch path restricts production to named pieces such as `prism0` and `sounding1`. Each pair has opaque frames and outward-facing translucent panes. There are three authored tiers per piece. At distance the fine planting, railings and instruments are replaced by the major architectural forms, with glass retired first.

## Checks in a staged copy

Run `tests/frontier_glasshouse.gd` with the host hook, or append `-- isolated` before integration. This mounts every public station, tests the room switch and release, and checks all actual island tram lines in both directions. Run `tests/frontier_glasshouse_clearance.gd` to test the pressed feet against the original hull, conservative bands for all tiers, swept spindles and launch clearance. Numeric arguments restrict that test to zero-based region indices.

For the field and passenger comparison, run `tests/frontier_glasshouse_views.gd` in the same staged copy. Use `-- isolated` on a standalone branch. It checks the borrowed hub on three real serviced routes, mounts the scheduled stop, stands at the landed spawn, releases the port back to orbit and takes the incoming tram's own view. Headless mode checks the placements and framing only. On a display, set `GLASSHOUSE_SHOTS` to an isolated absolute directory for PNGs. Set `GLASSHOUSE_CONTROLS=1` to keep each matching frame with only the garden hidden. The deck, approach and tram checks measure the additional draws and visible contrast produced by the garden in its projected bounds. The optional `GLASSHOUSE_VIEWS` list accepts `deck,detail,tram,approach,orbit,range`. The range check isolates just the first garden, with five samples between 86 and 3800 m.
