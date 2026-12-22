# Egregore 9 · materials and camera changes

15 December 2026 · Private test installation. The two handheld launch entries
point to Ship Home `77c912957882810e`. Linux desktop Ship Home uses
`185988786352216f`. The separate Linux client is build 9 with 8 kept for
rollback. No public release, channel change, system update or driver override.

## Materials

| Fixed camera | Odin 2 · Vulkan Mobile | Linux PC · Forward+ |
|---|---|---|
| Cabin and canopy | [Lounge](odin-lounge.jpg) | [Lounge](pc-lounge.jpg) |
| Timber beside the runner | [Walnut](odin-walnut.jpg) | [Walnut](pc-walnut.jpg) |
| Fasteners and lamp reflection | [Service deck](odin-steel.jpg) | [Service deck](pc-steel.jpg) |
| Passenger bay | [Side ports](odin-port.jpg) | [Side ports](pc-port.jpg) |
| Aquarium with five temporary specimens | [Glass](odin-glass.jpg) | [Glass](pc-glass.jpg) |
| Orchard shoreline | [Stone](odin-beach.jpg) | [Stone](pc-beach.jpg) |

Use [graphics_bench.gd](../../../experiences/ship-home/tests/graphics_bench.gd)
with a temporary XDG home, the test avatar, a clean display profile,
`SHIP_CAPTURE_DIR` and `-- --staged --surfaces`. The script hides the HUD,
moves a camera and populates an isolated aquarium in memory. Pilot inventory
and account services are out of scope. Glazing uses analytic highlights without
framebuffer refraction. The pebbles use a surface texture. They have no extra
collision or separate geometry. The PC used software Vulkan on a private X11
display for visual inspection. Its timing is not a desktop performance result.

## Stability on Flip 2

A [previous run](../2026-12-15-atmosphere/flip-interrupted.txt) lost the
Vulkan device. The kernel reported a GPU fault and an Adreno hang recovery at
03:51:54. The last game message was the start of the cockpit measurement.
The [previous investigation](../2026-12-15-shore/) also covers a loss at the
lift. The logs do not single out any one shader, camera or allocation.

In the installed run, the first frame on shore took 38.8 and 77.3 ms on the
two trips. The longest frames on ascent took 75.4 and 47.4 ms. The first
cockpit visit averaged 49.5 FPS. Each of the following five reached at least
59.7 FPS. This short run still has visible hitches.

The scaler now discards the partial sample and streak on crossing the hatch,
changing the active camera or missing the sample window. It waits for a new
view to gather its own history before moving the 3D scale. A change of camera
does not force a resolution or write settings. The previous Mailbox default,
adaptive target, shadow settings and user controls are unchanged.

Each row below contains six visits to each view. Within each cell the numbers
are **median FPS / median of the six longest frames per visit in ms / single
worst frame in ms**. A visit lasts three seconds, including the transition.
The test alternates the game’s exterior and pilot cameras and checks focus
and camera ownership. It does not simulate a complete docking flight.

| Run | Island | Helm |
|---|---:|---:|
| [Build 8](flip-8.txt) | 58.9 / 80.4 / 117.7 | 59.8 / 37.9 / 57.7 |
| [Camera change and initial finishes](flip-dev.txt) | 59.0 / 76.0 / 85.2 | 59.9 / 34.0 / 97.4 |
| [Build 9 after two lift trips](flip-lift.txt) | 58.9 / 77.1 / 96.2 | 59.8 / 35.4 / 61.1 |

The baseline used the new camera loop with build 8. The development run used
the same loop after the scaling guard and before the final shoreline material.
The installed build 9 run used `-- --lift --crossings` and began with two real
down/up cycles through the boarding lift at the berth. Initial scale and warm
resources therefore differ. These runs characterize variability. They cannot
establish a fix for a rare GPU reset. A longer uninterrupted play session
with repeated boarding remains open before release.

## Odin photo exit

The old multi-island diagnostic printed its pass marker, exited the walker,
flight and world nodes, then stopped responding after reaching the next frame
during shutdown. Only that disposable process was terminated. The same seven
views closed cleanly with the existing in-game shutdown sequence. The
[full island check](../../../experiences/ship-home/tests/island_biomes.gd)
then passed on Odin, returned its screenshots and exited normally. Graphics
tests now use that sequence and pass their exit code through it. A running
game already used the sequence.

## Handheld route

Godot 4.7.2 in Gamescope, 1280 × 720, native Vulkan Mobile, 60 FPS cap,
`-- --staged --live --lighting`. Each scene shows the median of nine
one-second intervals and the sampled 3D resolution. The first four views
use adaptive resolution. The fixed sky and fen pairs use each preset's
initial scale. See [Flip logs](flip.txt) and [Odin logs](odin.txt).
The cap hides any performance headroom.

Compared with the [build 8 measurements](../2026-12-15-atmosphere/),
Flip changed from 37.3 to 36.9 FPS in the salon and 36.2 to 35.1 on the
service deck. Odin changed from 60.0 to 60.0 and 58.9 to 59.0. These are
separate adaptive runs, not fixed-scale GPU timings. The service deck remains
the first place to profile on Flip.

| Scene | Flip 2 · Low | Odin 2 · Medium |
|---|---:|---:|
| Salon | 36.9 at 70–80% | 60.0 at 100% |
| Service deck | 35.1 at 70–80% | 59.0 at 100% |
| Island berth | 60.0 at 80–100% | 60.0 at 100% |
| Flight | 59.9 at 100% | 60.0 at 100% |
| Sun shafts on | 60.0 at 75% | 60.0 at 100% |
| Sun shafts off | 60.0 at 75% | 60.0 at 100% |
| Fen mist on | 60.1 at 75% | 59.1 at 100% |
| Fen mist off | 60.0 at 75% | 59.1 at 100% |
| Mist restored | 60.0 at 75% | 60.0 at 100% |

- Flip 2 · [Cabin](flip-cabin.jpg) · [Workshop](flip-engineering.jpg) · [Berth](flip-island.jpg) · [Flight](flip-bridge.jpg)
- Odin 2 · [Cabin](odin-cabin.jpg) · [Workshop](odin-engineering.jpg) · [Berth](odin-island.jpg) · [Flight](odin-bridge.jpg)

The SHA-256 hashes of all eleven changed runtime scripts and shaders
matched the working tree in both handheld installations, both Linux games
and the staged Windows game. A shutdown test requesting status 7 returned 7.

Local checks covered lighting levels, sample reset, shared stone texture,
glass and aquarium power, start menu, both decks, controls, stations, biomes,
landings, standalone title and settings, and operations training. The Windows
installer upgraded a private Wine prefix from test 8 to 9 and preserved a
sample display configuration. Native Windows, Odin 3 and physical button input
were not tested.

Both kernel journals were checked after the last run. No new Adreno GPU
faults or hang recoveries matched between 05:46:26 and 06:04:51 local time.
No Godot test process or test deployment directory remained on either device.
