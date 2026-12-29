# Off-pad touchdown sight

The optional site picker mounts `scripts/frontier_reticle.gd` under
FieldLanding, beside the exterior. Call `build(industrial)` once, pass
the complete Ground query to `aim(site)` when moving or turning, and use
`tick(dt)` for the slow light sweep. Free the sight before descent or
when cancelling. The caller controls the lens and exterior visibility.

A check inside a circle indicates a solution. The warning diamond means
the query failed. Only a specific failed support gets a broken ring and
an upright cross. If a steep rise puts the contact outside the frame,
the cross moves to the upper end of that guide. The circle stays on its
triangle. Dots are solid on accepted sites. The outside scale
fills clockwise as the leg extends from 2.51 to 5.21 m. A gold arrow
points from the starboard lift towards the first step. An unconfirmed
exit stays hollow and a denied exit shows a no-entry bar. All units are local to
the shore, with the nose along −Z.

## Rebuilding the relief

Use a staged, imported Ship Home tree with the SDK and market present.
Copy this tool directory into the stage if staging excludes tools. Run
Godot 4.7.2 from the staged root with an absolute scratch directory.

```sh
RETICLE_BUILD="$scratch/maps" "$GODOT" --headless --rendering-method gl_compatibility \
  --path . --script res://tools/reticle/bake.gd
diff -qr assets/reticle "$scratch/maps"
```

The baker samples Wayfarer's active close hull, canopy, nacelles and
tunnel, and Bison's procedural exterior in its field configuration. Each
512² mipmapped image covers 16 m square. The channels encode signed
outline distance, top height, lighting and panel edges. Inspect changes
to either hull before copying the two output resources. Nothing bakes
during a visit.

## Checks

Run `res://tests/frontier_reticle.gd` headlessly and with a display.
The graphical run additionally checks actual MultiMesh positions, tilt,
travel and fault selection. After staging FrontierGround, run
`res://tests/frontier_reticle_views.gd` at 960×540 with
`FRONTIER_SHOTS` pointing to a private absolute output directory.
It uses the actual island mesh and shore lens, samples the luminance
range around the projected contacts and compares draw counts with the
sight hidden. Supply capture names after `--` to limit the run, for
example `-- ridge foot cliff bison`.
