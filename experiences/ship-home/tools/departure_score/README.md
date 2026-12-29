# Leaves in Orbit · A Shared Horizon

Two original Egregore compositions and stereo recordings, 27 December 2026,
created with Codex. The music, recordings, instrument models, score, tests
and production code use **GPL-3.0-or-later**. Every note and reflection is
rendered locally from this source and the game's existing
[Paper Suns orchestra](../music/orchestra.py) and
[Frontier strings](../music/frontier_voices.py). There are no external
performances, samples, soundfonts, audio services or live synthesizers.

## Listening guide

[Leaves in Orbit](../../assets/audio/music/leaves_in_orbit.ogg) plays in
the station garden (`glasshouse`). An alto flute pauses on A-flat and F,
then jumps a sixth to D-flat and brushes the key just below it. A concert
harp rolls the lower chord against the flute's compound metre. The English
horn answers in the space between breaths. At 0:36 the upper strings open
out over the low desk. At 0:48 the English horn remembers the rising
fourth of Paper Suns. Listen for the staggered sixths after 1:12 and the
solo cello taking them up the steps from 1:36. The high wind and the two
lower voices thin out to the harp pickup.

[A Shared Horizon](../../assets/audio/music/a_shared_horizon.ogg) accompanies
a flight with a settler (`settler`). A French horn stretches the flute's
sixth over a whole bar. The cello answers downwards. Low bows move in
half-bars, then in three groups of four quavers beneath the two horns.
Felt piano chords recede as the horns climb. Soft timpani rolls carry the
lift. A second journey begins close to the cello at 1:12 with the garden
flute on the far side. At 1:36 the strings take the horn line up an octave
and reach the high A-flat. The two solo voices share the return.

## Performance and mastering

[The two scores](movements.py) use the [same note reader](../music/frontier.py)
as Cedar and Thread and Windows in Motion. Each plays two variations of the
[24-bar chart](../music/suite.py), including its borrowed C-flat major seventh
in bar 15. A dotted quarter lasts 750 ms. A bar of 12/8 lasts three seconds.
The variations meet after 72 seconds and the cycle closes after 144 seconds
(6,350,400 stereo frames at 44.1 kHz). The common 68 ms lead-in leaves room
for the first attack. Slurs, breaths, finger placement and bow changes
vary within that pulse.

[The soloists](players.py) share a pitch trajectory between soft and
full spectra. Formants stay fixed as the fundamental moves. Air pressure
or bow speed opens the harmonics through each note. Slurs depend on
interval and instrument. Each player has independently timed pitch drift,
vibrato, noise and release. The timpani excite a damped head with two
alternating mallets. Each roll resolves in a last open stroke.

[The performance](perform.py) places the winds and harp between early
reflections from a glass roof. The second piece opens into the deeper
Paper Suns hall. Both use Frontier's circular convolution, low-frequency
mono fold, slow gain control and quiet cut within 3 ms of bar one.
The send, filter history, pickups and note releases wrap around the file.
A soft peak knee acts only above 0.43 amplitude. The respective targets
are −22.4 and −21.6 LUFS before deck gain, matching the workshop and tram.
Short 125 ms Vorbis pages support mid-phrase entry. The game uses the two
existing Music decks. All of this instrument and room processing runs
offline.

## Reproduction

Run in the Ship Home directory with a scratch location outside the checkout.
The reference versions are Python 3.12.3, NumPy 1.26.4, SciPy 1.11.4,
SoundFile 0.12.1 and FFmpeg 6.1.1 with libvorbis. The two random seeds
are independent. Math library and encoder versions can change the bytes.

```sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
python3 tools/departure_score/perform.py "$PC_SCRATCH/departure-music"
python3 tools/departure_score/audit.py "$PC_SCRATCH/departure-music"
python3 tools/departure_score/audit.py
```

Use `--only leaves_in_orbit` or `--only a_shared_horizon` to render
one movement. Keep the two tracked Ogg imports with looping enabled
at offset zero. Register both stems in the score's LOOPS and TITLE and
use the corresponding programme keys above for short visits.

[The audio audit](audit.py) checks the written bass against the source
chords, decoded length, mono fold, distinct variations, join slope and
loudness, true peaks and the combined byte budget. It checks both
variations of each recording against all 24 possible chart rotations
using decoded pitch-class energy. It measures mono interference in both
directions across every downbeat with the other circular recordings
and bounds equal-power peaks across the entire suite.

For [the playback checks](../../tests/frontier_departure_score.gd) use an
imported test copy with the new programmes registered, an isolated user
directory and the Dummy driver running in real time.

```sh
godot --headless --rendering-method gl_compatibility --audio-driver Dummy \
  --path "$STAGE" --script res://tests/frontier_departure_score.gd -- --save
python3 tools/departure_score/audit.py --captures "$XDG_DATA_HOME/octofox-ship-home"
```

The test exercises the two movements against each other and against
the six earlier arrangements, a reversal, pause, ducking, a threat,
near-seam mute, resumption and release. `--save` writes stereo float32
little-endian joins under `user://`. The audit locates the last and first
quarter-second independently in those captures to detect decoder gaps
or skipped samples. Use `--save --joins` at a second mix rate to repeat
just the import and wrap checks. Use `--montage` for a continuous 65 s
Music bus capture. The filename carries the sample rate.
