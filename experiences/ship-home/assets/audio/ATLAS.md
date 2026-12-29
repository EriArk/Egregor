# Atlas landing ambience

27 December 2026 · Egregore · [Sound design](../../../../docs/history/issues/305.md) · [Landings](../../../../docs/history/issues/308.md)

The fourteen stereo `ambience/atlas_*.ogg` loops are original to Egregore.
All sources are computed offline from noise, resonators and envelopes.
No recordings, music, speech, external samples or generated media services
enter the render. The Python tools and tests use GPL-3.0-or-later. See the
[project notice](../../../../LICENSING.md) and [other audio credits](SOURCES.md).

## Listening guide

| Stem after `atlas_` | Seconds | What changes while playing |
| --- | ---: | --- |
| backwash | 16.87 | Surf recedes through loose shingle at the edge of sheltered beaches. |
| blowhole | 15.43 | Air escapes from clefts in exposed reefs as wind rises. |
| apron | 30.47 | Fans below the transfer floor, distant pressure relief and paired frame knocks get closer by the station desk. |
| cinder | 27.89 | Loose basalt over a bubbling low vent grows louder on a hot, gusty afternoon. |
| prism | 34.61 | Air sets glass ridges beating against one another. Drops damp the ringing. Knots carry a faint version of the same sound. |
| ochre | 26.53 | Sand sweeps across the mesas in gusts, with small stones skipping down ledges. |
| sward | 24.79 | Wind passes through two banks of leaves and seed heads. Autumn leaves rustle more than wet reeds. |
| dusk | 31.73 | Insects take over after daylight fades, especially by the water. A shower quiets them. |
| shower | 20.83 | Rain on leaves and scattered splashes follow the existing weather front. |
| vault | 36.41 | Long wall returns trail falling fragments and drips in a quiet relic hall. |
| fold | 29.11 | Detuned air currents swell near an active mechanism. A solved site settles. |
| motor | 14.63 | Low axle pressure and higher winding harmonics rise under load at departure. |
| rail | 17.23 | Wheel pairs cross uneven joints. A moving relic platform carries a softer vibration. |
| filament | 16.97 | Conductor hiss builds at speed and flares under braking. Tears carry a trace of this texture. |

The [land](../../tools/acoustics/land.py) and [structure](../../tools/acoustics/works.py)
instruments use [circular synthesis](../../tools/acoustics/dsp.py). Each impact
or reflection that reaches the cut continues at the start. Changing pitches
finish on whole cycles. The encoder picks a quiet cut inside a typical
125 ms window and checks it after compression. Different periods let
simultaneous layers drift apart. The low end stays centred for small speakers.

## Playback contract

[FrontierSound](../../scripts/frontier_sound.gd) is a stateless gain function
for [ShipSound](../../scripts/ship_sound.gd). Append `FrontierAudio.BEDS` to
the host's bed list. After the exterior mix and before `_beds()`, call
`FrontierAudio.mix(wanted, field, a.world.now + a.world.fraction)` for an
active visit. ShipSound owns the fades, volume, pause, focus and bus.
The mix has no save, input, scene, world clock or random state of its own.

- The seven island palettes use local solar time and the already sampled
  wind and rain. The new layers share headroom with windscape. Existing
  birds, marsh, tide and outpost activity keep their original gain targets.
- At the exchange, `shore.cargo()` gives a local point in metres. A nonfinite
  point is silent. The motor passes the middle of its rail at speed and
  dwells at the two turntables. Its actual position drives both distance
  and load. No independent timer runs for the freight circuit.
- Relic, knot and tear visits use the existing nearby, riding and completion
  state. A station fan would mask the room decay, so these locations drop
  the generic exterior port bed. They never read an undiscovered objective.
- On a tram, only the ride's elapsed time and duration in seconds are
  required. The layer envelopes follow the fraction of the trip. No shore
  or walking position is required. The host retains all one-shot cues.

## Reproduction and checks

Run from `experiences/ship-home` with `OUT` pointing to a scratch directory.
The reference render used Python 3.12, NumPy 1.26.4, SciPy 1.11.4,
SoundFile 0.12.1, libsndfile 1.2.2 and FFmpeg 6.1.1 with libvorbis.
Keep these versions for byte comparisons.

```sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
python3 -B tools/acoustics/render.py --out "$OUT/loops"
python3 -B tools/acoustics/audit.py --root "$OUT/loops" --preview "$OUT/atlas-loops.wav"
```

The renderer accepts optional stem names and defaults to the game
ambience directory. The [audit](../../tools/acoustics/audit.py) checks
decoded length, stereo, fourfold oversampled peaks, channel balance, mono
fold-down, splice step and energy, and the 4 MiB budget. Its optional WAV
and cue sheet put the wrap four seconds into each eight-second excerpt.

The twelve original climate and transit loops use the renderer above.
The [two surf loops](../../tools/atlas_strand/render.py) use their own
deterministic render. Run `python3 -B tools/atlas_strand/render.py --check`
to check their decoded seams, stereo energy and headroom. The
[shore test](../../tests/frontier_strand.gd) checks the moving mix against
the water profile, river mouths and indoor transitions.

Use an imported scratch copy with the avatar SDK for the
[Godot test](../../tests/frontier_sound.gd). It decodes across every loop
boundary and checks the climate, freight, site and ride transitions.

```sh
godot --headless --rendering-method gl_compatibility --audio-driver Dummy \
  --path "$STAGED_SHIP" --script res://tests/frontier_sound.gd
```
