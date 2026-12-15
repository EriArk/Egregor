# Egregore 12 · machinery and helm

15 December 2026. These are gameplay meshes and materials in Godot 4.7.2.
Fixed cameras hide the interface and pilot for close inspection. The
rotors continue to turn. No account, personal inventory or save was used.

| Assembly | Linux 11 | Linux 12 | Odin 2 | Flip 2 |
|---|---|---|---|---|
| Engine room | [Before](before-engines.jpg) | [After](after-engines.jpg) | [Odin](odin-engines.jpg) | [Flip](flip-engines.jpg) |
| Port drive | [Before](before-rotor.jpg) | [After](after-rotor.jpg) | [Odin](odin-rotor.jpg) | [Flip](flip-rotor.jpg) |
| Pipe junction | [Before](before-feed.jpg) | [After](after-feed.jpg) | [Odin](odin-feed.jpg) | [Flip](flip-feed.jpg) |
| Power distribution | [Before](before-board.jpg) | [After](after-board.jpg) | [Odin](odin-board.jpg) | [Flip](flip-board.jpg) |
| Breaker keys | [Before](before-rockers.jpg) | [After](after-rockers.jpg) | [Odin](odin-rockers.jpg) | [Flip](flip-rockers.jpg) |
| Fuel manifold | [Before](before-fuel.jpg) | [After](after-fuel.jpg) | [Odin](odin-fuel.jpg) | [Flip](flip-fuel.jpg) |
| Pilot controls | [Before](before-chair.jpg) | [After](after-chair.jpg) | [Odin](odin-chair.jpg) | [Flip](flip-chair.jpg) |
| Seat back | [Before](before-boarding.jpg) | [After](after-boarding.jpg) | [Odin](odin-boarding.jpg) | [Flip](flip-boarding.jpg) |
| Recline bearing | [Before](before-hinge.jpg) | [After](after-hinge.jpg) | [Odin](odin-hinge.jpg) | [Flip](flip-hinge.jpg) |

## Construction and checks

The [housings](../../../experiences/ship-home/scripts/fittings.gd) are built
once in their bay coordinates and attached to the existing culling groups.
Each of the five fixed assemblies has one indexed surface. The two drive
housings share geometry. The stationary cross is clear of the curved
impeller. Each blade ends at a radius of 446 mm inside a 450 mm lip.
The same plant state drives the rotors, six breaker keys and status lamps.
The hydraulic struts, brackets, cable loops and clamps are visual fittings.
The seat pose, reach targets, collision shapes and docking controls are unchanged.

The [engine room test](../../../experiences/ship-home/tests/engine_room.gd)
checks face direction, shared meshes, blade clearance, switch travel about
a fixed axis, helm dimming, deck visibility and isolation. The host also
ran pilot, graphics, cabin station, ship and deck flight checks.

## Device measurements

Same benchmark as [build 11](../2026-12-15-finishes/README.md).
Use a fresh test data directory, a local avatar in SHIP_TEST_DESCRIPTOR
and an output directory in SHIP_CAPTURE_DIR. Run
[graphics_bench.gd](../../../experiences/ship-home/tests/graphics_bench.gd)
with `-- --staged --fittings`. Each station has a 36-frame warmup and two
120-frame camera sweeps. Timing includes the avatar and HUD. Only the
photo pass switches to the close-up cameras. Both handhelds ran Vulkan
Mobile at 1280 × 720, with adaptive resolution off. Flip used Low at
75%, Odin Medium at 100%. Desktop images used software Vulkan Forward+
for appearance. No desktop FPS is inferred.

| Station · pass | Flip FPS 11 → 12 | Flip median GPU ms | Flip frame p95 ms | Flip draw calls | Odin FPS 11 → 12 |
|---|---:|---:|---:|---:|---:|
| Fabricator · 1 | 32.51 → 31.81 | 27.55 → 27.98 | 35.25 → 35.85 | 399 → 398 | 52.18 → 46.16 |
| Fabricator · 2 | 34.69 → 34.40 | 25.51 → 25.51 | 32.78 → 32.81 | 397 → 396 | 60.00 → 59.97 |
| Main bus · 1 | 31.98 → 30.95 | 16.45 → 19.76 | 68.25 → 70.94 | 179 → 183 | 54.14 → 54.11 |
| Main bus · 2 | 49.14 → 47.63 | 13.80 → 14.43 | 33.61 → 34.24 | 165 → 168 | 60.00 → 60.02 |
| Fighter bay · 1 | 60.01 → 54.53 | 12.86 → 13.02 | 19.71 → 23.22 | 180 → 178 | 58.55 → 59.01 |
| Fighter bay · 2 | 59.81 → 60.02 | 12.78 → 12.75 | 17.51 → 17.38 | 180 → 178 | 59.53 → 59.05 |
| Shield generator · 1 | 46.41 → 45.24 | 15.09 → 15.11 | 29.64 → 29.96 | 146 → 147 | 59.49 → 59.01 |
| Shield generator · 2 | 46.08 → 46.20 | 15.08 → 15.15 | 29.77 → 30.01 | 146 → 147 | 59.50 → 59.02 |

Raw results · [Flip 2](flip.txt) · [Odin 2](odin.txt).
A single run per build cannot establish a sustained performance change.
Repeat the first descent and the extended lift route before release.

## Test installations

Ship Home is selected on both handhelds at `867d18be7371dae0`
and on the Linux OctoFox desktop at `3e168b2578601470`. The previous builds
remain available. The four runtime scripts match the source byte for byte
in each installation and in the Windows staging tree.

The integrated desktop passed graphics, start and flight checks. Odin
passed graphics and start. The standalone Linux game passed title, options
and operations training. It was installed alongside the retained build 11.
Wine upgraded the Windows test game from 11 to 12 in an isolated prefix.
The test preferences survived, and the game passed operations training.
The wrapper process stopped after the Windows install. The game log and
installed files were checked directly and the remaining Linux steps ran
separately. No native Windows test or public release was performed.

SHA-256 of the local test packages

```
6df6d4aabc47aaf32a0d027e6dad1e055cf8e2486a835d29f8181b8494ab1482  Egregore-Setup-x64.exe
6a7be51f6483c67f0e32e0a6f11f91fa6956a9ac1fdcc52c95121dc9717da86c  Egregore-Linux-x86_64.tar.gz
```
