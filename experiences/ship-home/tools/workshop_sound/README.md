# Frontier workshop sound

27 December 2026 · Original sound design, performances and synthesis by the Egregore project.
The [63 rendered clips](../../assets/workshop_sound/), instruments, player and tests use
**GPL-3.0-or-later**. The only shared instrument is the project's
[Atlas pressure model](../acoustics/dsp.py). All material starts as equations,
filtered noise and seeded contacts. No samples, recordings, soundfonts, network
access or microphone input enter the bank.

## Listening guide

A workshop has one stereo interior. The hearth breathes through a clay flue,
the cistern carries water behind a wall, and the rafters absorb sound in hanging
fabric. Wind reaches all three through the boards. The little brass bell at the
desk is caught under the hand on a confirmed commission. Its short spring
response gives way to the particular trade.

| Craft | Interior | Work around the counter | At the desk, then on confirmation |
| --- | --- | --- | --- |
| mine | Hearth | Iron on elm, bellows, toothed file | Slide the billet, punch a mark and quench |
| council | Rafters | Brass orrery, rolled chart, quill strokes | Offer the page, stamp and lift the seal |
| nursery | Cistern | Seeds in a fluted scoop, sprayer, pruning | Shake a packet, seat and fill a pot |
| research | Cistern | Index the specimen rack, transfer liquid, stir a vial | Draw a sample, press the stopper home |
| exchange | Rafters | Pinion, washer drawer, driver | Roll a part, mesh the teeth and lock the shaft |
| fishery | Hearth | Wet board, hanging hooks, smoker lid | Draw the board near, hang the load |
| range | Rafters | Treadle, carding brushes, shears | Gather fleece, cut and fold the bundle |
| lodge | Rafters | Lantern and canvas, waxed thread, rivets | Unroll canvas, draw a strap through brass |
| homes | Hearth | Kneading, oven peel, flour sieve | Draw a scoop, break crust over paper |
| loom | Rafters | Shuttle, cloth roller, swept warp | Draw out thread, beat the pick into place |
| glass | Hearth | Grinding stone, suspended glass, breath and damp chamois | Wipe the glass, fit the collar and let go |
| coolant | Cistern | Compressor, slush in pipes, frost cracks | Open a lever, vent and lock a coupling |

[Materials](materials.py) models short-lived modes, contact pressure, hand
velocity, uneven tooth spacing in time, droplet cavities and close reflections.
[Performances](performances.py) times the five gestures of each trade. Mono
sources carry a dry foreground and a short timber response. Spatial orientation,
listener selection and distance filtering stay with Godot. Only the diffuse
room loops. Its two channels share the low modes.

## Host

[WorkshopSound](../../scripts/districts/workshop_sound.gd) lives entirely under
the built room. Call `enter(v, shop)` after placing the walker, `desk(shop)` on
a new interaction and `desk(shop, true)` once on committed success alongside
`shop.react()`. Call `leave(shop)` before removing the room on every return path.
The island mixer can call `interior(wanted)` instead of mixing the outdoor
climate and hoist while the workshop is occupied. Let ShipSound fade the beds
and use hard footsteps there.

On entry, the moving machine and sample are located by their room node names
`Drive<Trade>` and `Sample<Trade>`. The work phrase travels with the mechanism.
The forge waits for the actual downstroke, the loom for the shuttle to turn,
and the scope for an index advance. Other phrases follow the worker and the tray.
The confirmation starts at the bell, then follows the sample during the handoff.
Rooms without these fittings still position the sound between worker and desk.

Three players with one voice each cover the entire visit. Ambience carries the
room and the worker. Effects carries the desk. A local non-repeating sequence
leaves gaps between tasks and steps aside during the exchange. It does not
advance jobs, own a timer, use world random state, move the listener, change
settings or write to a bus. Speech, radio and alerts lower the local gain.
Pause, focus loss and transitions hold playback. Muting releases the affected
streams. New profiles and teardown discard the room's entire performance.

On approach, the room requests one Vorbis resource at a time on Godot’s
loader. It keeps just that interior and five short takes ready, dropping
the affected group on mute or loss of range. No callback or worker ever
plays a sound. A desk event that precedes loading resolves only the needed
gesture immediately. Early teardown collects the single outstanding request.
The three active sources take at most 423,997 bytes of compressed clips.
Even pairing the largest set of five gestures with the largest interior
bounds the total prepared audio at 481,889 bytes before engine overhead.

## Rebuild and check

From `experiences/ship-home`, use Python 3.12.3, NumPy 1.26.4, SciPy 1.11.4,
SoundFile 0.12.1 and FFmpeg 6.1.1 with libvorbis for byte comparisons. The
renderer uses a stable seed and stream serial per name. Keep the three
`.ogg.import` room loop flags when restaging. Set `QA` to a scratch directory
and `STAGED_SHIP` to the imported test project. No editor run is needed in Git.

```sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
python3 -B tools/workshop_sound/render.py --out "$QA/bank"
python3 -B tools/workshop_sound/audit.py --root "$QA/bank" --review "$QA"
```

Omit `--out` to regenerate the game bank or `--root` to audit the shipped clips.
Append names such as `hearth mine_work mine_order` to render a subset. The audit
checks decoded levels, fourfold oversampled peaks, mono fold, portable frequency
range, joins, onset, tail, and compressed size. Active clip bytes exclude Godot
objects, mixer buffers and decoder state.

Run the [native checks](../../tests/frontier_workshop_sound.gd) in real time
on the Dummy driver. The [listening route](../../tests/frontier_workshop_sound_route.gd)
records the Master bus for 6.25 seconds per trade in table order. It approaches
the desk, opens at 2.53 s, confirms at 3.71 s and leaves at 5.91 s. Append
`--inside` after `--` to use all twelve surveyed workshops in an integrated
project. The default fixture has room anchors, a moving listener and a worker.
The optional scored test adds the existing island music and wind at their
game gains only during QA.

```sh
"$GODOT" --headless --rendering-method gl_compatibility --audio-driver Dummy --path "$STAGED_SHIP" --script res://tests/frontier_workshop_sound.gd
"$GODOT" --headless --rendering-method gl_compatibility --audio-driver Dummy --path "$STAGED_SHIP" --script res://tests/frontier_workshop_sound_route.gd -- --save
"$GODOT" --headless --rendering-method gl_compatibility --audio-driver Dummy --path "$STAGED_SHIP" --script res://tests/frontier_workshop_sound_route.gd -- --save --score
python3 -B tools/workshop_sound/audit.py --review "$QA" --capture "$ROOM_CAPTURE" --capture "$SCORE_CAPTURE"
```

Use the two printed `.f32` paths for the last command. It writes metrics,
cue sheets and small stereo Vorbis listening copies to the review directory.
One fixed gain trim applies to each reel. Playback has no dependency on these files.
