# Undercurrent

27 December 2026 · Original Egregore sound design and production with Codex.
The [27 Vorbis recordings](../../assets/audio/undercurrent/), instruments,
[acoustic companion](../../scripts/undercurrent/echo.gd) and tests use
**GPL-3.0-or-later**. All excitation comes from equations and seeded noise.
No samples, soundfonts, microphone, music service or network are involved.

## Listen for the way in

At the entrance, a curtain of water is just audible inside the dark lip.
Once underground, that sound comes through the next opening in the dry
route. Turn towards it. On the last bend, the apparent source moves down
to the actual foot of the waterfall. The player can also follow the visual
route without sound. A single listener serves the whole visit.

[Water and stone](water.py) models shrinking air cavities, wet contact,
paired modes of a flexing stone blade, early reflections and diffusion with
frequency-dependent decay. [The performances](voices.py) place these
sounds in three kinds of space. A lagoon has short, damp returns. A rift
has two close side echoes and a later return. Two chambers in a vault
share a longer, darker tail. Air is diffuse stereo. All moving, physical
and directional sources are mono at the point of playback.

| Shore | Character of the fall |
| --- | --- |
| Orchard | A broad leaf catches a runnel and tips into the pool. |
| Autumn | A brittle edge rattles against the spill. |
| Steppe | Fine stone rolls under a thin, high sheet of water. |
| Ember | Steam opens briefly above low, bursting cavities. |
| Reed | Hollow stems brush each other over the surface. |
| Fen | Air comes up in slow pockets through the dark pool. |
| Prism | A thin mineral edge answers the brightest small drops. |

The foot presses water out of slate, then lifts at the toe. The three
strides and the heavier landing use the existing gait triggers. Drops
return at different wall, bank and shallows positions. Wall height and
length change the air and the space between these small events.

## Two contacts

The vein is a fingertip strum with a lighter return. The spring is a
surface crease with two descending, overlapping ridges of sound. Their
recorded open fifth starts at F3. If the [suite](../music/suite.py) is
playing, the first touch reads its current chord and both voices take
an open fifth from that bar. Other programmes use a local tuning for the
biome. The acoustic companion never seeks, advances or changes the score.

Either instrument can speak first. The last new contact calls from its
own location. The other answers when the first recording reaches its
second pulse. Rehearing the pair works in both directions. A completed
chamber gives a quieter duet on return. A muffled return travels through
the mouth when the walker next approaches it.

## Integration

Add one `Echo.new()` below the built cavern, with the identity transform.
Use `build(room, ship)` and `activate(mask, false)` before presentation,
then `tick(dt, feet_local)` alongside the room. A successful new contact
calls `activate(mask, true)` after the host has saved the new state.
Bit 1 means the vein, bit 2 the spring. For a deliberate repeat call
`reply("vein")` or `reply("spring")`. Echo has no journal, reward or
input path.

Inside the chamber, the host fades the outdoor beds, uses the existing
quiet music option outside danger, and sends its actual stride or landing
to `step(index, crouched, landing)`. An independent instance beneath the
surface portal uses `build_mouth(portal, ship, biome, mask)`. Pass the
updated mask to `activate(mask, false)` on return. It follows the existing
listener and the portal's readiness and visibility. The host calls
`drop()` before removal. Tree exit also releases the bank.

The room can play six voices at once. Air, falling water and a single
satellite drop use Ambience. The two instruments use Effects on contact
and Ambience on a quiet revisit. The foot uses Effects. The entrance
has just two Ambience sources. Playback honours the user's channel and
master settings, Start, focus, transit, radio, speech and danger. No
global buses or effects are added. There is at most one outstanding
background read per instance. A direct contact can resolve its own small
clip immediately. Teardown collects that read, stops the players and
clears all references. No delayed callback can cross visits or profiles.

## Rebuild and verify

Run from the Ship Home directory. The reference render uses Python 3.12.3,
NumPy 1.26.4, SciPy 1.11.4, SoundFile 0.12.1 and FFmpeg 6.1.1 with
libvorbis. The renderer uses a separate seed and stream serial for each
name. To rebuild a subset append clip stems such as `fall_fen` and
`spring_lagoon`. Retain the import settings. Only `air_*` and `fall_*`
loop. The other gestures decay naturally. Each encoded loop is checked
after decoding to select a quiet join.

```sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
python3 tools/undercurrent/render.py "$PC_SCRATCH/undercurrent"
python3 tools/undercurrent/audit.py "$PC_SCRATCH/undercurrent"
python3 tools/undercurrent/audit.py
```

Use an imported, disposable project and isolated user data. Run the
[native checks](../../tests/frontier_undercurrent.gd) and the
[listening walk](../../tests/frontier_undercurrent_route.gd) in real
time. They instantiate the actual cavern and use a minimal host and a
surface landmark fixture. The walk keeps Glass Orchard running through
the orchard vault, prism rift and fen lagoon. It also exercises the
return to the surface and the reverse contact order.

```sh
godot --headless --rendering-method gl_compatibility --audio-driver Dummy \
  --path "$STAGE" --script res://tests/frontier_undercurrent.gd
godot --headless --rendering-method gl_compatibility --audio-driver Dummy \
  --path "$STAGE" --script res://tests/frontier_undercurrent_route.gd -- --save
```

The optional four simultaneous captures are stereo little-endian float32
under `user://`, named `undercurrent-Bus-Rate.f32`. Use Master for listening.
The Music, Ambience and Effects taps are pre-fader references. For the
default 44.1 kHz Master, a listening copy at the original volume is

```sh
ffmpeg -f f32le -ar 44100 -ac 2 -i undercurrent-Master-44100.f32 \
  -c:a libvorbis -q:a 5 undercurrent.ogg
```
