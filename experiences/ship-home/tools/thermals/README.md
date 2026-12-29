# Island thermals

These seven exterior animals are original procedural models. The only
runtime art is the fourteen compressed single-surface meshes under
`assets/frontier/thermals` and the shared flight shader. A landing loads
just the two meshes from its own habitat. The bake has no model downloads,
texture dependencies or external art tools.

| Habitat | Field marks | Motion |
| --- | --- | --- |
| Orchard | Cream muzzle, four paws in a russet web, curled brush | Low passes and long glides |
| Autumn | Amber swallowtail with four ocelli and trailing pennants | Fluttering changes of height |
| Steppe | Blue sail, two swept horns, forked gold pennant | High, slow banks on the shoulders |
| Reed | Four narrow glassy wings and a striped abdomen | Short darts and braking, offset wing pairs |
| Fen | Luminous bell rim and five trailing arms | Slow pulse and small banks in the mist |
| Prism | Reef sailfish with a pink comb and paired crystal fins | Synchronized surges and fin rolls |
| Ember | Long ears, thumb claws, flame-patterned scallops | Deep banks and fast dives |

## Rebuilding the art

Use a disposable prepared Ship Home project with Godot 4.7.2. Copy this
tool directory into its `tools` directory if excluded during staging.
Set `THERMAL_BAKE` to an existing scratch output directory. An example
from the staged project follows.

```sh
THERMAL_BAKE=res://assets/frontier/thermals godot --headless --rendering-method gl_compatibility --audio-driver Dummy --script res://tools/thermals/bake.gd
```

The fixed resource IDs use the habitat and detail level. Dimensions are
half-span units, with the nose facing local −Z. UV.x encodes the joint
and detail level. UV.y is the chord or distance along a flexible appendage.
UV2 holds elliptical eye markings. Vertex RGB is pigment, alpha marks
luminescence. The two opaque levels use opposite halves of one coverage
mask. A single per-instance vector supplies phase, effort, tint and fade.

## Field integration and checks

Attach `scripts/thermals/flock.gd` as an identity child of the island
FrontierField after its hull and shore are ready. Call `mount(field)`
once and `stir(camera.global_position, dt)` with the actual outdoor eye.
Hide and skip it while viewing interiors. An outdoor stir restores it.
The field owns the lifetime and clock. No animation process, save fields,
collision, interaction, camera movement or independent weather simulation.

Use `tests/frontier_thermals.gd` for headless checks of the actual shelves,
trees, strata, flight paths, mesh bounds, proximity and visibility.
In a private compatibility display at 960 × 540, set `THERMAL_SHOTS`
to a scratch directory and run `tests/frontier_thermals_views.gd`. Optionally
pass `-- orchard,fen landing,walk,wing,ridge,night`. The approach uses the
stock hull path and lens. The other pictures are diagnostic views of live
animal poses in the original field. The views fixture also works before
the host attachment by mounting its own instance only when absent.
