# Hawsers

Original sound design for Egregore’s floating landing, 27 December 2026.
Made with Codex. All [18 sound files](../../assets/audio/hawsers/), render
sources, [mixer](../../scripts/hawsers/landing.gd) and tests are licensed
**GPL-3.0-or-later** under the [project licence](../../../../LICENSING.md).
All performances start from equations, contact timing and seeded noise.
No samples, vehicle recordings, soundfonts, voices or external services.

## Reading the load by ear

The pilot looks out to sea. The working boat rides beyond the right rail.
Two overlapping washes run into the hollow under the deck. A pressure
pulse moves the fenders, occasionally taking up slack in the mooring chain.
The lighter has its own engine with uneven firing pairs and a reduced
three-blade screw. Cast-off leaves the loose end at the original mooring.
A soft hull knock, sliding rubber and a second impact mark contact.

| Pose | Sound at the lift |
| --- | --- |
| 0 → .30 | The wheel clicks in. A common reduction box labours as the wire draws tight. Hear the loaded block rebound at the top. |
| .30 → .66 | The drive runs freer. Two rows of rollers travel over the race, with a flat on one wheel. A double pin catches at the limit. |
| .66 → .90 | The brake holds back the drum. Loose links feed out unevenly. Two oak runners land separately and the contents shift. |
| .90 → 1 | The empty hook returns at higher speed. The lever unlatches at the helm. |

Only a committed first opening produces the separate lid and cam sequence
at the west stall. The working table then runs on Ambience, including on a
return visit. The six specialist roles share three families of hand work.

| Roles | Take | Material |
| --- | --- | --- |
| Botanist, baker | sieve | Moving grains, shallow tray and wooden scrape |
| Fitter, astronomer | chuck | Small jaws closing in ratchet strokes |
| Cartographer, courier | press | Folding stock, leather and a firm roller |

## Host

Mount one instance as an identity Node3D under the landing and call
`build(ship, spec)` once in tree. The host supplies `key`, `biome`, `role`
and `open`. The existing acoustic listener can follow the walker or the
travel camera. No listener, bus, score or voice settings are installed.

* Call `tick(dt, progress, cargo, ferry, speed, wind, rain, talking)`
  after boat and crane movement. Positions are deck-local Vector3 centres
  including heave. Speed is the lighter’s nonnegative m/s. The last three
  arguments default to zero wind, zero rain and no dialogue. Pass the
  island weather's wind magnitude and rain in [0, 1].
* The first pose seeds the mechanism. A held input coasts to a stop.
  Only the last limit crossed on a long step sounds. Send `depart()` and
  `dock()` once before the relevant tick at each actual cast-off and
  arrival, in either direction. Skips need neither event.
* Call `set_open(true)` when the first delivery is confirmed. Seed a
  previously completed site with `spec.open` and pose 1. Supply
  `talking = true` throughout an active conversation.
* Use `hush()` before a skip, hide or suspension of distant ticks. The
  next tick reseeds. Use `drop()` before removing the site. Focus loss,
  Start and transition holds also clear tails if host updates have stopped.

The mixer uses eight fixed spatial players with distance envelopes. The
waves, cargo hull and established bench use Ambience. The lighter drive,
winch, short contacts and opening use Effects. Speech, journal and radio
lower both by 12 dB, warnings and danger by 16 dB. Playback consumes no
shared random numbers. No timers, save state or independent pose clock.
Only nearby audible takes load. The original Ogg bank is 933,477 bytes.
A single site can touch up to 691,494 compressed bytes including its one
trade. Imported resources, node and decoder overhead are additional.

## Reproduction

Run from Ship Home. Reference tools are Python 3.12.3, NumPy 1.26.4,
SciPy 1.11.4, SoundFile 0.12.1 and FFmpeg 6.1.1 with libvorbis. Each
mono take is 32 kHz with its own fixed seed and Ogg serial. Append stem
names to render individual takes. Keep the ten looping import settings
with their sources when replacing audio in a disposable project.

```sh
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1
python3 tools/hawsers/render.py "$PC_SCRATCH/hawsers-audio"
python3 tools/hawsers/audit.py "$PC_SCRATCH/hawsers-audio"
python3 tools/hawsers/audit.py
```

The audit checks decoded levels, 4× oversampled peaks, brightness,
loop joins, contact edges and size. Each loop overlaps 360 ms and cuts
in a low-energy trough. The seam measurement divides the last-to-first
sample change by the RMS of consecutive differences in that take.

Use Godot 4.7.2 and isolated XDG paths. A disposable project needs just
the bus layout, this node, its sounds, imports and the test. Import
before running. The test uses a current camera and listener on a rotated
deck, scripted controls and real audio playback through the Dummy driver.

```sh
godot --headless --rendering-method gl_compatibility --audio-driver Dummy \
  --path "$STAGE" --script res://tests/frontier_hawsers.gd -- --save > "$QA/native.log"
python3 tools/hawsers/audit.py --listen "$USER_DIR" "$QA/native.log" "$QA"
```

Without `--save` only the controls and focus probe run. With it, the
test writes three stereo float32 taps under Godot’s `user://` (set
`USER_DIR` to that directory). The audit writes `landing.ogg` from Master
without normalisation, `isolated.ogg` with all dry source excerpts and
`cues.md` with timestamps and measured levels. The listening route isolates
this module. The host owns the full scene mix with speech, weather and music.
