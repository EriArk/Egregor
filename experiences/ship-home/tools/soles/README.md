# The pilot’s boots

Original Egregore sound design, performances and implementation with Codex,
27 December 2026. The [eleven banks](../../assets/audio/soles/), this source,
[playback](../../scripts/soles/boots.gd) and [test](../../tests/frontier_soles.gd)
are licensed **GPL-3.0-or-later** under the [project licence](../../../../LICENSING.md).
Every contact starts with pressure curves, damped resonances and seeded noise.
Only the mathematical helpers in [yard.py](../hawsers/yard.py) are shared.
No samples, microphones, soundfonts or synthesis services are used.

## What the pilot hears

The boots roll across a changing contact patch. Crouching places the toe first
and spreads the load. A landing brings two heels down 18–41 ms apart and
compresses both legs. As the second foot takes weight, the cuff folds and a
padded buckle settles. Normal strides only occasionally move a loose strap.

| Key | Response |
| --- | --- |
| grass | Dry stalks comb through the lugs and a few nodes snap back. |
| leaves | A folded wet leaf squeezes out trapped air, then peels off the toe. |
| sand | A wedge of grains slides in small groups under a muffled heel. |
| basalt | Angular chips jam, fracture and fall back between loose stones. |
| water | A displaced sheet of shallow water curls and collapses over pinched bubbles. |
| timber | A plank flexes and a fastener catches as the board twists. |
| copper | The frame takes the heel. A loose bar answers across the grid. |
| ship | A compliant lining transmits a short low knock to the enclosed deck. |
| stone | A broad impact and a brief tread scrape reflect off heavy masonry. |
| glass | The smooth surface slips under the sole and frost breaks at the edge. |

Each boot can leave a single damp print or shed a little grit on the next
surface. Its history expires after 1.8 s or 5 m. A landing renews both soles.
Small changes in load, roll and rate keep the left and right placements distinct.
There are six walking/running takes, three crouching takes and three landings
on each material, plus fifteen independent detail gestures. The private picker
omits the last two ordinary placements and the last take in each smaller group.

## Host contract

Create one `preload("res://scripts/soles/boots.gd").new()` in ShipSound.
Call `boots.bind(self, home)` once after spatial setup. Use the existing
landing edge and stride gate in `_walk`. Preserve the separate cavern step
branch. The host resolves the floor at contact, including moving decks.
Unrecognised keys use stone.

```gdscript
boots.play(material, true, w.motor.crouched, w.motor.landing_speed)
# On a separate stride event
boots.play(material, false, w.motor.crouched, w.motor.actual_speed)
```

Speeds are positive m/s. ShipSound's presentation clock rejects duplicate
events and any incidental stride on the landing frame. There is no independent
step timer. Call `boots.hush()` before suspension, pause, profile changes,
muting or instant relocation. No resume call is necessary. Call `boots.drop()`
at teardown. A new bind also detaches the previous set.

* Three short spatial contacts let the previous floor die away in place.
  A fourth player contributes a near detail. A wet or gritty print takes the
  place of cloth. The players use the existing listener and local pilot axes.
  An alternate viewpoint softens the impact and loses the detail by 5.6 m.
  The contact falls silent at 14 m.
* Effects carries the boot sounds. Only the lower ship floor goes through
  Engineering into Effects. Gear stays dry. New strikes lose 7 dB under speech,
  radio and journal playback or 10 dB during danger and warning cues. Both
  priorities omit new gear accents. No shared players or mixer settings change.
* The first audible contact opens the required bank. At most two floors and
  one set of details stay cached, at most 540,288 bytes of PCM plus any still
  sounding clips, transient import data, engine objects and buffers. Each
  player has polyphony one. No continuous synthesis or script tick runs.
  The full source audio is 2,042,980 bytes.

## Production

[contact.py](contact.py) drives [surfaces.py](surfaces.py) at 32 kHz.
[render.py](render.py) weights presence, rounds strong peaks and resamples to
mono 24 kHz, signed 16-bit PCM. The source lengths in milliseconds match
`GROUND_MS` and `DETAIL_MS` in the player. Keep all WAV sidecars with
`compress/mode=0`, no trimming, normalisation, rate conversion or looping.
The player separates raw PCM at exact sample boundaries once on loading a
bank. The [audit](audit.py) inspects uniqueness, step and landing energy,
fourfold oversampled peaks, onset, tails, spectral balance and size. RMS250
uses the total energy of one event referred to a 250 ms window.

Run from Ship Home with Python 3, NumPy, SciPy, SoundFile and local FFmpeg
with libvorbis for listening copies. Pass material names after the output
directory to regenerate selected banks. Use disposable output and project
directories separate from Git.

```sh
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
python3 -B tools/soles/render.py "$QA/bank"
python3 -B tools/soles/audit.py --bank "$QA/bank"
python3 -B tools/soles/audit.py
```

Use an isolated Godot 4.7.2 project with the original bus layout, this
script, test and banks with imports. For the listening route also copy
the game's own [Cedar and Thread](../../assets/audio/music/FRONTIER.md)
and [wash](../hawsers/README.md) Ogg files and imports. Use private XDG
directories, import the copy and run the test. Without `-- --save` the
controls, resource limits, real audio and focus checks still run.

```sh
"$GODOT" --headless --rendering-method gl_compatibility --audio-driver Dummy \
  --path "$STAGE" --script res://tests/frontier_soles.gd -- --save > "$QA/native.log"
python3 -B tools/soles/audit.py --listen "$USER_DIR" "$QA/native.log" "$QA"
```

`USER_DIR` is the test project's isolated Godot `user://`. The two float32
stereo taps become `walk.ogg` (Master) and `contacts.ogg` (Effects) with
matching timestamps in `cues.md`. The route uses the original score gain
of 0.445 and a quiet wash around the shore, with Music 75, Effects 90,
Ambience 90 and Game volume 100. The listening copies retain these levels
with short fades at the excerpt boundaries. A separate offline comparison,
`materials.ogg`, presents the same four dry gestures on each surface in
2.5-second blocks. Floor classification, actual
player routes and the complete scene mix remain with the host.
