# Scree

These fourteen original coastal lofts use local metres. Put their origins at
still water with +Z towards shore and X along the outcrop. The surface uses
the same lighting model as the island strata. Only the two meshes for the
current habitat are loaded. The material expects a MultiMesh, with the
burial depth divided by 32 in the red custom channel and three stable
variation samples in the others.

| Habitat | A | B |
| --- | --- | --- |
| Orchard | Turf-capped chalk window | Split, retreating promontory |
| Autumn | Dipping iron slate | Faulted vault |
| Prism | Open fan of azurite needles | Parallel crystal blades |
| Fen | Undercut karst towers | Drowned cave and marsh sill |
| Reed | Stepped silt bank | Two channels of colonised bars |
| Steppe | Caprock pinnacles on sandstone | Remnant of a larger bridge |
| Ember | Hexagonal cooling columns | Broken span flanked by basalt |

## Authoring

Edit the ring sections and stations in `profiles.gd`. A stack row sets
height fraction, width multiplier, pigment index and light. Negative width
marks an intermediate detail omitted by the distant index list. Keep a
buried first ring at −1 and a waterline at 0. The upper body contains the
true daylight openings. Each bridge must key into two stacks. The blades
of marsh grass use barycentric coordinates on the real cap triangles.

`cut.gd` bakes one surface per formation with two index lists, rock pigments
encoded as weights in RGBA, tint and occlusion in UV, and motion and footing
flags in UV2. The projected reach includes the surf. The placement survey
adds wind clearance and rejects footprints near the outer falls, high
ground, previous outcrops, ferry approaches, fish and cove view cones.

In a disposable staged copy of Ship Home, copy in `tools/scree` if the
staging helper excluded tools. Set `SCREE_BAKE=res://assets/frontier/scree`
and run Godot headless with `--script res://tools/scree/bake.gd`. Optional
arguments after `--` select habitats. Copy only the resulting compressed
meshes into the kit. The bake writes stable per-profile resource IDs.

## Proof

Run the bounded `--headless --script res://tests/frontier_scree.gd` in the
staged project. For the real field and its GL instance buffers set
`SCREE_SHOTS` to a private output directory. Use Compatibility at 960×540
or 640×360 and `--script res://tests/frontier_scree_views.gd -- orchard a,walk`.
The first argument accepts comma-separated habitats or Atlas addresses.
The second accepts `a`, `b`, `walk`, `night` and `bay`. A shorter selection
such as `-- orchard/a,ember/walk` captures just one angle per chart. A shore can omit
either profile if the surveyed area is too constrained. The fixture uses
a synthetic visit, with no player profile or public services.
