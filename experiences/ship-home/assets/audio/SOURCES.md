# Ship Home audio

See [Threshold music and footsteps](../../licenses/Threshold-music.md) for
the fifteen current score recordings, artists, sources, edits and rights,
including the replacement bird ambience and five surface banks. The same
notice ships in the offline client's licenses folder. Our in-world
instruments keep their own timing. A song on the quay no longer requires a
whole travelling score to follow the same chord chart.

The [Wayfarer effects](WAYFARER_SFX.md) and earlier
[Paper Suns suite](music/ORIGINALS.md) have separate production notes.
New recording lists take precedence for reused names. Earlier layered
mixes can still contain ingredients listed in the archive below.

The authors of the external source recordings listed below released them under
[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
This notice identifies the source material for the Ogg files in this directory.
The project licence covers the original game code and mix contributions.
The kitchen samples have a separate notice.

## Score

- `recital/last_window.ogg` — **The Last Window**, an original player piano
  piece for Lantern Station. The same score drives its keys and paper roll.
  The acoustic notes come from [VSCO 2 CE, Upright Piano](https://github.com/sgossner/VSCO-2-CE/tree/440300901dfe9275fd84e0b7763af1f8443ae62e/Keys/Upright%20Piano),
  recorded by Simon Dalzell (Ivy Audio) for Versilian Studios, CC0 1.0.
  See [the score and renderer](../../tools/lantern/recital/roll.py).

All tracks are local stereo Vorbis files, normalized for this game.
Edits include low-frequency filtering, fades and level adjustment.
The score player chooses the entry point, mixes transitions and resumes
interrupted music. No network streaming or account is needed for playback.

- [`particles.ogg`](music/particles.ogg) · [First Light Particles](https://opengameart.org/node/182244) by Yoiyami
- [`exploration.ogg`](music/exploration.ogg) · [Exploration Theme](https://opengameart.org/content/exploration-theme) by Cleyton Kauffman
- [`outworld.ogg`](music/outworld.ogg) · [Outworld](https://opengameart.org/content/outworld) by Vitalezzz
- [`pursuit.ogg`](music/pursuit.ogg) · [Determined Pursuit](https://opengameart.org/content/determined-pursuit-epic-orchestra-loop) by Emma_MA
- [`eclipse.ogg`](music/eclipse.ogg) · [Eclipse Legion](https://opengameart.org/content/eclipse-legion) by Vitalezzz

### Earlier editions

The old common-chart movements remain in the source history and production
notes. The current presets exclude those ten recordings and the six tracks
below from the game, including its alternate and settings selections.

- [`airy.ogg`](music/airy.ogg) · [Airy](https://opengameart.org/content/dark-sci-fi-audio-pack) by SRG774
- [`sector.ogg`](music/sector.ogg) · [Sector](https://opengameart.org/content/dark-sci-fi-audio-pack) by SRG774
- [`pulse.ogg`](music/pulse.ogg) · [Pulse](https://opengameart.org/content/dark-sci-fi-audio-pack) by SRG774
- [`urgent.ogg`](music/urgent.ogg) · [Urgent](https://opengameart.org/content/dark-sci-fi-audio-pack) by SRG774
- [`snow.ogg`](music/snow.ogg) · [Through the Snow](https://opengameart.org/content/snow-theme) by Cleyton Kauffman
- [`battle.ogg`](music/battle.ogg) · [Space Battle](https://opengameart.org/content/space-battle) by MintoDog

## Sounds and environments

- [Sci-fi Sounds 1.0](https://kenney.nl/assets/sci-fi-sounds) by Kenney
  ([archive](https://opengameart.org/sites/default/files/sci-fi_sounds.zip))
- [Interface Sounds](https://opengameart.org/content/interface-sounds) by Kenney
- [RPG Audio](https://opengameart.org/content/50-rpg-sound-effects) by Kenney
- [Magic Spell SFX](https://opengameart.org/content/magic-spell-sfx) by JaggedStone
- [Forest Ambience](https://opengameart.org/content/forest-ambience) by TinyWorlds
- [Synthesized Fire Sound Effect](https://opengameart.org/content/synthesized-fire-sound-effect) by Spring Spring
- [Beach Ocean Waves](https://opengameart.org/content/beach-ocean-waves) by jasinski
- [Water Waves](https://opengameart.org/content/water-waves) by transitking

Mono Vorbis mixes at 32 kHz. The table lists source files before filtering,
pitch changes, edits and layering with noise, harmonics and envelopes.
Atmospheres include crossfades across the loop boundary.

| Output | Source recordings |
| --- | --- |
| [`arc`](effects/arc.ogg) | `forceField_002.ogg`, `glitch_002.ogg`, `magical_3.ogg` |
| Earlier bird ambience | `Forest_Ambience.mp3` |
| [`bite`](effects/bite.ogg) | `wave_02_cc0-11505__transitking__wavesound.flac` |
| [`bloom`](effects/bloom.ogg) | `forceField_001.ogg`, `impactMetal_003.ogg` |
| [`boost`](effects/boost.ogg) | `forceField_000.ogg`, `thrusterFire_000.ogg` |
| [`charge`](effects/charge.ogg) | `magical_1_0.ogg` |
| [`clear`](effects/clear.ogg) | `magical_1_0.ogg` |
| [`deck0`](effects/deck0.ogg) | `beltHandle1.ogg`, `footstep00.ogg`, `impactMetal_000.ogg` |
| [`deck1`](effects/deck1.ogg) | `beltHandle1.ogg`, `footstep03.ogg`, `impactMetal_003.ogg` |
| [`deck2`](effects/deck2.ogg) | `beltHandle1.ogg`, `footstep06.ogg`, `impactMetal_004.ogg` |
| [`drive`](ambience/drive.ogg) | `spaceEngineLarge_000.ogg`, `spaceEngineLow_003.ogg`, `thrusterFire_002.ogg` |
| [`fire`](effects/fire.ogg) | `fire_sound_effect_0.mp3`, `thrusterFire_002.ogg` |
| [`flow`](effects/flow.ogg) | `cloth4.ogg` |
| [`frost`](effects/frost.ogg) | `glass_004.ogg`, `magical_2.ogg` |
| [`grass0`](effects/grass0.ogg) | `cloth1.ogg`, `footstep00.ogg` |
| [`grass1`](effects/grass1.ogg) | `cloth2.ogg`, `footstep03.ogg` |
| [`grass2`](effects/grass2.ogg) | `cloth3.ogg`, `footstep06.ogg` |
| [`growth`](effects/growth.ogg) | `cloth1.ogg`, `magical_1_0.ogg` |
| [`hit`](effects/hit.ogg) | `cloth3.ogg`, `impactMetal_000.ogg` |
| [`hull`](ambience/hull.ogg) | `engineCircular_001.ogg`, `spaceEngineLow_004.ogg` |
| [`jump`](effects/jump.ogg) | `forceField_003.ogg`, `magical_4.ogg`, `thrusterFire_004.ogg` |
| [`latch`](effects/latch.ogg) | `doorClose_002.ogg`, `impactMetal_002.ogg`, `metalLatch.ogg` |
| [`lift`](effects/lift.ogg) | `doorOpen_002.ogg`, `engineCircular_000.ogg` |
| [`link`](effects/link.ogg) | `magical_5.ogg`, `pluck_002.ogg` |
| [`mark`](effects/mark.ogg) | `glass_002.ogg` |
| [`marsh`](ambience/marsh.ogg) | `Forest_Ambience.mp3`, `wave_04_cc0-18363__jasinski__alkaibeach.flac` |
| [`ping`](effects/ping.ogg) | `confirmation_001.ogg` |
| [`port`](ambience/port.ogg) | `computerNoise_002.ogg`, `engineCircular_002.ogg` |
| [`pressure`](effects/pressure.ogg) | `latch` and `swish` mixes, synthesized vent hiss and two damped resonances |
| [`reel`](effects/reel.ogg) | `beltHandle2.ogg`, `metalClick.ogg` |
| [`rise`](effects/rise.ogg) | `spaceEngineLarge_002.ogg` |
| [`seal`](effects/seal.ogg) | `magical_4.ogg` |
| [`splash`](effects/splash.ogg) | `slime_000.ogg`, `wave_01_cc0-11505__transitking__wavesound.flac` |
| [`swish`](effects/swish.ogg) | `cloth4.ogg` |
| [`tide`](ambience/tide.ogg) | `wave_01_cc0-18363__jasinski__alkaibeach.flac`, `wave_02_cc0-18363__jasinski__alkaibeach.flac`, `wave_03_cc0-18363__jasinski__alkaibeach.flac`, `wave_04_cc0-18363__jasinski__alkaibeach.flac` |
| [`toggle`](effects/toggle.ogg) | `select_004.ogg`, `switch_003.ogg` |
| [`warn`](effects/warn.ogg) | `question_002.ogg` |
| [`wind`](effects/wind.ogg) | `cloth3.ogg`, `magical_6_0.ogg` |
| [`windscape`](ambience/windscape.ogg) | `thrusterFire_001.ogg` |

## Directional loops

These mono loops use the credited mixes above and original synthesis.
Godot positions each source at runtime. The two lower-deck pumps use a
separate, synthesized waveform from `machinery.gd`.

| Loop | Ingredients |
| --- | --- |
| [Aquarium filter](ambience/filter.ogg) | `tide`, pitched bubbles and a low motor |
| [Fabricator carriage](ambience/servo.ogg) | `port`, `reel`, motor harmonics and filtered noise |
| [Refinery drum](ambience/drum.ogg) | `drive`, `windscape`, `deck1` and a pulsing motor |
| [Passing ship](ambience/pass.ogg) | `drive`, `windscape`, `port` and layered engine harmonics |

## Onboard systems

These local mono Vorbis mixes use the credited materials listed above with
original filtered noise, frequency sweeps and damped metal resonances.

| Sound | Ingredients |
| --- | --- |
| [Ventilation](ambience/vent.ogg) | `windscape`, `port`, filtered air and fan blade harmonics |
| [Contactor](effects/relay.ogg) | `reel` and three short mechanical clicks |
| [Console motor](effects/rail.ogg) | `reel`, motor sweep and stops |
| [Hull flex](effects/flex.ogg) | `hit`, bending tones and rivet transients |
| [Shield loss](effects/collapse.ogg) | `arc`, descending tone and short bursts of noise |
| [Loose fitting](effects/loose.ogg) | `latch`, `reel` and damped metal ticks |
