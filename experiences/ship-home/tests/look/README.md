# Egregore material and light study

This offline camera test is excluded from the shipped game. It applies temporary
instance overrides to the loaded SDK pilot and matte scenery, including eligible
MultiMesh props. Custom shaders, transparent materials, instruments, eye paint,
emissive surfaces and metal keep their original finishes. Both the eyelid and
the face use the same skin response. Foot contacts sample the current skeleton
at the frozen pose. Continuous tracking, runtime material caching, garment changes
and device budgets still need evaluation before enabling a style for play.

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

Each of eight fixed cameras captures four PNGs with the same actor pose, clock
and view. Compare A with S to isolate the shadow changes. Compare S, B and C to
judge the material response independently of the shadow changes.

| File suffix | Treatment |
| --- | --- |
| A | Desktop High, unchanged |
| S | Original materials, paired sole contacts, outdoor directional shadows and Forward+ ambient occlusion |
| B | S with the soft diffuse ramp |
| C | S with narrower transitions, softened separately for skin |

After each camera the test restores the previous settings and material overrides,
then checks the rendered pixels against A. No profile or graphic preference needs
to be changed in an installed client.
