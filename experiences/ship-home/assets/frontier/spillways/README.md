# Spillways

Original Egregore meshes, tools and shaders, GPL-3.0-or-later. Both
surfaces borrow the distant lagoon's existing ripple map and local
colours. Their parent is the temporary walking field. There are no
changes to the shared coast, its materials, the seabed or the collider.

## Water

[The rim](../../../scripts/spillways/rim.gd) reads the 112 straight
edges from the actual outer water ring. Each of the six pouring arcs
also has the original angular interval, first row depth and outward
curvature from IslandCoast.add_falls. The wash extends 24 m upstream.
At a spill the triangular strip turns down the first row of the veil.
Elsewhere it folds back onto the lip.

[The roller](../../../shaders/spillways/roller.gdshader) samples the slow
refracted bed, faster water and fine froth in different coordinates.
The long runs open into double scallops. Pressure lifts the surface
before it turns over. Through the drop its phase matches the waterfall.
The moving film reads the sheet's flow_time after coast.animate.
The unmodified underlying Atlas water continues to use TIME.

[The second surface](../../../shaders/spillways/collar.gdshader) is a
group of closed ribbons at the waterline. The four separate cylinders
leave spaces between the floats. A packet, sternwheel or jet profile fits both hulls in each family.
The two moving hulls keep the same
swell phase as the island bank. A dark reflected edge is followed by
a loose line of foam on the windward side. The vessels own their
propulsion effects.

## Field integration

Use [Wake](../../../scripts/spillways/wake.gd) as an identity child of
FrontierField on distant islands, before assigning the outdoor layers.

```gdscript
var wake := Wake.new()
field.add_child(wake)
wake.mount(field)
# Supply only existing, visible bodies in FieldLanding coordinates.
wake.set_platform(deck.transform)
wake.set_boat(false, deck.transform * cargo.transform)
wake.set_boat(true, deck.transform * ferry.transform)
# Update moving placements first, then tick outdoors after coast.animate.
wake.tick(dt, camera.global_position)
# Remove individual boats by type, or drop all contacts at once.
wake.clear_boat(true)
wake.clear_platform()
```

Deck and vessel origins are at loading height, 0.85 m above water.
The local X axis of a boat points toward its bow. Supply updated poses
as the craft move. A stationary mooring requires only one call.
The global camera can cut directly to any real lip. Zero time steps
permit a new eye without advancing the scene. Nothing persists across
visits, and a field without a staffed landing still has spillways.

The rim holds at most 13 adjacent segments. Moving the eye by 3 m
can revise that window. Only a changed set uploads new transforms.
The scenery setting controls the 32, 46 and 60 m ranges. Waterline
contacts fade earlier. Both surfaces are shadowless and depth tested.
The draw limit is one for the rim and one for all floating bodies.

## Reproduction

Run Godot 4.7.2 on an isolated staged client including tests and
`tools/spillways`. Give the [baker](../../../tools/spillways/bake.gd)
an existing, empty output directory. Compare two independent runs
before copying the four resources into the staged assets.

```sh
godot --headless --rendering-method gl_compatibility --path "$SHIP" --script res://tools/spillways/bake.gd -- "$OUTPUT"
godot --headless --rendering-method gl_compatibility --path "$SHIP" --script res://tests/frontier_spillways.gd
SPILL_SHOTS="$SHOTS" godot --rendering-method gl_compatibility --audio-driver Dummy --resolution 960x540 --path "$SHIP" --script res://tests/frontier_spillways_views.gd -- 96B pour motion=pour
```

[The geometry check](../../../tests/frontier_spillways.gd) compares
the real water mesh and pouring faces on original Atlas islands, then
exercises transformed, departing and released vessels. [The field
check](../../../tests/frontier_spillways_views.gd) uses the real outdoor
lighting and portable Medium settings. Each pair hides only the detail,
then requires the original bytes to return. Add `host` to require the
field hook. The default also accepts a standalone attachment. Select
`face` or `still` for lower or quieter water. With the wharf installed,
select `rail,berth` for the eye on the pier and the outside view. Add
`boats` to instantiate both actual vessels, or `combined` in the view
list for a deck close to a fall. Optional `rain` and `night` use the
island's own weather and light.
