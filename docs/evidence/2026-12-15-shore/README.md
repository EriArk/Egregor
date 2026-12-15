# Boarding and shore frame times · Egregore test 7

## What changed

The service deck uses a brushed metal finish and two reflected strips.
The upper deck uses walnut boards and a matte runner. Each deck has one
small contact texture. Moving a chair updates its footprint. Service lamps
switch off behind the closed floor, and the hull blocks direct sunlight.
When the lift is closed and the player camera is below deck, the renderer
skips the outside geometry. It becomes visible again at the boarding shutter.

- Odin 2 · [cabin](odin-route-cabin.jpg) · [service deck](odin-route-engineering.jpg) · [cockpit](odin-route-bridge.jpg) · [island](odin-route-island.jpg)
- [Old cabin](odin-cruise-cabin.jpg) · [old service deck](odin-cruise-engineering.jpg) · [Flip 2 on shore](flip-shore.jpg)

The cameras rotate during these runs. The screenshots show the same
scenes at slightly different angles.

## Cold arrival

The [first benchmark](../2026-12-15-graphics/) skipped 26 frames before
each nine-second sample. This could hide the largest stall. The new
[benchmark](../../../experiences/ship-home/tests/graphics_bench.gd)
also measures the actual game lift down and back twice, including its
first frame on shore. The pilot starts at the destination berth. The test
places the pilot on the platform, triggers the normal interaction, waits
for the game to finish moving the lift, then sweeps the view. It does
not simulate flying an entire route or test physical input.

The scene now builds flower patches on the boarding screen. Day changes
and harvesting switch already prepared flower heads. In an instrumented
Flip run, enabling the field objects went from 234 ms to under 2 ms.
That timing excludes first draw and physics. Preparing only the terrain
still left a [1208.8 ms first frame on Odin](odin-before-wildlife.txt).
A temporary view during boarding now draws the SDK animal rig, coat and
contact shader before the player leaves the ship. It restores the real
camera and resolution. There is no visit to record or loot to award.

For a clean comparison use a disposable XDG config, data and cache home
and a test avatar as described in [test 6](../2026-12-15-graphics/).
Pass `-- --lift` to the test script for lift timing, or `-- --staged --live`
for the four moving views. Keep the display focused and do not use a fixed
timestep. Both devices used Gamescope at 1280 × 720 and Vulkan Mobile.
A phase reports wall time between rendered frames. Direct compilation
counts do not include every driver or background task.

## Stability

Flip lost the Vulkan device in the earlier build and again in an
intermediate test before the service compartment stopped drawing the
outside world. Kernel logs showed an Adreno fault and recovery. They did
not identify a specific shader. A separate run used the per-process
`TU_DEBUG=sysmem` diagnostic described by
[Mesa](https://docs.mesa3d.org/drivers/freedreno.html).
That option is absent from the installed launcher and the measurements
below. No GPU clock, driver or system settings were changed.

## Installed and checked

The first two columns below give the wall time of the first frame after
each descent. The last two show the longest frame during each return ride.
All figures are milliseconds.

| Device | Shore 1 | Shore 2 | Up 1 max | Up 2 max |
|---|---:|---:|---:|---:|
| [Flip 2](flip-lift.txt) | 48.1 | 77.9 | 93.5 | 55.6 |
| [Odin 2](odin-lift.txt) | 25.7 | 23.5 | 23.4 | 19.0 |

Both handhelds selected Ship Home `7eafab880bb71f33`. For Flip the lift
test ran from a private copy with the final scripts and the four-view
route ran from the installation. For Odin the route used the private
copy and the lift test used the installation. The earlier hang was not
reproduced in these lift tests. Run a longer session with repeated docking
and measure the first return on Flip again before releasing this build.

The desktop Ship Home build passed the graphics, pause and 13 island
landing checks. Tests also exercised collection on all three flower
types, wildlife, engineering and the cabin stations. Standalone Linux
test 7 is installed. These [cabin](pc-cabin.jpg) and [service deck](pc-engineering.jpg)
screenshots use software Vulkan on a virtual display and serve only to
check rendering. The [Windows and Linux packages](SHA256SUMS) are private
test builds. Under Wine the Windows upgrade from 6 preserved display.cfg
and passed Operations, which also passed on Linux. No native Windows or
manual hardware input test was performed. No public feed was changed.

## Four-view route

Median FPS of nine consecutive one-second samples per scene, followed
by the observed 3D resolution range. The cap is 60 fps. The UI remains
at native resolution. These runs include startup preparation. Each pose
settles for 26 frames before sampling. Compare the lift data above for
the actual transition. No network session or thermal soak was involved.

| Scene | [Flip 2 · Low](flip-route.txt) | [Odin 2 · Medium](odin-route.txt) |
|---|---:|---:|
| Cabin | [36.6 · 70–90%](flip-installed-cabin.jpg) | [60.0 · 100%](odin-route-cabin.jpg) |
| Service deck | [36.9 · 75–85%](flip-installed-engineering.jpg) | [59.1 · 100%](odin-route-engineering.jpg) |
| Island | [60.0 · 85–100%](flip-installed-island.jpg) | [60.0 · 100%](odin-route-island.jpg) |
| Flight | [60.0 · 100%](flip-installed-bridge.jpg) | [60.0 · 100%](odin-route-bridge.jpg) |
