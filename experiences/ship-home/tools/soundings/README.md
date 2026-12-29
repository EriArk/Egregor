# Island field recordings

27 December 2026 · Egregore · [Collections, issue 22](../../../../docs/history/issues/299.md) · [Wild places, issue 32](../../../../docs/history/issues/309.md)

All eight [recordings](../../assets/soundings/) are original Egregore work,
created entirely with the offline instruments here. The source, tests and
rendered recordings use GPL-3.0-or-later. There are no recorded samples,
soundfonts, game extracts, third-party performances or network calls.
Listening to a discovery never needs microphone access.

## Performance

Each 7.2 s stereo take follows one observation. The first movement starts
at the banks, lifts at 1.20 s, crests at 3.40 s and settles from 5.60 s.
The room and material tails finish within the take. The journal plays
the same event in stereo. It recalls the biome, without storing a copy
of audio, a player's coordinates, weather or microphone input.

| Key | What to listen for | Instrument |
| --- | --- | --- |
| orchard | Scout, swarm, trailing pollen and the last pair folding their wings | Individual thorax resonances, separate stroke rates, changing angles and a chitin rasp |
| autumn | A gust curls around two seeds. Their spinning slows and they land apart. | Dry fibres, edge cracks, paired rotating blades and rebounding wood |
| fen | Lantern lilies breathe in succession. The wet lips part before the light escapes. | Air cavities, opening valves, resonant shells and a moving throat formant |
| reed | Cupped reeds bend under drops and throw water to the opposite bank | Bending tubes, trapped air bubbles, spray and delayed impacts |
| prism | Two opal banks turn in opposite directions and sing together in a fifth | Split glass modes, rim friction, sympathetic crystal and long cliff returns |
| steppe | Sand blows over the openings. One pipe jumps a register. | Pressure-driven flutes, wind through grass and sand skipping down rock |
| ember | Basalt vents release, then hot droplets patter and crack as they cool | A short pressure front, column resonance, bouncing glass and cooling ticks |
| contact | A thumb slides a grooved lever over centre and a spring seats against felt | Dry grip, brass, case, mechanism and stop in 380 ms |

[Microphone](microphone.py) implements deterministic pressure fields,
contacts, outdoor reflections and stereo mastering. [Grove](grove.py) and
[Stone](stone.py) perform the individual takes. Low modes are centred and
the two channels share a short lookahead gain trim for isolated peaks.
The pitched material uses the neighbouring A-flat, D-flat and E-flat
colours of [Glass Orchard](../../assets/audio/music/ORIGINALS.md).

## Host

Add one [Soundings](../../scripts/frontier_soundings.gd) node to ShipSound
after it has a home. Its three fixed players use Effects. Only a single
observation or replay and the optional hand contact can sound together.
It reads radio, speech and alert priority and adjusts its own voices.
It never installs a bus, moves the listener or changes the mixer.

```gdscript
const Soundings = preload("res://scripts/frontier_soundings.gd")
var soundings := Soundings.new()
# At setup, once.
ship.sound.add_child(soundings)
# On one accepted start.
soundings.field(overlook.biome, shore.to_global(overlook.focus))
soundings.contact()  # Optional here, or at successful save.
# On cancel, departure, or closing the listening view.
soundings.stop()
# On explicit playback of a known entry.
soundings.replay(biome)
```

The host owns discovery, saving and cancellation. It only starts the sound
once. No calls are needed for lift, crest or settle. If an immediate retry
is possible on the finish frame, stop before any success contact so a late
mixer buffer cannot suppress the next take. Playback results are advisory.
A muted, missing or disabled sound cannot block an action or report success.
`playing()` and `current` describe the main take only.
Pause and focus loss hold playback. A profile change, mute or teardown
discards the voices. There are no queued completions.

## Rebuild and listen

From `experiences/ship-home`, point `OUT` to a scratch directory. The
reference tools are Python 3.12, NumPy 1.26.4, SciPy 1.11.4, SoundFile 0.12.1
and FFmpeg 6.1.1 with libvorbis. The scene seed and Ogg serial are stable per
name. Keep the same versions for byte comparisons.

```sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
python3 -B tools/soundings/render.py --out "$OUT/bank"
python3 -B tools/soundings/audit.py --root "$OUT/bank" --review "$OUT"
```

Omit `--out` to update the game files, or `--root` to check them. Append
individual biome names to render a subset. The audit measures the decoded
44.1 kHz files, timing, loudness, fourfold oversampled peaks, mono fold,
silence at the cuts, contact overlap and size. It writes `metrics.json`,
a cue sheet, `soundings.wav` in isolation and `field-mix.wav` with the
recorder, two original Atlas beds and Glass Orchard. This second reel is a
stress mix at full bus levels. The peak check also adds a Wayfarer alert at
the crest without attenuation. The alert is excluded from the listening reel.

Run the [native playback test](../../tests/frontier_soundings.gd) in an
imported, isolated project using a real-time Dummy driver. The test captures
the Effects bus and exercises native decoding, location, direction, pause,
radio and speech priority, cancellation, replay, mute and teardown.

```sh
godot --headless --audio-driver Dummy --path "$STAGED_SHIP" --script res://tests/frontier_soundings.gd
```
