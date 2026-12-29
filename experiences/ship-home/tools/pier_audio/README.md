# Pier freight · local campaign

Original Egregore sound design and procedural synthesis, 28 December 2026.
The code and [four stereo takes](../../assets/pier_audio/) use
[GPL-3.0-or-later](../../../../LICENSING.md). Each Vorbis stream carries
the licence and its own title. No recordings, samples, speech, music or
network services enter the render. The audit reads the existing freight
effect only as a level reference.

| Take | Gesture | Duration |
| --- | --- | ---: |
| `pier_waybill` | The pad stamps a stiff slip. Its corners catch on the desk rule. | 704 ms |
| `pier_lock` | Steel keeper, two loaded skids, a restraining dog settling into the panel. | 956 ms |
| `pier_rollers` | The keeper lets go. Seven rollers slow the case against a padded stop. | 1248 ms |
| `pier_retract` | A short movement back under the spring clip when the order closes without payment. | 448 ms |

Use one non-looping 32 kHz take per committed action. The ship's `cue`
interface needs each stem registered in `samples` from
`res://assets/pier_audio/<stem>.ogg`. The normal `CUES` path resolves to a
different folder. Use the existing Effects voices at −7 dB and pitch 1.
For immediate loading at a village play just the lock. Leave ordinary
trading on its existing freight sound.

## Offline reconstruction

Run from `experiences/ship-home` on Linux. The reference versions are CPython
3.12.3, libsndfile 1.2.2 and libVorbis 1.3.7. The audit also uses the installed
single-threaded FFTW 3 library. Python uses its standard library and ctypes.
The game needs only the imported Ogg files.

```sh
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1
nice -n 15 python3 -B tools/pier_audio/render.py --check
nice -n 15 python3 -B tools/pier_audio/audit.py
```

Omit `--check` to write the bank. Append stems to render a subset. Each take
has an independent seed and a stable stream serial. The encoder temporarily
uses an anonymous file inside the tool folder. The audit checks decoded
levels, 4× interpolated peaks, A-weighted energy, 10 and 150 ms sliding
maxima, channel balance, mono fold, edges, first contact, spectrum and size.
The sub, low, mid, high and treble columns measure energy below 55 Hz,
55–170 Hz, 170–6900 Hz, above 6 kHz and above 4 kHz. These ranges overlap.
