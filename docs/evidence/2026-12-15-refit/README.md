# Egregore 10 · interior and visibility through the lift

15 December 2026. Private test installations of Ship Home on Odin 2 and
Flip 2 use `35ee7fc544e0e36a`. The Linux OctoFox desktop uses
`071fca56e64ba1d3`. The previous installations remain available for rollback.

## Camera plates

| View | Flip 2 before | Flip 2 after | Linux Forward+ |
|---|---|---|---|
| Window seats | [9](baseline-port.jpg) | [10](flip-port.jpg) | [10](pc-port.jpg) |
| Overhead loom | [9](baseline-hangar.jpg) | [10](flip-hangar.jpg) | [10](pc-hangar.jpg) |
| Cores | [9](baseline-shield-core.jpg) | [10](flip-shield-core.jpg) | [Drive bay](pc-bus.jpg) |

Odin 2 · [Dome](odin-dome.jpg) · [Window lounge](odin-saloon.jpg) ·
[Lower deck](odin-hangar.jpg) · [Drive bay](odin-bus.jpg) ·
[Both generators powered](odin-cores.jpg) · [Shield isolated](odin-isolated.jpg)

The fixed-camera photographs use the same geometry and ordinary game
lighting with the HUD and avatar hidden. The isolated shield is an in-memory
test of the real indicator logic. The separate engineering test also toggles
the drive through the station controls. No pilot inventory, saves or account
connections were used. Desktop views used software Vulkan for appearance only.

## Measured route

Godot 4.7.2, Vulkan Mobile, 1280 × 720 output. In a fresh data directory
use [graphics_bench.gd](../../../experiences/ship-home/tests/graphics_bench.gd)
with a local sample avatar in SHIP_TEST_DESCRIPTOR, SHIP_CAPTURE_DIR and
`-- --staged --refit`. The same test was run against the previous install
`77c912957882810e` for comparison. Only the subsequent photo pass changed.
The Flip 2 used Low at a fixed 75% scale, Odin 2 Medium at 100%. The test
temporarily switched off adaptive resolution and kept the shadow, antialiasing,
sync and frame cap defaults. It approached the actual stations with a third
person camera, avatar and HUD. Each station had 36 warmup frames and two
120-frame yaw sweeps with an amplitude of 0.68 radians. No screenshot readback
ran during measurement. Frame times include scheduling and the frame cap.
GPU time and submitted primitives are medians. The 95th percentile describes
the slower frames. Short samples can vary with thermals and driver caches.

| Station and pass | Flip fps 9 → 10 | GPU ms | Frame p95 ms | Primitives | Odin fps 10 |
|---|---:|---:|---:|---:|---:|
| Fabricator upstairs · 1 | 35.1 → 34.3 | 25.68 → 26.40 | 31.1 → 32.2 | 603k → 490k | 51.4 |
| Fabricator upstairs · 2 | 36.3 → 35.8 | 24.10 → 24.68 | 31.5 → 31.9 | 603k → 490k | 60.0 |
| Main bus · 1 | 38.2 → 34.9 | 22.96 → 13.63 | 31.4 → 65.6 | 602k → 282k | 54.5 |
| Main bus · 2 | 42.4 → 49.8 | 20.44 → 13.29 | 25.3 → 31.9 | 601k → 281k | 59.1 |
| Kite cradle · 1 | 44.3 → 58.5 | 19.14 → 12.82 | 29.7 → 22.0 | 368k → 300k | 59.0 |
| Kite cradle · 2 | 45.5 → 60.4 | 19.05 → 12.72 | 24.0 → 19.2 | 368k → 300k | 58.5 |
| Shield generator · 1 | 43.0 → 46.8 | 19.55 → 14.89 | 26.3 → 28.9 | 581k → 288k | 59.5 |
| Shield generator · 2 | 43.4 → 45.9 | 19.55 → 14.92 | 26.2 → 29.2 | 581k → 288k | 58.5 |

[Baseline](baseline.txt) · [First revision](trial.txt) ·
[Installed Flip](flip.txt) · [Installed Odin](odin.txt)

The initial pass at the main bus is still slower on Flip, with a 65.6 ms
95th percentile despite an improvement in median GPU time. The repeat
pass improves from 42.4 to 49.8 fps. The upper fabricator remains near
36 fps. Before release check the first descent with frame and pipeline
timestamps and repeat the lift approach in a longer session.

The first revision reduced primitive counts but slowed the shield view.
The final pass tests the projected extent of the real lift aperture against
the camera frustum. When the opening is out of sight below deck the salon
lights retire with its static meshes. Pause restores both decks before
control passes to the photo camera. The installed version keeps the two
independent generator lights.

A separate temporary profiling script tried to change shading modes and
shader source during rendering on Flip. It stopped making progress before
the first sample. Only that test process was stopped. The script did not
ship. It gave no evidence about the cause of earlier Adreno resets.

The first diagnostic photos inherited the last walker's visibility state.
For the plates above the camera restores both decks before moving, just as
the pause menu does. The repeat photo-only run skipped the timed sweeps.
It used the same installed code. The measurements are from the full run.

## Checks and private packages

- [Mesh and collision checks](../../../experiences/ship-home/tests/checks.gd)
  validate closed seams, triangle winding, dimensions, actual wall contact
  and camera spring clearance. The old test freed the avatar client while
  the room still needed it and assumed a fixed x coordinate on a curved hull.
- [Graphics](../../../experiences/ship-home/tests/graphics.gd) and
  [engineering](../../../experiences/ship-home/tests/engine_room.gd) cover
  the shaft, photo mode, cockpit shading and generator state. Additional
  runs covered the mission deck, cargo, cabin stations and flight recovery.
- Private standalone Linux build 10 replaced 9 with a rollback copy.
  Linux title, options and operations training passed. Windows installer
  9 → 10 preserved a sample settings file under Wine and passed operations
  training. Native Windows and manual handheld play remain unverified.
  No public feed, system updates or driver changes.

Local test package SHA-256 values

```
ea7a05a19103ccd1e0f1ff192f7c32597343b39f84d05330516798c1526866cc  Egregore-Setup-x64.exe
9541c493eb92c3552e7be6a2bd6437542f1cf28eb89a245b83cdb870e3dbee0d  Egregore-Linux-x86_64.tar.gz
```
