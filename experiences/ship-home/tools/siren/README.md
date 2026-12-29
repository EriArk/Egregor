# The Last Span

Original Skyharbour music and mechanical sound for Egregore. GPL-3.0-or-later.
The source is the performance. There are no recorded samples, external tracks,
impulse responses or soundfonts in the bank.

## Listen for the answering figure

The first switch throws one tooth, the middle two and the last three.
D-flat rises to A-flat, then falls to F. A softer answer comes through the
pane from the corresponding ferry pad. The same contour opens the tune and
returns, stretched across two bronze bars, at the end of a successful shift.

* The low desk bows through the pauses. Its high stopped string often moves
  against the bass. Hear the C-flat chord under the summit in bar 15.
* In **Cinder** a player draws breath between groups of slurred flugelhorn
  notes, over the paired strokes of the cylinders. **Prism** passes the line
  to two singing glass discs. Alternating leaves of the iris scrape shut
  behind them. In **Sounding** the melody drops an octave, with the keywork
  of a bass clarinet and the detail of coolant bleeding through a valve.
* A wire course and shallow drum play against each other in twos and threes.
  Their place moves along the window with the approach. Calling a hold lets
  them rest while the low strings continue. As the screw takes the load,
  leave room for leather, pressure equalisation and finally the rising hatch.
* The jobs in the background come from the station's commercial gallery.
  A freight shift turns a winch, a garden pumps water, and a navigation
  desk winds an embossed strip of paper.

The only shared musical inputs are concert pitch, 12/8 metre and the 24
chords from `tools/music/{orchestra,suite}.py`. `watchsong.py` writes the new
notes and rhythm. `players.py` models the instruments. `foundry.py` makes
rolling, striking, pressure and air sounds. `workbench.py` supplies resonators,
short early reflections and a diffuse room tail. It wraps overhanging
performances and reflections onto the same 72-second clock before encoding.
The mono bank uses 32 kHz. Only the low bearing, drive and screw feeds
are band-limited and resampled to 12 kHz for the receiver.

## Gallery integration

Attach `res://scripts/siren/watch.gd` as a child with identity transform
under the lookout. Call `build(spec)` in tree with `spec.ship` set to the
active home. Supply `key`, `family`, `hand`, `work`, `gallery`, `biome` and `seed`
from the station. The script uses the existing ShipSound listener and
settings. Keep ShipSound and AdaptiveScore running. Suppress competing
exterior beds in the gallery.

Feed `tick(dt, eye_global, state)` at reveal and each active frame. Both
`state.ferry` and `state.dock` are global Vector3 centres. The other fields are
`stage`, `clock`, `run`, `thrust`, `lock`, `door`, `hold`, `selected`, `lamps` (Vector3),
`pulse` and optionally `talking` (bool). During manual standby send the frozen
pose and clock with hold true. Game pause and focus loss silence the players.

| Call to `touch(action, lane)` | Cue |
| --- | --- |
| open, chart, begin | Lift, chart spool, starter |
| select, light | Pass lane 0, 1 or 2 for port, upper or starboard. A correct light schedules the corresponding pickup after 204 ms plus 1.1 ms/m |
| hold, release | Short reverse movement of the lever, then the return |
| clamp, moor | Start the screw, then take the weight at full lock |
| unseal, welcome | Release pressure, then play the final figure on the current chord |
| close | Lift and start the exit fade |

The guest does not trigger shoe or ramp hits. The measured lock engages
port at .76, starboard at .80 and upper at .84. The door motion itself
drives the sealed hinge, with catches at .995 opening and .005 returning.
Pass `leave(seconds)` to match the curtain, default .45. Use `hush()` for
immediate interruption and `drop()` before freeing.

The sealed window is a receiver. Project the ear-to-source segment through
the actual glass bounds and change the level and treble for the surrounding
solid frame. A single pickup moves from aft drive to the bow brakes. The
speaker pool has three Music parts, four Ambience slots and six Effects
slots including two hands and three pads. Only requested streams load.
Music rides the current suite deck modulo 72 s. Correct cold decoder
latency only while silent. Local players never alter the transport, bus
settings, playlist, bookmarks or game state. The desk temporarily trims the
two playing decks after ShipSound and returns their gains on exit. A change
to an unrelated track uses separate fades.

## Reproduce

From the Ship Home directory use Python 3 with NumPy, SciPy, SoundFile,
FFmpeg/libvorbis and the same Godot 4.7.2 build as the game. Use one thread,
an isolated staged project with the SDK and bus layout, and scratch XDG
directories. Let `STAGE` name that copy, `SIREN_QA` a fresh private directory,
and `GODOT` the native executable. Run offline. Keep the checked-in import
files with their resources to retain the UIDs.

```sh
export OMP_NUM_THREADS=1 OPENBLAS_NUM_THREADS=1 MKL_NUM_THREADS=1
export SIREN_QA STAGE GODOT
bank="$STAGE/assets/frontier/siren"
python3 -B tools/siren/bake.py --out "$bank"
python3 -B tools/siren/bake.py --out "$bank" --only imports
"$GODOT" --headless --rendering-method gl_compatibility --audio-driver Dummy \
  --single-threaded-scene --path "$STAGE" --import
python3 -B tools/siren/audit.py --assets "$bank" --staged "$STAGE" --qa "$SIREN_QA"
for mode in test cinder prism sounding
do
  "$GODOT" --headless --rendering-method gl_compatibility --audio-driver Dummy \
    --single-threaded-scene --path "$STAGE" --script res://tests/frontier_siren.gd -- "$mode"
done
python3 -B tools/siren/audit.py --qa "$SIREN_QA" --captures-only
```

For a partial bake pass take names after the output folder. For a new bank
without sidecars, import once in staging before setting the loop flags.
`audit.py` checks IDs, sample counts, seams and the phase of decoded bar
chroma against every rotation of the chart. `the-last-span.ogg` is a studio
reduction with a change of lead every eight bars.

The fixture uses the real Atlas plans, Crown work, game bus layout and
AdaptiveScore. It supplies a local mixer context and scripted visit in the
agreed gallery frame. Only the fixture enables playback on Dummy. It captures
the Master plus the three bus taps at the native mix rate. `skyharbour.ogg`
joins three unnormalised Master visits with short edge fades. Existing suite
recordings appear only for those handovers. `machinery.ogg` isolates the first
visit's two mechanical buses. The three reports include fader residual,
fourfold oversampled peaks and left/right measurements. These checks cover
an isolated sound scene. Whole-game and handheld listening remain separate.

To test the receiving glass separately, run the same staged command with
`--script res://tests/frontier_siren_pane.gd` followed by
`python3 -B tools/siren/window.py "$SIREN_QA"`. This repeats the same pressure
release at the same distance and pitch, changing the ear position to pass
the second ray through the opaque frame. `pane.ogg` and the three measured
frequency bands expose both geometric loss and treble attenuation.
