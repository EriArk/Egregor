# Counterweight

An original sound design for the Egregore observation car, 27 December
2026. Created with Codex. All [22 performances](../../assets/audio/rail_audio/),
instrument models, render code and tests use **GPL-3.0-or-later**. See the
[project licence](../../../../LICENSING.md). The offline tools start from
noise, mechanical resonators, air and contact models. They use no samples,
soundfonts, speech, recordings of vehicles or external services.

## The 15.5 second crossing

The same carriage visits different places. The bolt, the weight coming
off the pads and the last small click are recognisable in either direction.
Both stops lend it their own hardware, including the pressure wakes from
their guides. The island biome and the existing port architecture select
the two ends independently.

| Family | Origins and destinations | What comes through the floor |
| --- | --- | --- |
| Wood | Orchard, autumn | A block under tension and a dowel rattling in its hole |
| Iron | Cinder, steppe, ember | A heavier shoe, rack and pawl, a low vent |
| Water | Sounding, fen, reed | The pressure return in two pipes of different lengths |
| Glass | Prism stations and reefs | A moving seal and two gently beating panes |

* The doors meet at 0.45 s. The pads let go at 0.67 s and a softer shoe
  settles just beyond the first guide. At 10.6 s the two brakes start
  drawing air. A load on the deck at 14.97 s and a last detent at 15.16 s
  leave room for a natural decay before the host removes the car.
* Each guide is a real mast on the [lane](../../scripts/tram/lane.gd).
  The normal of its transverse plane and the lane position give the
  crossing by bisection. The pressure crest in both takes is at 380 ms.
  The [sound node](../../scripts/rail_audio/ride.gd) adjusts the attack
  time along with the playback rate. Wider masts displace more air.
  The cabin carries part of a fast wake so its stereo sweep remains
  audible. The source still meets the actual mast at the crossing.
* The inductor pitch follows coil load and motion along the lane. Its
  sample position is the integral of the same speed curve. The room
  comes forward at the window cut and the drive recedes. A cuff moves
  with the seated passenger’s hand from 4.31 to 6.95 s. A leather case,
  loose buttons or a folded page moves on the adjoining seat. There
  are no spoken lines. The accompanying vessel has a separate source
  following the actual escort when present.
* The music stays with the host. Windows in Motion can carry its
  flugelhorn, cello and quiet brush through the two different approaches.
  The mechanical sound does not depend on the bar where the pilot boarded.

## Host interface

Attach one instance of `ride.gd` to the validated, built tram as a child
after its masts have been placed. Call `build(ship, ride, from_entry, to_entry)`
with the two dictionaries from the expedition plan. Call `tick(dt)`
after the ride’s own `step(dt)` and `drop()` before every end, including
a skip or cancellation. Exiting the tree also releases the bank. The
host fades the previous shore beds and keeps the usual line programme
and alert routing. Do not layer the old launch cue on boarding.

The two terminal mechanisms and the six guide crossings use Effects.
Air, inductors, seats and the escort use Ambience. No shared bus, listener
or score deck is added or changed. Start, focus loss and host suspension
hold existing playback even when the host stops calling step. A silent
channel can rejoin at the present position. The foreground yields 11 dB
to speech or radio and 15 dB to a warning or danger. The ride supplies
the only event clock. A long step discards expired gestures.

There are at most six player nodes. The bank uses one outstanding local
background read at a time. The short departure latch can start synchronously.
Unused families stay on disk. No file loops. The complete bank occupies
1,148,566 bytes before import. The largest selection for one route is
708,308 bytes and the upper bound for simultaneous playback is 591,838
compressed source bytes. Decoder buffers and node overhead are additional.

## Production and checks

From Ship Home, render to an empty scratch directory. The reference tools
are Python 3.12.3, NumPy 1.26.4, SciPy 1.11.4, SoundFile 0.12.1 and
FFmpeg 6.1.1 with libvorbis. Each 32 kHz performance uses its own fixed
seed and stream serial. To render a subset append the stems to the command.
The [audit](check.py) checks the decoded whole bank including edge levels,
mono compatibility, true peak, gesture times and size.

```sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
python3 tools/rail_audio/render.py "$PC_SCRATCH/counterweight"
python3 tools/rail_audio/check.py "$PC_SCRATCH/counterweight"
python3 tools/rail_audio/check.py
```

Use a disposable imported project and isolated user data for Godot.
Both tests use a minimal pilot, the real atlas and tram code, the existing
bus layout and the Dummy audio driver. They place the real guide meshes
without mounting the actors or loading a game. The control test uses the
existing companion preview and incoming alert as separate stimuli. Neither
appears in the exported soundscape or the listening route.

```sh
godot --headless --rendering-method gl_compatibility --audio-driver Dummy \
  --path "$STAGE" --script res://tests/frontier_rail_audio.gd
godot --headless --rendering-method gl_compatibility --audio-driver Dummy \
  --path "$STAGE" --script res://tests/frontier_rail_audio_mix.gd -- --save
```

The optional listening route writes four stereo little-endian float32
taps under `user://`, named `rail-Bus-Rate.f32`. Master includes the actual
music transitions. Music, Ambience and Effects are pre-fader references.
To hear the unsweetened mix on the default 44.1 kHz driver use

```sh
ffmpeg -f f32le -ar 44100 -ac 2 -i rail-Master-44100.f32 -c:a libvorbis -q:a 5 ride.ogg
```
