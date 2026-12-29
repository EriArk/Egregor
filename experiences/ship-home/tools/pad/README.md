# Atlas field landing kit

Original Egregore artwork for the island approach, on-foot survey and freight
relays. The code here uses the Pier 03 metre-scale
[forge](../pier03/wharf/forge.py) and the [Frontier](../frontier/README.md)
mesh, cavity and LOD bake. The runtime shares Pier 03's grain map and the
Quay's livery. The letters and habitat crests are original geometric punches
in `stamps.py`. No installed font, outside model or download is required.

## Placement and ownership

Mount `res://scripts/frontier_pad.gd` once at the origin of an island
FieldLanding. Supply the unchanged entry, the left and right references
(an empty dictionary on an existing district), the host's LIFT vector and
the exterior's industrial flag. Set the saved state immediately after
building, then on successful changes. Tick with field age in seconds and
the current descent fraction, including 1 on a skipped approach.

The 8.79 m dial has a flush top at Y=0. Its four open eastern bays preserve
the quay approach. The bearings of the twelve remaining lamps are recessed
within the disc. The return circle and five bars are applied directly at
LIFT. Each hull's four receiver seats use the positions of its gravity ports.
The host retains all footing, collision, controls, actions and progression.
All visual instances are born on the island layer and leave with the field.

State | West | East
--- | --- | ---
0–3 | Survey, bit 0 | Survey, bit 1
4–7 | Alignment dish, bit 0 | Resonance loop, bit 1
8 | Locked if present | Locked if present

The two survey heads for each habitat follow `FrontierLog.SAMPLES`.
A live amber trace becomes a steady mint check on a confirmed reading.
An existing save shows the settled pose immediately.

## Offline bake

From the game root, with Python 3.11+, NumPy, SciPy, Pillow and Godot 4.7.2,
use a fresh directory outside the checkout.

```sh
GODOT=/path/to/godot bash tools/pad/rebuild.sh "$SCRATCH/landing-bake"
```

Review `ready/pad_*.res` and copy the results together into `assets/pad`.
The 1024² quadrant packs four pigment coverages in one image and the surface
slopes, insert mask and lamp mask in another. The 1024×384 stamp atlas holds
the wordmark, the address punches and seven crests. The shader mirrors only
the presswork. All stamps read upright from the nearest outer edge.

## Checks

Use a staged project with the SDK and isolated XDG directories. The first
test is independent of the field host. The gallery uses the mounted host,
the Atlas landscape and the in-game clocks. It saves 960×540 views and
compares frames with and without the kit. Filter views using a comma-separated
`PAD_VIEWS` such as `day,night,checked,aligned,camp,bison,district`. Set
`PAD_VIEWS=habitats` alone for a separate gallery of the two heads and
matching deck at seven actual Atlas sites.

Run the guest voyage and walk in a disposable profile. The voyage checks
that both the visible lock and physical antenna agree with the saved
reading after a failed write, retry, return visit, escort and charter. The
walk uses the character motor and the unchanged colliders.

```sh
"$GODOT" --headless --rendering-method gl_compatibility --path "$STAGE" --script res://tests/frontier_pad.gd
FRONTIER_SHOTS="$SHOTS" "$GODOT" --rendering-method gl_compatibility --audio-driver Dummy \
  --resolution 960x540 --path "$STAGE" --script res://tests/frontier_pad_views.gd
"$GODOT" --headless --rendering-method gl_compatibility --fixed-fps 60 --path "$STAGE" --script res://tests/frontier_pad_voyage.gd
"$GODOT" --headless --rendering-method gl_compatibility --fixed-fps 60 --path "$STAGE" --script res://tests/frontier_walk.gd
```
