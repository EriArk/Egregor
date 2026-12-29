# Skyharbour · the signal telegraph

All new sources, profiles and baked parts are GPL-3.0-or-later. The mill uses the project's Pier 03 bevel, lathe and tube routines and the Frontier native packer. No downloaded models, pictures, fonts or materials.

## Mount and operation

Add scripts/switchboard/lamps.gd at (0, .885, .84) under the gallery, facing +Z. Call build(spec) once with family, work, gallery, hand, biome, seed, light and stage. The deck is already inclined one in two. Loft owns the pedestal and walking collision. Use the 50° vertical signal lens, KEEP_HEIGHT, near .04. Project board.to_global(board.contact(i)) for each valid index. These points stay fixed over the journals while the keys rock. The three banks run left to right in both gallery orientations.

| Index | Bank | Shape and studs | Glass |
|---|---|---|---|
| 0 | Port | Left, one circle | Coral |
| 1 | Upper | Up, two diamonds | Amber |
| 2 | Starboard | Right, three bars | Turquoise |

Call tick(0., eye_global, state) to place the instrument at a known state, then advance with positive dt. Skip tick during game pause. Call drop() before freeing. The host supplies all inputs and decides the meaning of every action.

- The ivory fork shows selected, or retracts on −1. Lamps is a Vector3 of independent strengths. A full change swings the Bakelite handle through 22 degrees in a sixth of a second. The continuous white rim and illuminated glass mark a live circuit.
- The model follows run on the incoming side of the scale. At run=1 the three shoes rise from the track and follow lock in the same sequence as the receiving cradle. The last .0001 of the slide snaps to the stop before the jaws can engage. First touch occurs at .76, .84 and .80. The three opal witnesses take load by .92, 1 and .96. The hatch repeater follows door. The pilot can interrupt a stroke or reverse it without scheduling an animation.
- The two column gauges read thrust and lock. Hold exposes the striped brake flags and arrests locator breathing. Keep run and lock fixed while holding. Pass the visit clock in seconds and the short pulse at transfer. All movement is local and driven by the visit.
- Cinder has a ribbed furnace casting with twin copper returns. Prism carries stepped refractors in a clipped case. Sounding has paired return hoses and porcelain insulators. The small stamped dies carry the works and gallery patterns. Island B colours the inlay. In regular service the shop stamps acquire a gilt edge.

## Build and inspect

From experiences/ship-home, supply a new scratch directory for the bake, an existing scratch copy of the game and an empty folder for the pictures. Use the matching Godot 4.7.2 binary. The bake runs standard Python 3 and Godot headless. It writes compressed, single-surface ArrayMesh files to the new directory. All eleven files use explicit preloads.

~~~sh
GODOT="$GODOT" bash tools/switchboard/bake.sh "$BAKE"
mkdir -p "$SCRATCH/assets/frontier/switchboard" "$VIEWS"
cp "$BAKE"/ready/telegraph_*.res "$SCRATCH/assets/frontier/switchboard/"
"$GODOT" --headless --audio-driver Dummy --path "$SCRATCH" --script res://tests/frontier_switchboard.gd
SWITCHBOARD_SHOTS="$VIEWS" "$GODOT" --path "$SCRATCH" --rendering-method gl_compatibility \
  --resolution 960x540 --audio-driver Dummy --script res://tests/frontier_switchboard_views.gd \
  -- cold port lit upper brake press moor prism-near sounding-near
~~~

Review before replacing the native assets in the source tree. The headless test checks the Atlas plans, endpoints, pivot travel, projection, separation from the ferry envelope, masking and teardown. It also measures the packed carriage above the scale and sweeps the selector through the wells and cheek fittings of every casting. The pictures use the agreed signal camera, neutral surrogate pedestal and fixed hull for proportions. Cold, port and lit are same-camera pairs for measuring the locator separately from the throw. The close-ups are for inspecting the mechanisms. Room lighting, officer, live ferry, player interaction and UI belong to the host integration.
