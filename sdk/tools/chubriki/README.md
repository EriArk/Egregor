# Modular residents

The game and Bazaar share the same rig, appearance keys, geometry and animation
libraries. Art is authored in metres in these scripts. Commit the baked meshes
and animations under `sdk/godot/chubriki` as well. Game clients select parts
and materials at runtime. They do not run the mesh generators.

## Rebuild and check

Run from the repository root with Godot 4.7.2. Use a scratch checkout if you
want to compare changes to the baked resources before replacing them.

```sh
godot --headless --path sdk/godot --script ../tools/chubriki/build.gd
godot --headless --path sdk/godot --script tests/chubriki.gd
godot --headless --path sdk/godot --script tests/lumi.gd
```

- Give each person a permanent, namespaced key. Use a work post or an actual
  passenger identity. Display names, seat assignments and world coordinates
  can change. Keep the same key, base model, uniform and role on the portrait.
- Call `Citizen.build` once per instance. The model is a casting hint retained
  from the old jobs. `identity.gd` chooses individual pieces by field, with
  overrides for named residents. Pass `hands_free=true` on board so a case,
  plant or ticket does not pass through the table. This leaves the face intact.
- Set the standing height through the existing scene scale. Hats and shoe styles
  do not set eye height. The player, other players and animal keepers retain
  their own rigs.
- `motion.gd` bakes one library for each grip. The courier carries a skinned
  tray with the two carry clips. Visibility is driven by the delivery route.
  Use `speak` at the beginning of a conversation.
- Sync the runtime folder to standalone Bazaar along with checksums and the
  source commit in its SDK manifest. Ship Home imports the SDK with
  `sync_sdk.py` and packs the plaza from its pinned Crates revision.

## Lumi

Lumi use a separate rig. `lumi/citizen.gd` takes a lineage, trade, permanent
seed and optional component indices in `configure`. The legal ranges live in
`lumi/pattern.gd`. Use `dress` for changing jobs. It keeps the face, updates
the outfit and changes the tool and hand targets together. The harbour keeps
its existing names, jobs and access conditions.
