<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# The rain archive

Walk north from the bell gate. The old register is on the left, the emergency
cistern is on the right and the hanging gardens rise beyond the collecting
pool. All measures are local metres. Floor height is zero.

## Reading the works

Two sealed jars preserve levels 1.436 and 1.162 m above a common sill. Their
brass neck rings, oxidised bands and bright menisci remain in place. The
third tube is connected to the intake. Its float moves with its water.
An open ledger shows two runs of past readings in relief. The pointer on
the round selector indicates the site's observation, clockwise from the hood
at twelve o'clock. It stays there after the captain operates the mechanism
elsewhere.

A raised handle, turning impeller, lit pressure bottle and low return stream
mark temporary service. Expiry stops the delivery. The gravity feed opens two
cascades from the high troughs after repair. The same bare branches first put
out leaves and flowers, then fruit. Their age comes from the host, including
on return visits.

| Climate | Graft |
| --- | --- |
| Orchard | Broad citrus crowns with hanging orange fruit |
| Fen | Crooked willow with long teal sprays |
| Reed | Bent palm fans and pink blossom |
| Prism | Tall mineral rosettes with violet cores |
| Autumn | Red pods under lobed amber leaves |
| Ember | Flame-coloured succulent fans on dark trunks |
| Steppe | Flat dryland crowns with long seed pods |

## Mount

Attach `res://scripts/copper_garden/scene.gd` to an identity Node3D. Call
`build(spec)` once in the tree. Supply the stable site key, positive floor
layer, biome, seed, local notch (0–7) and the initial fixed and relief flags.
Pass the current pose to `tick(dt, eye, pose)` on entry and during play.
All positions, including the eye, are local to the set. Use zero elapsed
time for an immediate update. Pose fields used here are `fixed`, `relief`,
`found`, `growth`, `water` (mine flood level) and `effort`. Repair takes
precedence over the auxiliary pump. Skip ticks on pause. Free the root to
release its lights, geometry, material state and static contacts.

Spawn at (0, .06, 5.8) facing −Z. The four `points()` are directly connected.
`contains(feet)` includes jumps within the court and narrows at the bell gate.
`lens(key)` returns observation transforms for clue, station and vista at 50°
vertical FOV, composed for the unobstructed part of a 16∶9 view. The host owns
the pilot, camera, control prompts, story, sound, time and persistence.

## Source and checks

The geometry is original. The offline recipes reuse the game's Echo Orchard
carving tools, bent leaf profile, Lantern metalwork and Crown joinery. The
material uses the existing Pier 03 grain map. Compressed native meshes carry a
finish index in vertex alpha. Foliage UV and UV2 store a local growth socket
and flexibility. The shader uses the time supplied by the set. At runtime
each site uses one of three roofs and shares one local graft across five trees.

From `experiences/ship-home`, give the rebuild script a **new** directory
outside the checkout. It only writes there. Supply Godot 4.7.2 in `GODOT`.

```sh
bash tools/copper_garden/rebuild.sh "$SCRATCH/terrace"
diff -qr assets/frontier/copper_garden "$SCRATCH/terrace/ready"
```

In a staged ship project with its SDK and island catalogue, run these scripts
with `--script res://tests/<name>.gd` and `--fixed-fps 60`.

* `frontier_copper_garden` checks compatible Atlas regions, all eligible island
  roles, shared contacts, native geometry, framing, obstruction, dial convention,
  state transitions and art limits headlessly.
* `frontier_copper_garden_walk` drives the SDK motor continuously between every
  ordered pair including spawn. It probes the floor and sweeps larger capsules
  across the lanes and into the boundary walls.
* `frontier_copper_garden_views` uses the GL compatibility renderer and an
  isolated writable directory named by `GARDEN_PHOTOS`. Default shots use
  EG–0097 B. Pass e.g. `-- 0212-vista-full-night 0071-clue-dry-day-2` to
  select other B sites, cameras, stages, lighting or dial positions. These
  are local Medium compositions with a plain sky, without the host UI.
