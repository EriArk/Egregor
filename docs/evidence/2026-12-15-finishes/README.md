# Egregore 11 · cabin finishes

15 December 2026. These are in-engine frames from the playable ship with the HUD and avatar hidden for the photographs. The camera positions and lighting settings match between the two Flip installations. Cloud and rotor positions vary with capture time. The Linux images use software Vulkan Forward+ for visual inspection only.

| View | Flip 2, previous build | Flip 2, build 11 | Odin 2, build 11 | Linux, High |
|---|---|---|---|---|
| Window seats | [Before](baseline-booth.jpg) | [After](flip-booth.jpg) | [Lounge](odin-booth.jpg) | [Lounge](pc-booth.jpg) |
| Reading lamp | [Before](baseline-table.jpg) | [After](flip-table.jpg) | [Table](odin-table.jpg) | [Table](pc-table.jpg) |
| Pilot chair | [Before](baseline-chair.jpg) | [After](flip-chair.jpg) | [Chair](odin-chair.jpg) | [Chair](pc-chair.jpg) |
| Port drive | [Before](baseline-rotor.jpg) | [After](flip-rotor.jpg) | [Rotor](odin-rotor.jpg) | [Rotor](pc-rotor.jpg) |

Odin 2 · [Upholstery](odin-cloth.jpg) · [Cabin](odin-lounge.jpg) · [Berth](odin-berth.jpg) · [Portholes](odin-glass.jpg) · [Aquarium](odin-tank.jpg) · [Fuel](odin-fuel.jpg)

Linux · [Upholstery](pc-cloth.jpg) · [Aquarium](pc-tank.jpg)

## Surface construction

A single 256 × 256 linear RGBA tile stores hide grain, directional machining, twill and scratches. The [offline generator](../../../experiences/ship-home/tests/bake_finish.gd) uses a fixed seed. Alpha is data, so border correction stays off. The separate walnut veneer was already in the ship. The [mesh preparation](../../../experiences/ship-home/scripts/cabin_finishes.gd) saves local coordinates, panel extents, dye and pattern before static geometry is combined. The two rotating impellers share one mesh. The [finish shader](../../../experiences/ship-home/shaders/cabin_finish.gdshader) keeps the seam shapes at all lighting levels and adds surface relief on Standard and Full. Window highlights and the aquarium meniscus use the existing panes without copying the framebuffer or adding a second light.

## On-device route

Godot 4.7.2, Vulkan Mobile, 1280 × 720. The [benchmark](../../../experiences/ship-home/tests/graphics_bench.gd) runs with a fresh test profile, a sample avatar in SHIP_TEST_DESCRIPTOR and a fresh directory in SHIP_CAPTURE_DIR. Use `-- --staged --finishes`. During measurement, the avatar and interface are present. The walker moves to each station and waits 36 frames, then sweeps the camera twice for 120 frames per pass. Resolution scaling is fixed to 75% on Flip 2 and 100% on Odin 2. The photo sequence runs after the timed route.

| Station · pass | Flip FPS 10 → 11 | Median GPU ms | Frame p95 ms | Primitives | Odin FPS 11 |
|---|---:|---:|---:|---:|---:|
| Fabricator upstairs · 1 | 33.5 → 32.5 | 26.57 → 27.55 | 34.6 → 35.2 | 490k → 491k | 52.2 |
| Fabricator upstairs · 2 | 35.5 → 34.7 | 24.75 → 25.51 | 31.8 → 32.8 | 490k → 491k | 60.0 |
| Main bus · 1 | 34.6 → 32.0 | 15.49 → 16.45 | 65.8 → 68.2 | 282k → 282k | 54.1 |
| Main bus · 2 | 49.5 → 49.1 | 13.33 → 13.80 | 32.3 → 33.6 | 281k → 281k | 60.0 |
| Kite cradle · 1 | 60.4 → 60.0 | 12.81 → 12.86 | 19.5 → 19.7 | 300k → 300k | 58.5 |
| Kite cradle · 2 | 59.8 → 59.8 | 12.72 → 12.78 | 19.1 → 17.5 | 300k → 300k | 59.5 |
| Shield generator · 1 | 46.3 → 46.4 | 14.90 → 15.09 | 29.5 → 29.6 | 288k → 288k | 59.5 |
| Shield generator · 2 | 46.6 → 46.1 | 14.92 → 15.08 | 29.1 → 29.8 | 288k → 288k | 59.5 |

[Flip 10](baseline.txt) · [Flip 11](flip.txt) · [Odin 11](odin.txt)

Odin held 59.5–60 FPS on the second passes. The first workbench pass and first entrance to engineering are slower. On Flip, the repeat workbench pass cost an extra 0.76 ms of median GPU time, with two more draw calls. First-pass p95 at the main bus was 68.25 ms, up from 65.78 ms. Only one pair of runs was sampled. This cannot distinguish small changes from thermal and scheduling variation. Investigate the first descent and repeat the extended lift and camera run before release. The strong table lamp reflection is specific to the high-detail desktop shot. The portable presets show a dimmer tabletop.

## Private delivery

The selected integrated version is `07df0376eaf57d82` on Odin 2 and Flip 2, and `9419a7605c5256a0` in OctoFox on Linux. Previous ship revisions are retained. The separate Linux game was updated from 10 to 11 with version 10 retained. Wine upgraded the Windows test build from 10 to 11 in a scratch prefix and preserved a sample preferences file. Native Windows graphics and physical controls remain untested. No public feed changed.

The ten changed runtime files match the source by SHA-256 on both devices, both Linux copies and the Windows staging tree. Re-running the tile bake also produced identical bytes. The host passed ship geometry and saves, graphics curves, cabin stations, engine room, mission deck, service deck and flight checks. The integrated PC copy passed graphics, start and deck flight. Odin also passed graphics and start. The standalone Linux tests covered the title, options and operations training. Wine passed operations training.

The first remote capture lost its controlling session during the timed run. Its incomplete samples were discarded. The two complete build 11 runs used separate clean test directories and wrote to local device logs before transfer. No player profile or account data was used during these tests.

SHA-256 of the local test packages

```
1ca585cf112e7d85ba26d734eb345a1808a9dc4821a9917fb5605e7698cb062e  Egregore-Setup-x64.exe
0780e687a013d67c90d33c50e4d7cd20fe8e01c049d9451d4d72eefeaa3e4946  Egregore-Linux-x86_64.tar.gz
```
