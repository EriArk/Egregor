# When the Shutters Rise

First Shift · three counter songs in a vaulted room. GPL-3.0-or-later.

Follow the F–A♭–D♭ pickup as the cartographer sets a line of ink. Behind
the tune, the baker's thumb walks between the low strings. The botanist
answers across the room, then takes the opening phrase in bar 17. Listen
for the little steel tongues under the rests, a borrowed C♭ in the second
verse, and the bass coming up an octave before the room takes a breath.

The loop has 24 bars of 12/8 at 80 dotted quarters a minute, exactly 72 s.
The chord chart, pulse and spelling come from Ship Home's own suite.
Each melody, accompaniment, articulation, resonance and recording is
original. The code shares filter and excitation functions with Cantina.
No existing audio, voice data, instrument library or external score goes
into the bake. The game only streams the resulting mono Vorbis parts.

* Bakery plays a thumbed gut bass with parlour guitar or free reeds. Water
  towns and miners carry bellows. The inner beats are tapped on a skin.
* Chart plays a bowed fiddle or paired strings with leather hammers in
  stone, glass and research houses.
* Garden plays a vessel flute by day. At evening entry a low wordless
  vowel part takes its place. Fen and autumn islands turn earlier.

The visitor hears a change in balance when moving between counters.
Gains also follow light, work, focus, readiness and dialogue. The three
players stay on the same clock and at concert pitch throughout a visit.
Actual work has its own time. Two palms land a quarter second apart on
damp dough, the pen lifts before the wax takes the die, the leaves open
under a dripping bell. Air outdoors enters through a transom beside the
sun clock. Beds use different lengths and start offsets. The short returns
from the beams and stone are printed into the takes during authoring.

## Room contract

Add one `res://scripts/guildsong/hall.gd` Node3D to the occupied gallery
at its local origin. Call `build(spec)` in the tree. Pass `ship`, island
`key`, `seed`, `biome`, `style`, `layout`, `craft`, and `day` (brightness
from 0 to 1). Keep the existing ShipSound listener, buses, transport and
AdaptiveScore ticking. Only this room should own the late handoff.

Call `tick(dt, eye_global, state)` when revealed and throughout the visit.
Use seconds and a world-space eye point. Supply `day`, `focus` (−1 or a
counter index), `talking` and three vectors ordered baker, cartographer,
botanist. Pass `phases` as PackedInt32Array, `staffed` as PackedByteArray
and `work` as PackedFloat32Array. Only a staffed phase 3 with advancing
work (0–1 over four seconds) drives tools. A clock jump, pause or joining
mid-stroke never plays a backlog. The room reads these values without
mutating gameplay or saving a second clock.

Use `touch("open")` at entry and `touch(action, slot)` after each actual
event. Actions are `inquiry`, `consent`, `decline`, `supply`, `start`,
`ready`, `receive` and `depart`. The four object cues use the
local objects, including the supply, tool, product and package for each
counter. `touch("close")` begins the door and a .45 s release. Use
`leave(seconds)` to match the exit curtain. Allow that interval before
hiding the room. `hush()` stops immediately and permits resumption while
visiting. `drop()` returns the dry host levels, releases the bank and
detaches the mixer before freeing the room.

| Lane | 3D players | Use |
| --- | ---: | --- |
| Music | 3 | One part at each counter |
| Ambience | 5 | Vault, transom and three drives |
| Effects | 8 | A hand and tool per counter and two physical events |

Resources open on demand. The bounded pool is allocated once. A silent
or hidden gallery runs no local process. No global bus effect, mixer
setting, random seed, update to a deck bookmark, UI or control is added.
The shared Cantina handoff checks clock alignment before fading in.
An unrelated score or a lost clock gets separate fades. A dry deck can
end or change underneath. Exit checks its position again.

## Reproduce in a disposable project

Run offline from Ship Home with Python 3, NumPy, SciPy, SoundFile and
FFmpeg with libvorbis. Keep numerical libraries at one worker. Use a
private Godot 4.7.2 project and isolated user directories. Set `STAGE`
to that project and `GUILDSONG_QA` to a separate scratch folder with a
`shots` subdirectory. The fixture needs the project bus layout, both
Guildsong scripts and tests, `scripts/cantina/handoff.gd`,
`scripts/adaptive_score.gd`, and the original suite entries
`cedar_and_thread`, `glass_orchard` and `quay_lights`. Preserve relative
paths and import the assets in that copy.

```sh
BANK="$STAGE/assets/frontier/guildsong"
python3 -B tools/guildsong/bake.py --out "$BANK"
```

Copy shipped sidecars for the 62 takes. For a fresh bank with new IDs,
run `python3 -B tools/guildsong/bake.py --out "$BANK" --only imports`
between two imports to set the 14 loops. Supply individual take names
after `--out "$BANK"` for a smaller rebake. Direct the second bake to a
different scratch directory to compare bytes.

```sh
python3 -B tools/guildsong/measure.py --bank "$BANK" --staged "$STAGE" --out "$GUILDSONG_QA"
export GUILDSONG_QA
for mode in test morning evening
do
    "$GODOT" --headless --rendering-method gl_compatibility --audio-driver Dummy \
        --path "$STAGE" --script res://tests/frontier_guildsong.gd -- "$mode"
done
python3 -B tools/guildsong/measure.py --recordings --out "$GUILDSONG_QA"
```

The test harness enables a synthetic ship under Dummy. Native audio frames
drive the two timed visits. Four synchronous float32 stereo taps record
Master after the ceiling and Music, Ambience and Effects before their
faders. `first-shift.ogg` joins the two master captures with short end
fades, `work.ogg` isolates the room and tools from the morning walk,
and `when-the-shutters-rise.ogg` is a studio arrangement of the six
parts. The latter changes desks every eight bars for comparison.

The optional GL diagnostic uses the same sound rig. It draws the sources
and listener on the shared plan and a 240 ms native stereo trace. This
is a QA diagram only. Run under an isolated display.

```sh
"$GODOT" --rendering-method gl_compatibility --audio-driver Dummy --resolution 960x540 \
    --path "$STAGE" --script res://tests/frontier_guildsong_gl.gd
```
