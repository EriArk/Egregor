# Pilot station and Egregore field

Matched captures compare main at `3b54a72f` with the revised scene. The camera is at the seated eye at 78° in both forward shots. The design target was the owner's second ordinary-flight concept. The recorded description guided the instrument order and materials. The images here are game renders. The small SYS hull diagram is a top projection of the existing saucer model. The materials, field shaders and fibre meshes were authored in this change.

| Capture | Content |
| --- | --- |
| [Forward comparison](bridge-comparison.webp) | Same pilot, position, heading and field of view |
| [Instruments](instruments.webp) | Power, locator, gimbal, beam, seeker and landing |
| [Flip 2](flip-cruise.webp) | 960×540 cruise view captured from the running Adreno renderer |
| [Flip 2 forward](flip-forward.webp) | 1280×720 on the handheld |
| [Regional fields](regional-fields.webp) | Source-facing views in Lantern, Prism, Cinder and generated Stillwater Fold |
| [Old wrap](old-wrap.webp) | Same view across negative Z before and after |
| [Rotation](turn.mp4) | Previous on the left, revised on the right. One yaw revolution with pitch to both poles and roll |
| [Translation](move.mp4) | Fixed attitude from the sector origin to (10000, 1700, −3200) metres. The far field holds position while the regional shell moves |
| [Flight recording](flight.mp4) | Excerpts from the scripted cruise, shift, armed encounter and docking circuit |

## What produced the seam

The old sky multiplied longitude by non-integer frequencies. The two limits of the sine at −π and +π differed, producing a vertical step even while the ship was stationary. The current field is a continuous function of the unit direction, regional Source bearing and phase. Flight stars use the existing instanced star field. The local fibres have finite, depth-tested geometry and fade out with distance. The directional diagnostic viewport omits the star meshes and local geometry so their pixels cannot mask a seam.

The image regression compares the adjacent columns through the wrap with the immediate horizontal gradient on each side, directly on the rendered texture. Over four regions the former peak excess luminance ranged from 0.093 to 0.144 on a 0–1 scale. The new range was 0.014 to 0.024 on both renderers. The threshold is 0.04. The translation and rotation clips use a fixed shader clock.

## Running the probes

Use an imported Ship Home project, a disposable XDG_DATA_HOME and the Vulkan Mobile renderer. Set SHIP_CAPTURE_DIR to an empty directory and run Godot with `--resolution 1280x720 --windowed --disable-vsync --audio-driver Dummy -s tests/flight_optics.gd`. Set SHIP_ASSERT_CONTINUITY=1 for the regression and SHIP_OPTICS_MOTION=1 to capture both clips. Run `tests/flight_bench.gd` with the same settings for the six-pose comparison. HELM_SHOTS enables the control and weapon screenshots in `tests/avionics.gd`.

The avionics circuit exercised contact selection, clearance, power allocation, egress from instrument focus, controller shortcuts, touch, cruise, shift, fixed and gimballed pulse, beam, seeker, point defence and assisted landing. Impact checks cover shield absorption and penetrating hull damage. The compact Flip circuit used injected input and a fixed simulation rate. Flight, pilot, boarding, atlas, regional geography, survey, passenger transfer, freight, shared traffic, preferences, Photo mode and the native dispatch regressions ran separately. Two real client processes on the development PC resumed one account's consignment and received one payment using disposable PostgreSQL and native simulation instances.

## Frame timing

Linux used a GTX 1660 Ti, Flip 2 used Turnip Adreno 650. Both ran Godot 4.7.2 Mobile in a 1280×720 window. Each route pose warmed for 40 rendered frames, followed by 180 samples with image readbacks outside the sample window. The cruise camera translates at cruise speed. The other poses isolate a fixed scene. The separate forward probe sampled 360 warmed frames. In the measurement file, time pairs are median and 95th percentile in milliseconds, “cpu” is viewport render CPU time, “gpu” is viewport GPU time, “ms” includes scheduling and presentation, “draws” is the median Godot draw-call count and “bytes” is Godot static memory. [Per-scene results](frame-times.json)

Hardware button feel, live disconnect/reconnect and a sustained thermal flight on Odin and Flip still require a hands-on pass. Short runs showed variable frame pacing at the occupied berth on Flip. The public build and OTA feed were outside this test.

On Flip 2 the repeated revised berth p95 was 24.0 ms, versus 49.9 ms in the first revised run and 35.2 ms in the original. In the translating cruise probe the original/revised GPU p95 was 13.2/12.0 ms. A longer occupied-berth pacing trace remains on the hardware checklist.
