# Voices at the quay

Original Egregore sound design and performance code, 27 December 2026,
created with Codex. The [bank](../../assets/audio/quay_speech/quay.wav),
models, scripts and checks use **GPL-3.0-or-later** under the
[project licence](../../../../LICENSING.md). Every sound in the bank starts
from authored pitch curves, air and a moving vocal tract. No speech
recordings, third-party samples, voice models or online services are used.
The listening fixture also plays the game's own
[Cedar and Thread](../../assets/audio/music/FRONTIER.md).

## What to listen for

Seven gestures per voice give a rounded opening, short soft consonant,
tongue flutter, two-part chuckle, closing hum, lifted tip and rising question.
Each character's rhythm, register and favoured attacks follow the same stable
key as their costume. Specialists keep their trade's vocal colour across
the station, boat, village and counter. Other residents draw from all six.

| Manifest role | Voice | Motion |
| --- | --- | --- |
| 0 · Botanist | Airy and forward | Rounded opening that narrows to a small smile |
| 1 · Fitter | Low and grainy | Pulsed lip and tongue, then a compact close |
| 2 · Cartographer | Reedy middle | Longer curls between open and pursed lips |
| 3 · Baker | Warm and full | Broad vowels and a soft second pulse of laughter |
| 4 · Courier | High and light | Fast tongue releases, shorter breaths |
| 5 · Astronomer | Soft and nasal | Floating start and the longest space between sounds |

## Panel contract

One [Murmur](../../scripts/quay_speech/murmur.gd) node belongs to the active
dialogue. The host supplies plain, localized body text and the identity
used to dress the actor. Keep choices, price, nameplate, hints and journal
entries outside the spoken body. For staff omit the role and use the stable
counter key. On a new ship or account bind again.

```gdscript
var murmur := preload("res://scripts/quay_speech/murmur.gd").new()

# On mounting
add_child(murmur)
murmur.bind(ship)

# At page entry
murmur.start(Manifest.identity(id), body, "warm", Manifest.role(book, id))

# After changing the label's cumulative visible character count
murmur.tick(dt, visible_count)

# On reveal-all, skip, replacement, close, language switch or departure
murmur.stop()
```

Call `tick(dt)` alone for an immediately visible line. In manual mode the
count and the body must use the same Unicode codepoints. Each attack
requires a newly revealed letter. A frozen count never accumulates sounds.
A backward jump, an advance over eight codepoints, a change from manual
to automatic or a frame over 400 ms cancels the reply. The opening takes
at most three attacks within 1.35 s of the first. A redraw of the current
page is silent. After `stop()` a deliberate reread can answer again, subject
to a 350 ms repeat guard from the previous start.

[Phrase](../../scripts/quay_speech/phrase.gd) accepts neutral, warm, curious,
pleased, worried and quiet. It considers only the first 320 codepoints.
Unicode letters include Cyrillic, Latin, kana and Han. Combining marks,
digits, CC amounts, punctuation, symbols and whitespace make no attacks.
Balanced directions in square brackets, braces, angle brackets, parentheses
or paired asterisks are silent. A comma, sentence ending or literal
`[pause]` can leave space. For marked-up labels pass the plain displayed
text after stripping formatting. The optional `syllable(strength, seconds)`
and `rest(seconds)` signals are presentation hints. Gameplay and accessibility
must work with no playback or callbacks.

The existing Effects and Game volume sliders own the single player. Set
`level` in 0–1 for a further local trim, or `blocked` for another priority
source such as a requested reading. Zero or blocking cancels immediately.
Start, focus loss, transit, a closing ship, alert, radio, pending landing
calls, journal playback, the host's voice duck and companion speech
interrupt the line. The panel advances the
phrase. A guard during an active page handles cancellation between ticks.
If desired, include `speaking()` directly in the score's quiet condition.
Leave the host's priority duck to alerts and real voices. The kit writes
no buses, listeners, settings, saves, game state or global random state.

## Production and checks

[perform.py](perform.py) shapes a faster closing than opening glottal pulse
with pitch drift, cycle variation, turbulent air and changing pressure.
The lips and tongue move the oral resonances. A separate nasal branch
replaces part of that energy during a hum. A soft knee, a brief reflection
and quiet ends let the voices sit close without a persistent room tail.
Render at 48 kHz, then downsample to 24 kHz. One mono PCM16 WAV carries
42 contiguous takes. The offsets in Phrase refer to integral milliseconds.
Keep the tracked WAV import with compression, trimming, normalization and
looping off. Only one bounded slice plays at a time, with a −9 dB nominal
trim and small playback-rate changes. The first eligible syllable loads the
bank and the end of the page releases it.

Run from the Ship Home directory with Python 3, NumPy, SciPy and SoundFile.
Use FFmpeg with libvorbis for optional listening copies. Render outside the
checkout. The bank audit can also be run without arguments on the game file.

```sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
python3 tools/quay_speech/perform.py "$PC_SCRATCH/quay"
python3 tools/quay_speech/audit.py "$PC_SCRATCH/quay/quay.wav"
```

Use an imported Godot 4.7.2 test copy and isolated user data. The checks
use the real audio clock. The listening fixture writes stereo float32 taps
under `user://` at the actual driver rate. Its last section uses the original
two-deck player and the default volume settings. The three listening copies
retain Master gain, with a one-second end fade on the music excerpt.

```sh
godot --headless --rendering-method gl_compatibility --audio-driver Dummy \
  --path "$STAGE" --script res://tools/quay_speech/check.gd
godot --headless --rendering-method gl_compatibility --audio-driver Dummy \
  --path "$STAGE" --script res://tools/quay_speech/reel.gd
python3 tools/quay_speech/audit.py --captures "$XDG_DATA_HOME/octofox-ship-home" \
  --copies "$PC_SCRATCH/quay"
```
