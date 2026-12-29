# Wayfarer sound effects

27 December 2026 · Egregore · [Sound design, issue 28](../../../../docs/history/issues/305.md)

These are original, code-authored Egregore recordings. All ingredients are
computed offline from noise, oscillators, envelopes and modelled resonances.
No source recordings, game extracts, network services or sample libraries
are used. The synthesis source and tests carry GPL-3.0-or-later. See the
[project notice](../../../../LICENSING.md) and [audio credits](SOURCES.md)
for the other material in the game. Where a stem name is reused, the list
below identifies the current render. Older mixes can still contain layers
from the previously credited recordings.

## Recordings

Each name below refers to a 32 kHz Ogg Vorbis file. The directional
fixtures, flyby and impacts are mono for positional playback. The other
recordings use a centred low end and stereo air, reflections and details.

| Location | Stems | Source |
| --- | --- | --- |
| `ambience/` | `hull`, `drive`, `thrust`, `field`, `port`, `pass`, `vent` | [Pressure, shafts and air](../../tools/wayfarer_sfx/engines.py) |
| `effects/` | `launch`, `boost`, `bleed`, `cruise`, `rise`, `jump`, `arrive`, `approach`, `touch`, `moor` | [Flight, passage and supports](../../tools/wayfarer_sfx/engines.py) |
| `effects/` | `toggle`, `relay`, `rail`, `latch`, `lift`, `pressure`, `flex`, `loose`, `jet`, `deck0`, `deck1`, `deck2` | [Mechanisms and footfalls](../../tools/wayfarer_sfx/fixtures.py) |
| `effects/` | `scanner`, `ping`, `clear`, `warn`, `incoming` | [Optics and annunciators](../../tools/wayfarer_sfx/fixtures.py) |
| `effects/` | `pickup`, `spinner`, `mast`, `freight` | [Equipment and cargo](../../tools/wayfarer_sfx/fixtures.py) |
| `effects/` | `cannon`, `beam`, `seeker`, `shield`, `armour`, `collapse` | [Weapons and impact responses](../../tools/wayfarer_sfx/ordnance.py) |

## Reproduce and check

Run from `experiences/ship-home`. The renderer uses the per-stem seeds
and explicit Ogg stream serials in [synth.py](../../tools/wayfarer_sfx/synth.py).
The reference environment was Python 3.12, NumPy 1.26.4, SciPy 1.11.4,
SoundFile 0.12.1 with libsndfile 1.2.2, and FFmpeg 6.1.1 with libvorbis.
Use the same toolchain for byte comparisons.

```sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
python3 -B tools/wayfarer_sfx/render.py --out "$OUT/bank"
python3 -B tools/wayfarer_sfx/audit.py --root "$OUT/bank" --preview "$OUT/wayfarer.wav"
```

Set `OUT` to a scratch directory. Omitting `--out` writes the game's Ogg
files. Append stem names to render a subset. The audit checks decoded
lengths, channels, fourfold oversampled peaks, mono fold-down and loop
boundaries. The optional audition WAV includes a wrap of each loop and
the one-shots in the order listed in its adjacent cue sheet.

Run [wayfarer_sfx.gd](../../tests/wayfarer_sfx.gd) with Godot 4.7.2
in a staged project with the SDK and test data isolated.

```sh
godot --headless --path "$STAGED_SHIP" --fixed-fps 60 --script res://tests/wayfarer_sfx.gd
```

## Integration

[Drive audio](../../scripts/ship_drive_audio.gd) reads the existing
flight state. The idle and thrust layers follow actual drive output,
including loss of power. The shift winding follows capacitor progress.
The field holds during a delayed sector handover. Propulsion and fixtures
use Ambience. The charge, scanner, one-shots and alerts follow Effects.
The field scanner only sustains while taking a reading. The existing
successful record operation owns the confirmation.

A landing using the regular controller needs no extra audio calls. Entering
`Mode.LANDING` starts the approach mechanism. The controller's `CAPTURE`
stage triggers the load on the four shoes. Reaching `Mode.BERTH` after
landing closes the locks. `Mode.DEPARTING` releases them. Keep the
controller running through the transition and keep dispatch on port radio.

An independent scene that bypasses these transitions can call
`home.sound.cue("approach", -9.)` once on an accepted approach,
`home.sound.cue("touch", -6.)` on actual contact and
`home.sound.cue("moor", -7.)` on confirmed attachment. Use
`home.sound.cue("launch", -7.)` once on release. Skip events that
never occur on an abort, and avoid duplicating the normal controller's
calls on camera changes, skipped cinematics or restored saves.

For new equipment, call `home.sound.cue(key, db)` once at the event.
The following clips are available to callers and have no automatic triggers.

| Key | dB | When to play |
| --- | ---: | --- |
| `pickup` | −10 | A small item changes hands. |
| `spinner` | −9 | The ratchet starts charging the flywheel. |
| `mast` | −9 | The telescopic mast begins to extend. |
| `freight` | −7 | The pallet takes the weight and the stops engage. |

Keep `clear` for a confirmed result and `relay` for a switch. The moving
parts have their own transients, so they need no extra click or chime.
