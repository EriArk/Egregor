# Paper Suns

Original composition, orchestration, instrument design and stereo mixes for
Egregore, 2026. Created with Codex in Python. Every sound in these four
recordings comes from the [instrument code](../../../tools/music/orchestra.py).
They contain no samples, soundfonts, borrowed performances or external
recordings. The [other track credits](../SOURCES.md) apply to the works
listed there. The score and production scripts use GPL-3.0-or-later.

| Recording | Where it enters | What to listen for |
| --- | --- | --- |
| [Paper Suns](paper_suns.ogg) | Cabin | A felt hammer strikes two strings. Cello takes the tune as the keys lift. |
| [Golden Wake](golden_wake.ogg) | Open flight and later in cruise | Horn and divided strings over a five-accent electronic pulse and low frame drum. |
| [Glass Orchard](glass_orchard.ogg) | Groves and wild terrain | Struck glass and flute trade phrases over slowly changing vowel sounds. |
| [Quay Lights](quay_lights.ogg) | Approach and port | A reed, harp and wooden bars turn the flight rhythm into two groups of six. |

The [score](../../../tools/music/suite.py) has 24 bars in 12/8 at 80 dotted
quarters per minute, followed by a 4.5-second decay. The opening A-flat,
D-flat and E-flat figure returns after a rise into C-flat major. The four
arrangements share the barlines and harmony. [Two players](../../../scripts/adaptive_score.gd)
can meet at the same position in different recordings. The outgoing player
releases on a barline. Combat can interrupt the exchange. *Outworld* retains
the first cruise slot. Lantern Station's *The Last Window* still has its own
piano roll and takes over the same Music channel during the recital.

## Rebuild and check

From the Ship Home project directory, use Python 3 with NumPy and SciPy,
FFmpeg with libvorbis, and SoundFile for checks. The reference render used
Python 3.12.3, NumPy 1.26.4, SciPy 1.11.4, FFmpeg 6.1.1 and SoundFile 0.12.1.
The renderer seeds each recording separately. Use `--only paper_suns` to
render a single piece. New codec or math library versions may change bytes.

```sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
python3 tools/music/render.py "$PC_SCRATCH/paper-suns"
python3 tools/music/check.py "$PC_SCRATCH/paper-suns"
python3 tools/music/check.py
```

The game ships stereo Vorbis at 44.1 kHz. The renderer targets −19.2 LUFS.
The check decodes the files, checks lengths and mono levels, then estimates
peak headroom for every pair before game volume controls.

In an imported, isolated Godot test project, run
[the transport checks](../../../tests/music_score.gd), [ship audio](../../../tests/ship_audio.gd)
and [the Lantern mix](../../../tests/lantern_mix.gd). To listen to a trip
through all four arrangements, cruise, combat and the cruise return, use
`--headless --script res://tests/music_score.gd -- --montage`. This writes
89 seconds from the Music bus to `user://music.f32le`. The test prints the
path and sample rate. For a 44.1 kHz capture, make a listening copy with

```sh
ffmpeg -f f32le -ar 44100 -ac 2 -i music.f32le -t 89 \
  -af 'volume=8.5dB,afade=t=in:st=0:d=0.35,afade=t=out:st=86:d=3' music-montage.wav
```
