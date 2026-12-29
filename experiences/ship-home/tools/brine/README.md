# Brine

Original sound design for Egregore, 27 December 2026. Made with Codex.
The [33 mono Vorbis sources](../../assets/audio/brine/), this renderer,
[spatial instrument](../../scripts/brine/) and [listening fixture](../../tests/frontier_brine.gd)
are **GPL-3.0-or-later** under the [project licence](../../../../LICENSING.md).
All of the new audio starts from seeded noise, equations and hand-scored
timing. No samples, voices, recordings, generative services or soundfonts.

## Along the water

One low pulse is the sound of water sealing an opening in rock. Water in
front of the opening still moves as the air behind it springs back. The
second, smaller stroke and the upper modes make this audible on small
speakers. Rock, weed, gravel and spray have different decay times.

| Habitat | Swell and breathing space | Life in a feeding pocket |
| --- | --- | --- |
| Orchard | Broad, sheltered inlets | A lifted double drum and a reply |
| Autumn | Small fronts in pairs, shingle in the trough | Low rasp and two shorter strokes |
| Reed | Short, rapidly damped columns | A quick file of four fin pulses |
| Fen | Long rests, little foam | Slow contractions of a large sac |
| Prism | Small high vents with long reflections | A cuttle's thin returning jet |
| Steppe | Two pushes inside a longer retreat | Two shell-backed breaths |
| Ember | Deep uneven cavities and coarse spray | Heavy siphon with a broken tail |

The seven `hollow_*` loops are 15–17.2 seconds each. A 910 ms constant
power overlap joins the margins before filtering with wrapped history.
A separate one-shot breaks against the bank facing the listener or catches
in a nearby floating clump. Wind towards shore strengthens the front.
Low tide leaves beads on the lip. Half tide drains a thread of water.
High water closes the siphon. Rain and daylight change which details
carry. Only the existing school simulation can trigger a dive.

## At arm's length

| Host event | What to listen for |
| --- | --- |
| `wade` | The film that follows a lifted heel. The footstep supplies the impact. |
| `observe` | A soft brush, opened meniscus and two beads. |
| `gather` | Loose grains shift, a shell rocks free and water falls off the hand. |
| `resonate` | The damp palm loads a stone lip. A reflected jet plays the underside. |
| `release` | A low displacement, then two smaller drops above the receding water. |

The free rock rings around E-flat 3, with slightly split octaves and
shorter inharmonic modes. During a [Paper Suns](../music/suite.py)
movement, a contact takes a tone shared by this bar and the next. The
24-bar table follows either half of a 144-second movement. It reads only
the current deck position at contact. With music off or outside that
family, the rock uses its local tuning. Its stream stays on Effects.

## Wiring

Mount one `res://scripts/brine/shore.gd` at identity, directly below the
island FieldLanding, after its littoral and shoals. Call `build(ship, field)`
in tree. All positions use metres in the field frame except the camera eye.

* Pass `tick(dt, eye_global, day, tide, feet)` after updating shoals. Daylight
  and high water are 1, night and low water are 0. Off surface, use
  `Vector3.INF` for feet. The existing listener has priority over camera
  distance in third person.
* `set_pools(points: PackedVector3Array)` replaces any extra water centres
  for hand sampling. Empty clears them. School calls stay at real colonies.
* Pass `touch(kind, point, amount)` once per accepted action. Typical
  strengths are .35 walking, .6 running, .95 landing and .7 for a hand.
  A positive outdoor tick with present feet precedes contacts.
* Skip ticks on pause. Use `hush()` when leaving the outside view and
  `drop()` before freeing the field. Ordinary menus, chat, focus loss and
  a profile change clear the voices even if the host stops sending time.
  Spoken choices retain the lowered shore mix and block new contacts.

Seven fixed 3D players share one existing listener. The pressure source,
breaker, runnel and animal are on Ambience. Wake, palm and rock have their
own Effects seats so a release can answer a ringing rock. A site loads
only audible takes. The 20 m search uses the existing triangle survey,
padded 16 m cells and nearby growth poses. No physics queries, dynamic
buses, extra transport, global RNG or persisted state. New voices give up
5 dB on deck, 13 dB for speech and 18 dB for warnings or danger.

## Reproduction

Use Python 3 with NumPy, SciPy, SoundFile and FFmpeg with libvorbis.
From a local game source directory, with single-threaded numerical libraries,
write to an empty scratch directory.

```sh
python3 -B tools/brine/render.py "$SCRATCH/brine"
python3 -B tools/brine/render.py assets/audio/brine --audit
```

A trailing list of take names limits the job. [strand.py](strand.py)
borrows only the project clock, filters, interpolation and elementary
signal utilities from [yard.py](../hawsers/yard.py). [instrument.py](instrument.py)
performs the short events. [render.py](render.py) encodes mono 32 kHz
Vorbis at quality 5.8 and checks the decoded rate, shape, dynamics,
fourfold peak, energy through a 178–4570 Hz band and the loop joins.
Use the checked-in Godot import settings. Only `hollow_*` loops, all from zero.

Run Godot 4.7.2 in an imported, isolated test copy with the game's default
bus layout. Use `--headless --rendering-method gl_compatibility --audio-driver Dummy
--script res://tests/frontier_brine.gd` for the island and control checks.
Append `-- --listen` for a separate real-time stereo walk on 8A, first
alone and then with Cedar and Thread and the existing Atlas sward. It
writes the four taps under `user://` as interleaved float32 stereo. The
filename gives the mix rate. The test enables only its own fixture audio.
