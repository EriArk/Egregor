# Graphics profiles · Egregore test 6

## Device measurements

Both machines were running Armada with a 1280 × 720 Gamescope session and
the Vulkan Mobile renderer. The profiles come from the board name. They do
not depend on the signed-in pilot, the shell layout or the size of a TV.
The future Odin 3 mapping is a starting point. No Odin 3 was available.

Each cell shows the median of nine consecutive one-second FPS samples,
followed by the observed range of the 3D resolution scale. The game capped
rendering at 60 fps. These are short test runs with a sample pilot. The
camera turns in the first three scenes. The last scene uses a seated pilot
at a flight position. The script places the pilot at the start of each
scene. No network traffic, sustained heat test or manual input is implied.

| Scene | [Flip 2 · Low](flip.txt) | [Odin 2 · Medium](odin.txt) |
|---|---:|---:|
| Cabin | [33.4 · 70–75%](flip-cabin.jpg) | [60.0 · 100%](odin-cabin.jpg) |
| Service deck | [33.6 · 75–95%](flip-engineering.jpg) | [60.0 · 100%](odin-engineering.jpg) |
| Island | [60.0 · 85–100%](flip-island.jpg) | [60.0 · 100%](odin-island.jpg) |
| Flight deck | [59.9 · 100%](flip-bridge.jpg) | [59.1 · 100%](odin-bridge.jpg) |

The island median hides a stall on Flip. The first interval averaged 9 fps.
There was also a 41.3 fps interval when scaling reached 100%. Retest with
warm shaders, a longer route, and a real landing before drawing conclusions
about sustained play. Body, HUD, geometry and terrain were inspected in
the captures. A preliminary island camera under the terrain was discarded.

## Decisions

- In the original cabin at native resolution and 2× MSAA, Odin rendered
  64.9 and 79.9 fps in uncapped samples with the local shadow. Enabling
  directional shadows everywhere yielded 38.1 fps. The renderer now keeps
  the local shadow indoors and casts sunlight outdoors on Medium and High.
  It skips the auxiliary hull and EVA fill lights as shadow sources.
- Small bevels, narrow tubes and small cylinders use fewer segments. On
  the matched cabin view with the local shadow and 2× MSAA, submitted
  primitives fell from about 1.80 million to 1.05 million before deck
  culling. The closed platform now also hides batched geometry below
  the floor. Opening the shaft, descending or using photo mode restores it.
- On Flip at 75% scale, the [same cabin sweep](flip-sync.txt) gave 26.0
  and 28.0 fps with FIFO, 32.5 with Mailbox and the local shadow, and
  34.1 with Mailbox without that shadow. Median GPU time with the shadow
  was about 27 ms for both presentation modes. Low retains the local
  shadow and defaults to Mailbox. Display drivers may fall back to FIFO.
  Low starts at 75% and can spend spare rendering time on a sharper view.
- During one separate experiment on Flip with sync disabled, the Vulkan
  device was lost after switching to the island. The kernel logged an
  Adreno hang and recovery. The shell remained responsive. The cause is
  unresolved. Both later synchronized route runs finished. Check the
  transition again before a public update.

## Reproducibility

Use a disposable XDG data/config/cache home, a sample avatar descriptor
in SHIP_TEST_DESCRIPTOR and a writable SHIP_CAPTURE_DIR. Run
[graphics_bench.gd](../../../experiences/ship-home/tests/graphics_bench.gd)
with the installed game as the Godot project and append `-- --live` for
the route. Leave the timestep real and keep focus. The alternate uncapped
shadow comparison is a separate diagnostic and disables V-sync temporarily.
The samples above used local copies of this route during calibration.

[Quick settings on PC](pc-quick.png) · [World on PC](pc-world.png) ·
[Build checksums](SHA256SUMS). Desktop images use a virtual Linux display
and software Vulkan for layout inspection only.

## Installed builds

- Odin 2 and Flip 2 selected Ship Home revision `b05ed386a64e4bd8`. The
  installed Odin build passed the start menu test and the graphics test
  with scripted input. [Advanced on Odin](odin-display-advanced.png) ·
  [Image on Odin](odin-display-image.png).
- Ship Home on Linux passed graphics, pause menu, engineering and 13
  island landings. Standalone tests covered first login gates, input
  bindings and saved options, including hiding Advanced and resetting.
- Standalone Linux test 6 is installed. Operations passed on Linux and
  under Wine after upgrading the Windows test build from 5 to 6. The
  upgrade kept display.cfg intact. Native Windows and physical gamepad
  input still need a hands-on check. The public feed was unchanged.
