# Tidal conches

Original Egregore models. The sculpt is procedural source in this folder and
the game loads seven standalone native meshes. Each animal uses one of them.
Within six metres a shared twelve-triangle disk adds the contact shadow
and reflected light from the paddles at the host's water level.
The Python source uses the standard library. No DCC tool, image, download or
Godot editor import is needed.

## Rebuild

From Ship Home, with Godot 4.7.2 on the path, choose an unused scratch path
outside the checkout. Set GODOT to override the binary.

```sh
bash tools/conches/build.sh /path/to/scratch/new-sculpt
```

Supply one or more biome keys after the path to limit the bake. Review the
counts and the seven outputs under `ready/`. The files belong under
`assets/frontier/conches/`. The script never overwrites game resources.

## Shape and motion

* `sculpt.py` uses millimetres, with the Y axis up and positive Z inland.
  The pose origin is the centre of the water film. Sweep sections, mantle
  pleats and feathers carry their own lower-detail index sets. A shared
  colour channel selects the finish in the nacre shader.
* `creatures.py` shapes the torso, face, muscular foot and fins. Its coat
  recipes are in display RGB. The two little ones shelter on the surface
  beside the adult. The specimen is a separate sliver of fallen nacre.
* `shells.py` contains seven growth patterns. The number of turns, valve
  pleats, quartz cuts, spire seams, petal ridges and gill fronds can be
  edited independently. The marsh light has a two-part weighted stem.
* `bake.gd` packs positions, normals, paint, rigging, two sets of simplified
  indices and rest pivots. Keep the resource compression lossless. Packing
  positions into a normalized bounding box shifts the joint centres in
  GL Compatibility. Pivots are absolute metres in mesh metadata.
  Keep them in the same order as `Animal.PARENT` in `scripts/conches/`.
  Bones 0–3 support the mantle, house and head. Pairs 4–17 carry eyes,
  pupils, feelers, fins and pads. Bones 18–21 move dorsal ornaments, and
  22–24 are the independent scale and young.

## Inspect

In a staged game, run `tests/frontier_conches.gd` headlessly or set
`CONCH_SHOTS` to an existing private directory and run
`tests/frontier_conches_views.gd` with GL Compatibility at 960×540.
Both fixtures use the atlas plan, island shelf and tidal survey. The latter
uses the actual island water shader at low tide, with the island's weather
and light. It isolates the animals from the optional pool dressing and
surrounding village. Run without arguments for the seven species, or select
particular views with arguments such as `-- fen:night orchard:profile
steppe:back prism:young reed:small`. The small view is 640×360 at an eye
distance of about three metres.
