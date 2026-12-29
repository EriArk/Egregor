# First landfall

The launch, luggage, costumes and camera moves run in the island scene. The
host attaches one `res://scripts/frontier_settlers.gd` at the origin of the
mounted FieldLanding after the successful charter or escort. Call
`build(field, charter)`, apply the normal field layer, then call
`step(dt, field.lens)` on the unpaused clock. The host activates the lens,
updates the shore lighting, supplies sound, handles skip and disposes of the
subtree on skip or at `elapsed >= duration`. The film has no gameplay effects.

The red ceramic petals, brass cage and amber resonator refer to the existing
escort tender. The close model has a full-height aisle, separate sliding
pressure doors, a hinged outer ramp, cable fairleads and individual sprung
shoes. The fitter and attendant share the quay's island key, role, clothing
and scale. The third passenger brings a sapling in a two-hand cradle.

## Rebuild the meshes

Run from the game directory with Godot 4.7.2, Python 3.11+, NumPy and SciPy.
Choose a fresh scratch directory outside the checkout.

```sh
GODOT=/path/to/godot bash tools/settlers/rebuild.sh /path/to/fresh/scratch
```

Review the eight compressed meshes in `ready/` before copying them to
`assets/settlers/`. This reuses the project's Pier 03 forge, Frontier
occlusion bake, finish byte layout and LOD packer. No external models or
textures. The field kit already supplies the shared grain map and SDK cast.
These meshes use metres and +Y up. The hatch faces +Z. Keep the pivot,
tread length and landing sockets aligned with `scripts/settlers/launch.gd`.

## Review a staged build

Run these SceneTree scripts from a prepared staging copy. Use the GL
compatibility renderer, dummy audio and an isolated user directory.

* `res://tests/frontier_settlers.gd` samples the camera, moving hull, rig,
  grips, ground contact, pause, large time jumps and early disposal at 60 Hz.
* `res://tests/frontier_settlers_apron.gd` surveys the real Atlas triangles
  across wild islands for the ramp, landing gear and walking area.
* `res://tests/frontier_settlers_views.gd` renders the mounted shore using
  the real sky, terrain, stake, mat and player ship. Point `FRONTIER_SHOTS`
  at a scratch directory. Default takes cover day on Wayfarer and night on
  Bison. Override with `SETTLERS_VIEWS=5,1,wayfarer,charter,11/6,1,bison,escort,21`
  (zero-based region, slot, hull, arrival, local hour). Use
  `SETTLERS_TIMES=0,2.48,3.61,5.54,10.45` for stills or `SETTLERS_FPS=20` for
  a sequence. Set `SETTLERS_COMPARE=1` to compare render counts at the same
  lens with the film visible and hidden.
