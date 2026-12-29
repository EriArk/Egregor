# Cedar and Thread · Windows in Motion

27 December 2026 · Two original Egregore compositions and stereo recordings,
created with Codex. The recordings, score, instruments and production code
use **GPL-3.0-or-later**. Every sound is generated locally from the
[notes](../../../tools/music/frontier.py), [instrument models](../../../tools/music/frontier_voices.py)
and the game's [Paper Suns orchestra](../../../tools/music/orchestra.py).
No external samples, performances, soundfonts or music services are used.

## Listening guide

| Recording | Programme | First pass | Second pass |
| --- | --- | --- | --- |
| [Cedar and Thread](cedar_and_thread.ogg) | `craft` · island workshops | A nylon-string guitar falls by two steps and a fourth. The viola answers from below, then takes the lead. | The bow stretches the first phrase under high guitar harmonics. The thumb plays two against three. The instruments trade the homecoming phrase. |
| [Windows in Motion](windows_in_motion.ogg) | `line` · passenger service and exchange | A flugelhorn climbs in two strides. Short cello bows give the carriage a pulse, with a quiet wire brush at the turns. | The upright bass inherits the opening intervals. The high strings carry the long arch against the horn, then recede at the last window. |

Both arrangements follow the [original chart](../../../tools/music/suite.py).
Four dotted quarters at 80 bpm make a three-second bar of 12/8. Each pass
lasts 24 bars, including the borrowed C-flat chord at bar 15. The opening
fourth of [Paper Suns](ORIGINALS.md) returns on the last eight bars. The
two passes meet at 72 seconds and wrap after 144 seconds. Notes, room
reflections, filtering and gain changes continue across the seam. Both
files are stereo Vorbis at 44.1 kHz with short pages for seeking.

The render targets −22.4 LUFS in the workshop and −21.6 LUFS on the
line. The lower level in the workshop leaves the short, quiet tool
attacks audible. The carriage has more room for the strings. Both use
the suite’s usual playback gain. No limiter or instrument synthesis
runs in the game.

[AdaptiveScore](../../../scripts/adaptive_score.gd) shares one position
between two players. The incoming arrangement joins at the current chord.
The shorter visits need 0.2 seconds of presence and at least one dotted
quarter to complete a suite exchange. A later visit from the original
suite can enter the other variation. Muting or combat preserves the
actual playhead, including the last five seconds before a wrap. The
four original recordings keep their natural endings and catalogue
rests. Only the Music channel carries these pieces. Workshop machinery
and the hand at the counter retain their own positions and channels.

## Reproduction

Run in the Ship Home directory with Python 3, NumPy, SciPy, SoundFile
and FFmpeg with libvorbis. The [renderer](../../../tools/music/frontier_render.py)
uses separate seeds for the two performances. Use `--only cedar_and_thread`
or `--only windows_in_motion` for one piece. The recordings here use
Python 3.12.3, NumPy 1.26.4, SciPy 1.11.4, SoundFile 0.12.1 and FFmpeg
6.1.1. Codec and math library versions can change the bytes.

```sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
python3 tools/music/frontier_render.py "$PC_SCRATCH/frontier-music"
python3 tools/music/frontier_check.py "$PC_SCRATCH/frontier-music"
python3 tools/music/frontier_check.py
```

Use an imported test copy of the project and isolated user data. The
[transport test](../../../tests/frontier_suite.gd) uses real playback
time, including a delayed frame across a wrap. The [listening route](../../../tests/frontier_suite_rooms.gd)
runs through the twelve rooms at the normal mixer settings with actual
moving tool and desk sources. The route simulates the handoff without
making a transaction. Both tests accept `--save` after the argument
separator. The optional files are stereo float32 little-endian under
`user://`, named with the actual sample rate.

```sh
godot --headless --rendering-method gl_compatibility --audio-driver Dummy \
  --path "$STAGE" --script res://tests/frontier_suite.gd -- --save
godot --headless --rendering-method gl_compatibility --audio-driver Dummy \
  --path "$STAGE" --script res://tests/frontier_suite_rooms.gd -- --save
python3 tools/music/frontier_check.py --captures "$XDG_DATA_HOME/octofox-ship-home"
```

The [file checks](../../../tools/music/frontier_check.py) measure loudness,
true peaks, mono compatibility, the level and waveform across both loop
joins, and headroom for all fifteen possible suite pairs. With captures
they also locate the end and beginning of each recording independently
in the engine output. Run `tests/music_score.gd`, `tests/ship_audio.gd`
and `tests/lantern_mix.gd` for the original programmes and recital.
