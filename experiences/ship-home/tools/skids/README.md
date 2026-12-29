# Field carrier landing gear

The near player exteriors have four lift emitters, gravity rings and no
solid legs. The field kit fits those four sockets on Wayfarer and Bison.
Use it only for a successful off-apron query. No terrain, prompt, saved
state, vehicle doors or pilot controls belong to this component.

## Host

Add a single `res://scripts/frontier_skids.gd` node next to the field hull.
After setting the ship model, call `build(hull, site)` once. Discard a
failed mount. A successful one owns one static body and all render parts.
Its transform is the site's horizontal frame, with +Y up, bow towards −Z
and starboard towards +X.

```gdscript
hull.transform = Transform3D(Basis(Vector3.UP, site.yaw), site.hull + Vector3.UP * rise)
hull.set_propulsion(dock, 0.)
skids.tick(dock)
```

`rise` is the remaining vertical descent in metres. `dock` is a continuous
deployment fraction from 0 to 1. Reverse the same path on departure. A
skipped approach can go directly to zero rise and full deployment. Keep
the heading and horizontal coordinates at the site during this stroke.
A different heading or lateral shift clears the old walking surface. The
host can stop calling the gear once seated. Its `locked` flag and walking
collision are enabled only at the final pose. Free the gear with the field.
If removed separately it restores the original gravity-ring transform and
visibility.

The query's `center`, `hull`, four `feet` and `normals`, `gate`, `gate_normal`
and `toe` are field-local. Heights refer to walking collision. The rubber
sole and the tapered ramp lip reach the visible terrain across the 28 mm
render offset in `atlas_coast.gd`. The walking shapes stay on the surveyed
triangles.
Both ship frames use the same footprint definitions as the survey pad.
Each shoe accepts ±1.35 m of contact height and up to 22° inclination.

The ball moves with the tilted shoe. Three rigid sleeves telescope between
that ball and the emitter. An unladen 454 mm span between the shock pins
closes by up to 194 mm during load transfer. Two 246 mm torque links keep
the lower eye aligned. The pressure needle and opal bands follow the same
compression. The lift pivots from the starboard aft receiver. On Wayfarer
its folded position angles 28° outboard to clear the belly vent. On Bison
it starts straight ahead. The winch pays out four cables and the boarding
lip folds to the surveyed first step. Posts stay vertical on cross slopes.
A 1.30 m pilot can walk from spawn onto the car and back. The existing
return action handles boarding.

Beyond 115 m, a single batched silhouette takes over from the near gear.
It follows each shoe and receiver as the ship moves. Walking collisions
and the seated state are independent of camera range.

## Rebuild and inspect

The recipes in this folder are original Egregore parts. They reuse the
[Pier 03 forge](../pier03/wharf/forge.py), the [survey mesh and cavity
bake](../frontier/bake.py), and the existing grain texture. All mechanical
meshes are made offline. Use Python 3.11+, NumPy,
SciPy, Bash and Godot 4.7.2, with a new directory outside the checkout.

```sh
GODOT=/path/to/godot bash tools/skids/rebuild.sh "$SCRATCH/gear"
diff -qr assets/skids "$SCRATCH/gear/ready"
```

Review and copy the compressed `skid_*.res` meshes together if changing the
recipes. Keep pin spacing, sleeve lengths and winch eye positions consistent
with the solvers in `scripts/skids`. The shader reads finish IDs from vertex
alpha. The reusable parts each use one MultiMesh and one opaque surface.

Run from an isolated staged project with its SDK and imported resources.
The physics check samples the ridge triangles on EG–1205 A, checks the
swing beneath both hulls and walks both ways. The second command needs
an OpenGL display. `unloaded` and `joint` check the two needle positions
in the rendered images. `landing` and `inland` report near and far draws.
Set `SKID_VIEWS` to a comma-separated subset to capture selected views.

```sh
"$GODOT" --headless --rendering-method gl_compatibility --audio-driver Dummy --fixed-fps 60 \
  --path "$STAGE" --script res://tests/frontier_skids.gd
FRONTIER_SHOTS="$SHOTS" "$GODOT" --rendering-method gl_compatibility \
  --resolution 960x540 --audio-driver Dummy --path "$STAGE" \
  --script res://tests/frontier_skids_views.gd
```
