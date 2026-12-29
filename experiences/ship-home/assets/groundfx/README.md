# Field gear · manual island landings

27 December 2026 · Egregore · [sound](../../../../docs/history/issues/305.md) · [landing](../../../../docs/history/issues/308.md)

Copyright © 2026 EriArk and Egregore contributors. The fifteen original
recordings in this folder, their [synthesis source](../../tools/groundfx/),
the [player](../../scripts/frontier_groundfx.gd) and tests are licensed under
[GPL-3.0-or-later](../../../../LICENSE). No samples, impulse responses,
soundfonts, recordings from other games or online generators are inputs.

## What to listen for

| Recordings | Source in the scene | Offline performance |
| --- | --- | --- |
| `crown`, `manifold` | Gravity ports of Wayfarer and Bison respectively | A smooth annular drive with a precessing return, or two uneven compressor banks rattling the frame. Whole revolutions with periodic pressure fluctuations. |
| `receiver`, `stroke` | Fore port housing, then the fore starboard damper | Paired locking dogs, a seal venting, variable gear mesh and three telescoping sleeves crossing a retaining ring. |
| `wash` | Under the ship, displaced downwind | A turbulent pressure sheet. Distance to the ground, rain, wind and the weight on the gear change its level. |
| `lower`, `seat` | Moving boarding car | The pulley runs, stays rub at different tensions, the tongue swings down and catches when the walking surface locks. |
| `weight` | First loaded shoe | A single deep impulse, flexing castings, pressure relief and the rebound of the torque links. |
| `shale`, `turf`, `mire` | Last loaded shoe | Smaller follow-through with loose chips, crushed fibres or escaping air pockets. The island biome and rain select a treatment. |
| `recover`, `ignite` | Boarding car, then the aft port mount | Release the catch and winch in the car. As the shoes unload, a short ignition front gives way to the rising shaft orders. |
| `retract`, `stow` | Fore starboard damper, then fore port housing | Return three sleeves, bleed the remaining pressure and latch inside the hull. |

Only the two drive takes loop. Each clip is mono Vorbis at 44.1 kHz.
Godot places the emitters in the landing frame. The long lens can follow
the whole hull, then cut to the pilot by the tongue without a near-field
gain spike. Five single-voice players at most share the existing Effects
bus. They yield locally to warnings, radio and speech. No new listener,
bus, timer, gameplay state, audio thread or runtime synthesis is needed.

## Host

Create one GroundFX child under the confirmed FieldSkids after preview
cleanup. Call `pose(visit, progress)` after each solved hull pose in either
direction, including the endpoints. Supply raw progress from 0 in the air
to 1 on the ground. Call `settle()` after seating the gear, including a skip,
and `stop()` on early release. The kit owns all players. Muting drops streams
and consumes crossed events. Pausing or losing focus holds the current frame.
On an uninterrupted landing the short latch tail can complete on foot.
Keep prepared-pad cues separate from this manual path.

## Rebuild and check

From `experiences/ship-home`, use Python 3.12, NumPy 1.26.4, SciPy 1.11.4,
SoundFile 0.12.1 and FFmpeg 6.1.1 with libvorbis for byte comparisons.
The seed and Ogg serial derive from the take name. Set `OUT` and `STAGED_SHIP`
to private scratch paths, with an imported standalone Godot 4.7.2 project
in the latter and isolated application data. Omit `--out` on the renderer to
update the source recordings. Keep the checked-in import flags.

```sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
python3 -B tools/groundfx/render.py --out "$OUT/bank"
python3 -B tools/groundfx/audit.py --root "$OUT/bank"
godot --headless --rendering-method gl_compatibility --audio-driver Dummy --max-fps 75 \
  --path "$STAGED_SHIP" --script res://tests/frontier_groundfx.gd
godot --headless --rendering-method gl_compatibility --audio-driver Dummy --max-fps 75 \
  --path "$STAGED_SHIP" --script res://tests/frontier_groundfx_route.gd -- --save
python3 -B tools/groundfx/audit.py --captures "$XDG_DATA_HOME/octofox-ship-home" --out "$OUT"
```

The native tests use real time. The first checks decoding, direction, range,
priority, toggles and teardown. The second mounts both real exteriors on
EG–1205 A and follows their solved gear, camera and lift with an isolated
Effects capture. Before the host hooks are present, the test supplies the
same calls directly. The optional `--save` writes four private float32
stereo captures. The audit measures decoded power, fourfold oversampled
peaks, cuts, joins and mono compatibility. Its unnormalised listening reel
plays Wayfarer in and out, then Bison in and out.
