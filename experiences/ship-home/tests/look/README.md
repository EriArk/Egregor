# Egregore material and light study

The game now uses treatment C for SDK pilots, including preview and crew
presenters. The presenter keeps its original rig, meshes and expressions.
Instance overrides cover eligible cloth, hair and skin, including the shared
eyelid transition. Matte scenery and residents use a less pronounced ramp.
Custom finishes, emissive materials, eye paint, glass and metal stay intact.
The contact patch follows the two soles after locomotion and foot IK.

Desktop High and Ultra use exterior sunlight shadows and Forward+ ambient
occlusion. Portable profiles and custom settings retain their own budgets.
Only the comparison scripts in this directory are excluded from builds.

Use a disposable copy of the staged standalone desktop Godot project with its
import cache, bundled market and SDK. Run from experiences/ship-home with an
absolute path in GAME, the engine path in GODOT and a local test descriptor in
SHIP_TEST_DESCRIPTOR. Use a display with room for a 1920 × 1080 window.

```bash
mkdir -p "$GAME/tests"
cp tests/region_stream.gd "$GAME/tests/"
cp -R tests/look "$GAME/tests/"
review=$(mktemp -d)
env -u TRAINEROS_SDK_ENDPOINT -u OCTOFOX_SHIP_LAUNCH -u EGREGORE_TITLE \
  XDG_DATA_HOME="$review/state" XDG_CONFIG_HOME="$review/state" \
  XDG_CACHE_HOME="$review/cache" SHIP_SCENERY_SHOTS="$review/shots" \
  SHIP_TEST_DESCRIPTOR="$SHIP_TEST_DESCRIPTOR" \
  "$GODOT" --path "$GAME" --windowed --resolution 1920x1080 \
  --audio-driver Dummy --disable-vsync --fixed-fps 30 \
  -s res://tests/look/gallery.gd
```

Each of eight cameras captures **C directly from the game** before applying
test overrides. The pose, time and scenery materials stay fixed. A and S
isolate the pilot on the current world palette. The original whole-scene
study is available at commit `4a31ad35`.

| File suffix | Treatment |
| --- | --- |
| A | Imported pilot materials, original contact patch, no sun shadows or SSAO |
| S | Imported pilot materials with game shadows |
| B | Game shadows and softer pilot ramp |
| C | Production materials and lighting, including the softer skin transition |

Each camera checks that restoring C reproduces the original pixels exactly.
For a headless wardrobe check, add a second distinct SDK pilot with painted
eyes in `SHIP_TEST_ALTERNATE`, keep `SHIP_TEST_DESCRIPTOR` set, and run:

```bash
XDG_DATA_HOME="$review/state" XDG_CONFIG_HOME="$review/state" \
  XDG_CACHE_HOME="$review/cache" "$GODOT" --headless --path "$GAME" \
  -s res://tests/look/wardrobe.gd
```

The check swaps both outfits, returns to the cached first pilot, and verifies
that the guest fallback drops the animated contact patch.
