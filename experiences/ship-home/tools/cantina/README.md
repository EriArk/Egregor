# A Cup Kept Warm

An original chamber piece and kitchen sound library for the gathering room.
All parts, instruments and pressure signals are made here. The only musical
inputs from elsewhere are the project's own Paper Suns chord voicings,
quaver length and note spelling in `tools/music`. No samples, speech
recordings, MIDI files or runtime synthesizer. GPL-3.0-or-later.

## What to follow

Listen for F, A♭, E♭, D♭ hanging above the thumb in the first bar.
A clay vessel flute inhales between groups of notes and slides into a
closed hole. In other houses a felt hammer anticipates the same gesture
with a lower D♭ and adds short answers. A dry tap on the lower bout and
the motion of the fretting hand mark the inner beats. Each line gives up
some time at the end of an eight-bar section.

Supper adds an independent part. Bowed gut and a closed-lip hum trade
the same register, then give the tune back. Follow the borrowed C♭ at
bar 15 and the low echo of the opening call at bar 17. All four written
parts have 24 bars in 12/8, 80 dotted quarters per minute. The shared pulse
stays fixed while the fingers push and pull individual eighths.

In the kitchen the same hand draws the iron wheel out and back. Watch
the steam change from an infrequent lid tick to a narrow pressurised jet.
The tea pour uses rising air-pocket resonances. The cups have paired,
unequal modes and a liquid tail. Wood takes the weight of the chairs before
cloth settles. An empty room can have the cook folding cloth or setting
out a spoon. The answering sounds belong to occupied seats.

## Runtime

Add `scripts/cantina/room.gd` under the local room origin, call
`build(ship, spec)` once and `tick(dt, eye_global, state)` throughout the
visit. The listener is the existing ShipSound listener. The lit room uses
the normal three audio sliders and Master. Keep ShipSound running.

* `touch(key)` takes one accepted physical event. Keys are `door`, `fruit`,
  `leaves`, `berry`, `turn`, `simmer`, `bell`, `serve`, `toast` and `settle`.
  Pass the current guest count before the chair settles.
* `leave(seconds)` releases the faders through a normal curtain. The
  default is .45 s. `hush()` stops immediately. `drop()` releases the
  clips and mixer reference before removal.
* The musical pair enters on the current suite clock. The third part
  joins only when the meal and guests are both present. The existing
  decks keep their transport and bookmarks. A cold start can miss a
  mix block. The room checks the first mixed position while silent for
  up to .54 s. It can retry the local seek twice, then separates the
  fades if the clocks still disagree by over 35 ms. A late fader gives
  the decks back their current level on exit, pause or a warning.
* Eleven mono 3D players at most. Up to three musicians, three room
  beds, one intermittent room gesture, the moving spoon and three hands.
  One melody and one street recording per household. No process when
  hushed. No shared RNG or audio bus effects.

## Reproduction

Use Python 3 with NumPy, SciPy, SoundFile and FFmpeg with libvorbis. Keep
BLAS and OpenMP at one thread. Run from a Ship Home checkout with a
separate output directory. The baker prints decoded sizes, peaks,
seam differences and a digest. Pass take names after the directory
to render only selected voices.

```sh
python3 -B tools/cantina/bake.py --out "$BANK"
python3 -B tools/cantina/review.py
```

The review command checks the bank under `assets/audio/cantina`, including
the shipped import settings. For a fresh local bank, place it at that path
in an isolated Godot project and import once. Keep the original sidecars
when available. For new ones run
`python3 -B tools/cantina/bake.py --out "$STAGE/assets/audio/cantina" --imports`
between two imports. This preserves resource IDs and enables precisely
nine loops. Pass `--audio "$STAGE/assets/audio/cantina" --staged "$STAGE"`
to review the staged bank and measure its imported size.

Run the scene fixture with Godot 4.7.2 in the isolated copy. It uses
the real bus layout, adaptive score, two suite tracks and a native
listener on a raised and rotated room. It requires no save or device.
The test harness alone enables audio under Dummy.

```sh
export CANTINA_QA
for mode in test record record_felt
do
    "$GODOT" --headless --audio-driver Dummy --rendering-method gl_compatibility \
        --path "$STAGE" --script res://tests/frontier_cantina.gd -- "$mode"
done
python3 -B tools/cantina/review.py --qa "$CANTINA_QA" --staged "$STAGE"
```

Set CANTINA_QA to an existing scratch directory. The two visits use actual
audio frames as the clock. The four synchronized stereo taps are float32.
The Music, Ambience and Effects taps precede their sliders. Master includes
the production faders and ceiling. The review writes the measured visits,
a kitchen-only mix and `cantina.ogg` joining the two native visits with
short end fades. The separate `recital.ogg` is a listening arrangement
that switches households every eight bars. Only the individual mono takes
ship in the game.

For a runtime-only revision with the same bank, pass `--captures-only`
and `--qa` to the review script. This skips the offline score and bank
checks and rebuilds the native listening copies from the captured buses.
