# Copper Gardens

Two new instrumental scores and a set of positional sounds for the
waterworks. Created with Codex for Egregore, 27 December 2026. The music,
performances, environmental sounds, tests and production sources use
**GPL-3.0-or-later** under the [project licence](../../../../LICENSING.md).
All new audio starts from written notes, modelled surfaces, air and seeded
noise. No recordings, third-party samples, soundfonts or synthesis services.

## Two wheels

In [The High-Water Mark](../../assets/audio/music/cg_watermark.ogg) a bass
clarinet takes a short step down from D-flat to C, falls a major third to
A-flat and reaches up a fifth to E-flat. Leather beaters play a figure in
3+2+3+4 over the bow. One spoke goes missing before a cadence. Close
sevenths, added ninths and a brief raised fourth hang over the shared
bass. At 0:24 the cimbalom takes the melody. Listen for low C-flat under
its reflection at 0:42. The bass viol and the clarinet change places at
1:12. Two free reeds appear in the distance before the final high return.

In [Small Rivers in the Leaves](../../assets/audio/music/cg_small_rivers.ogg)
the small free-reed instrument turns the figure upside down. C, D-flat,
F and a drop to B-flat. While the bellows breathe in four, the beaters
trace three groups of four quavers over open sixths and ninths. The viol
climbs out of the middle register at 0:24 and passes the tune down to the
clarinet. At 1:12 a high outline of the old water level remains above the
inverted tune. Listen for the bow, bellows and clarinet meeting at 1:48.
The last phrase thins out to a light pickup on the copper courses.

[The written scores](charts.py) share the [Paper Suns](../music/suite.py)
24-bar harmonic chart. The instruments, rhythms, voice leading and melodies
are written for the two states of the waterworks. At 80 dotted quarters
per minute each 12/8 bar lasts 3 s. The second variation enters after
72 s, the first returns at 144 s. There is a bass attack at every shared
downbeat. [The players](players.py) model a closed bore and its padded
keys, two slightly displaced free-reed banks, bowed gut, beaten copper
courses and a hand over the side hole of a clay pot.

[The renderer](music.py) uses Frontier’s circular stereo mix and a new
impulse response for a stepped cistern. The note reader, oscillator helpers,
audio meter, filter history, bass fold and slow gain rider come from the
existing [music tools](../music/). The players, room and gain processing
run offline. Both stereo 44.1 kHz Vorbis tracks have short pages for a
cold seek, the usual 68 ms lead-in and looping from sample zero.

## Host registration

| Programme | First recording | Title | Existing fallback |
| --- | --- | --- | --- |
| copper | cg_watermark | The High-Water Mark | particles |
| copper_flow | cg_small_rivers | Small Rivers in the Leaves | exploration |

Register both first recordings in AdaptiveScore’s LOOPS and TITLE. SUITE
already includes LOOPS. Use the same 0.2 s settle as the tram. Leave the
initial position, two Music decks and existing bar transitions intact.
Use copper at an affected site and copper_flow on repair. Temporary
supply can keep the quieter programme and use the audible bypass pump.
The host owns programme selection, speech ducking of Music, existing
transport, menu, combat and instrument priority. No game decision uses
playback or depends on sound being enabled.

## Listening at a site

The [acoustic models](hydraulics.py) use the game's existing low-level
[contact and noise helpers](../hawsers/yard.py). The sounds are new.
Water is drawn through an enclosed pipe in slugs, or split across three
hollow ceramic channels. A temporary bypass has the uneven strokes of
a double-acting diaphragm. No waterfall recordings, hull loops, voices
or musical notes are mixed into the site bank.

| Role | Surroundings | Evidence in hand | Motion |
| --- | --- | --- | --- |
| port | Freight door and distant hand trucks | Ledger leaf and a seal | Loaded axles |
| garden | Dry screen and seed dishes | Page against a ceramic gauge | Hand wheel |
| dam | Wind and pressure in two ducts | Test rod against its wet seat | Gate wheel |
| drive | Loose bearing caps | Two displaced detents | Nested rings |
| mine | Falling shale in a shaft | Ferrule against a rail | Cage guides |

Mount [site.gd](../../scripts/copper_music/site.gd) on an identity Node3D
under the area. Call `build(ship, spec, scene.points())` once in tree.
The optional third argument supplies the clue, station and vista at feet
height. Supply `key`, `role`,
`fixed` and `relief`. Optional local Vector3 anchors are `machine_at`,
`travel_to` (defaults to the machine), `water_at`, `outlet_at` (defaults to
the water without geometry) and `town_at`. Explicit anchors override the
point defaults. An optional clockwise `notch` index 0–7 offsets the clue
contact around the gauge and colours the stroke by height. No target
index or region number is used.

* Call `tick(dt, active, progress, water, effort, talking)` after the host
  updates the site. Pass normalized travel, depth and actual effort/speed.
  At zero depth the channels dry out. At zero effort motion winds down.
  Only one site is active. A moving load can seat at either limit.
* Call `set_state(fixed, relief)` as the actual flags change. This never
  advances a timer. A repaired site overrides temporary supply. Call
  `touch()` for an accepted observation or `touch("station")` for a physical
  control. Neither has a gameplay result.
* Call `hush()` before a skip, hide or suspension and `drop()` on removal.
  The focus guard can clear voices even when the host stops ticking.
  Profile changes release the bank. No shared listener or bus edits.

Six spatial players cover surroundings, two water textures, bypass,
movement and a contact. Continuous air, water and bypass use Ambience.
Handling, end stops and movement use Effects. Existing radio, voice and
journal playback have 12 dB of room, warnings have 16 dB. Keep `talking`
true throughout local dialogue. Only audible clips are loaded.

## Reproduction

Run from Ship Home. Reference versions are Python 3.12.3, NumPy 1.26.4,
SciPy 1.11.4, SoundFile 0.12.1 and FFmpeg 6.1.1 with libvorbis. Produce
one performance at a time in a disposable directory outside the checkout.

```sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
python3 tools/copper_music/music.py "$QA/audio/music"
python3 tools/copper_music/sound.py "$QA/audio/copper_music"
python3 tools/copper_music/review.py --audio "$QA/audio"
```

Use `--only cg_watermark` or `--only cg_small_rivers` for a single score
and `--check` for just the written notes. The sound renderer also accepts
individual stem names. Keep the tracked import settings when reimporting.
Only the six `hand_*` takes are one-shots. The remaining site sounds are
32 kHz mono loops. The audit checks import flags, levels, loop boundaries,
chord alignment in every rotation, mono compatibility, bar exchanges
against the eight earlier arrangements and total size.

Run the [test](../../tests/frontier_copper_music.gd) in a disposable
imported project with isolated user data. It uses the game bus layout,
a translated and rotated listener fixture, AdaptiveScore and the existing
quay speech node. There is no save or gameplay clock. Use `--sites` for
a brief control and focus probe, or `--joins --save` for short decoder
checks at a second mix rate. Use the registrations above for the full test. Set USER_DIR to the fixture’s Godot user directory.

```sh
godot --headless --rendering-method gl_compatibility --audio-driver Dummy \
  --path "$STAGE" --script res://tests/frontier_copper_music.gd \
  -- --registered --save > "$QA/native.log"
python3 tools/copper_music/review.py --wraps "$USER_DIR" \
  --listen "$USER_DIR" "$QA/native.log" "$QA"
```

The optional captures are stereo little-endian float32. The audit finds
the last and first quarter-second independently in each Music wrap. It
writes an unnormalised Master listening copy, a separate site-and-voices
mix and a timed cue sheet. The route demonstrates sound changes in a
fixture. It does not perform a delivery, choose a repair or alter a save.
