# Operations · Egregore test 5

From Pause, select **Training → Operations**. Use the D-pad or shoulder
buttons to change tabs. Each lesson can be started on its own.

These 1280 × 720 screenshots were rendered in the Linux client with a
sample pilot and an isolated profile. A capture script placed the ship and
pilot near the activities. The screens show the actual game and HUD.

[Lesson list](operations.png) · [Engineering](repair.png) ·
[Tool calibration](tool.png) · [Pressure suit](locker.png) ·
[Spacewalk](spacewalk.png) · [Kite](kite.png) · [Buggy](buggy.png) ·
[Wand](wand.png)

## Tests on 15 December 2026

- [Operations training](../../../experiences/ship-home/tests/operations_training.gd)
  enters the third tab with controller events, checks both wrap directions
  and exercises all seven lessons. It checks the interrupted and completed
  dry run, a rejected repair save and a successful patch, early airlock
  return, actual jet movement, both vehicles and recovery, cancelled and
  charged casting, suit energy, bunk use, and separate pilot records.
  The fixture moves the ship and character to suitable starting locations.
- The desktop title and settings tests passed. Integrated Ship Home on
  Linux selected revision `254f203354b545b7`. The three training suites
  and pause menu passed. Separate deck flight, EVA and wand suites covered
  engineering, landing on 13 islands, equipment, suit seals and recovery.
- Odin 2 and Flip 2 selected Ship Home revision `5b83894721bf672c`.
  Odin ran Operations and pilot training headlessly before activation.
  Flip received the same code without duplicating the controls test.
- The Windows installer upgraded test 4 to test 5 in a private Wine
  prefix. The display settings file retained its checksum. Operations
  passed headlessly in both the upgraded Windows game and the installed
  Linux standalone build.
- [Checksums of the private desktop builds](SHA256SUMS). The public
  update feed was left unchanged.

## Manual checks to keep

Use a physical controller on a handheld for stick feel, gear wheel selection
and hint legibility in motion. Run the installer on a Windows PC with native
graphics. No live multiplayer or production account was used.
