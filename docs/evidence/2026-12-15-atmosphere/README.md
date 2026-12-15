# Egregore test 8 · light and shade

15 December 2026. Private installs on Odin 2 and Flip 2 (Ship Home
ecd8da7ce419f61c), the integrated Linux desktop (e0526a492455d609) and
standalone Linux. The launcher and user profiles remain separate. The public
feed has not changed.

## Capture pairs

The comparison uses the real depth buffer. A dark rectangular test panel
covers the disk in the middle capture. The panel only exists in the benchmark.
The last picture removes scattering while the water still reflects the sky.

| Scene | Odin 2 | Flip 2 |
|---|---|---|
| Sunset | [Visible](odin-sun.jpg) · [Occluded](odin-occluded.jpg) · [Scattering off](odin-no-rays.jpg) | [Visible](flip-sun.jpg) · [Occluded](flip-occluded.jpg) · [Scattering off](flip-no-rays.jpg) |
| Service light | [On](odin-lit.jpg) · [Off](odin-shade.jpg) | [On](flip-lit.jpg) · [Off](flip-shade.jpg) |
| Marsh vapour | [On](odin-marsh.jpg) · [Off](odin-clear.jpg) | [On](flip-marsh.jpg) · [Off](flip-clear.jpg) |
| Interior | [Salon](odin-cabin.jpg) · [Service deck](odin-engineering.jpg) | [Salon](flip-cabin.jpg) · [Service deck](flip-engineering.jpg) |
| Travel | [Shore](odin-island.jpg) · [Cockpit](odin-bridge.jpg) | [Shore](flip-island.jpg) · [Cockpit](flip-bridge.jpg) |

Additional Odin 2 views during development, before the last change to the
service light diffuser. [Hills](odin-landscape-hills.jpg) · [Reef](odin-landscape-reef.jpg)
· [Sunset](odin-landscape-sunset.jpg) · [Midnight](odin-landscape-midnight.jpg)
· [Forest](odin-landscape-fen.jpg).

Desktop Forward+ on an isolated software Vulkan display, visual checks only.
[Salon](pc-cabin.jpg) · [Service deck](pc-engineering.jpg).

## Handheld measurements

Godot 4.7.2, Vulkan Mobile at 1280 × 720 in the existing Gamescope session.
Use an isolated XDG home, the test avatar and the [benchmark](../../../experiences/ship-home/tests/graphics_bench.gd)
with `-- --staged --live --lighting`. Inputs and positions are scripted.
Each rate is the median of nine consecutive one-second intervals, capped at
60 FPS. An interval may straddle a refresh. The logs also show per-interval
p95, longest frame and 3D scale. Screenshot readback happens outside the
measurement. Tests exercise a camera crossing the two decks, a berth, and
flight, then fixed ocean and forest viewpoints. The first four views use the
adaptive defaults. The others use the same configured scale in each pair
(75% Flip, 100% Odin). A capped result can hide differences in GPU cost.

| View | Flip 2 FPS | 3D % | Odin 2 FPS | 3D % |
|---|---:|---:|---:|---:|
| Salon | 37.3 | 70–80 | 60.0 | 100 |
| Service deck | 36.2 | 75–85 | 58.9 | 95–100 |
| Orchard berth | 59.9 | 75–100 | 60.0 | 95 |
| Flight | 60.1 | 100 | 59.8 | 95 |
| Sea, shafts on | 59.9 | 75 | 60.0 | 100 |
| Same view, shafts off | 60.0 | 75 | 60.0 | 100 |
| Hollow fen | 60.0 | 75 | 60.0 | 100 |
| Same view, banks off | 59.9 | 75 | 60.0 | 100 |
| Banks restored | 59.7 | 75 | 60.0 | 100 |

[Odin samples](odin.txt) · [Flip samples](flip.txt).

## Rendering scope

The sector Source and island sun supply the direction for the exterior light.
The island sky, foliage and the water share the local sun angle. The water
samples the sky in reflected directions. Reflections of arbitrary moving
objects still require the separate Forward+ setting. Terrain preserves an
indirect component when an object casts a shadow over the direct light.

God rays use radial depth samples within the projected sun area. Opaque
geometry interrupts the light. The pass fades near the screen edge and is
disabled when the emitter is off-screen. It cannot infer occluders outside
the view or in transparent materials that do not write depth. Standard uses
eight samples and Full fourteen. Basic skips the pass. Cabin shafts use
bounded analytic volumes with no screen copy. They follow lamp power and the
pilot dimmer. They do not simulate multiple scattering in an entire volume.

On a fixed 85% Flip service view the first experimental ceiling cost more
than the beams. The plain ceiling reached 33.7 FPS in the middle sample,
compared with 23.9 with procedural ceiling shading and 24.8 with shafts
disabled. The final ceiling uses a conventional material with geometric
joints. The camera can skip the salon when the lift aperture is out of view.
The pilot, physics, furnishing data and other moving parts are unchanged.

## Coverage

Checks include live graphics changes, the lamp and its reflected highlight,
pilot dimming, the lift aperture, biome clocks, departure from the atmosphere,
service stations, the pause menu and the 13 landing sites. Standalone tests
cover title, controls, settings and operations. A private Windows x64 installer
upgrade from 7 to 8 under Wine kept a sample display.cfg. Native Windows,
Odin 3, long sessions and physical button input were outside this visual run.

## Open stability checks

On Flip 2, an [earlier run](flip-interrupted.txt) of build 90b37c38299dbfb7
lost the Vulkan device as the ship entered the cockpit view. The kernel
reported a GPU hang and recovery. An [immediate repeat](flip-retest.txt)
completed without a change to the game or driver. See also the
[previous investigation](../2026-12-15-shore/). Repeated transitions and
long play sessions are still required before publishing an update.

On Odin 2, two separate exploratory multi-island camera scripts stopped
responding on exit after the last capture. Only those test processes were
terminated. This was not reproduced in the staged benchmark. No reboot or
driver changes.

## Deck light comparison

One service lamp switched on and off, with the player, camera and other
lights unchanged. Mean relative luminance on the same 84 × 45 patch of
brushed metal at (585, 635) in each 1280 × 720 capture. Values are measured
from the decoded JPEG after sRGB linearisation using Rec. 709 weights. These
are image samples, not measurements of the display or the full scene.

| Device | Lamp on | Lamp off | Ratio |
|---|---:|---:|---:|
| Odin 2 | 0.08372 | 0.01846 | 4.53× |
| Flip 2 | 0.07271 | 0.01644 | 4.42× |
