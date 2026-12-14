# Pilot training · desktop test 3

## Screens

The Linux client rendered these 1280 × 720 captures under OpenGL with a
sample profile and an isolated data directory. The landing frame uses a
staged approach. The automated route tests below fly to the pad.

[Title](home.png) · [Training](training.png) · [Movement](walk.png) ·
[Stations](stations.png) · [Atlas](plot.png) · [Autopilot](auto.png) ·
[Landing](land.png)

## Verification on 14 December 2026

- The standalone title test checks the profile gate, the Training entry and
  space for the controls footer. The options suite covers remapping,
  persistence, pause navigation and display settings.
- The [training scenario](../../../experiences/ship-home/tests/pilot_training.gd)
  uses injected controller events and a private pilot fixture. It visits the
  ship computer, takes the helm, uses the scope and power panel, turns,
  accelerates and stops. Movement and scanner checks use controlled walker
  state and a specimen fixture. The Linux run also checks the remapped pilot key.
- The scenario selects Echo Orchard through the atlas. It tests interruption
  and resumption of autopilot, cancels a landing, then touches down. It plots
  a second course to Prism Anchorage, crosses the region boundary, requests
  permission, checks the manual approach restriction and finishes docking.
  It checks that changing pilots isolates progress.
- The scenario passed on the installed Linux game and the integrated PC build.
  Integrated start menu and flight mode checks passed. The development
  installation selected revision `35149894dd93aae4` on PC.
- Odin 2 and Flip 2 selected Ship Home revision `298bdd35785fda36`. On Odin,
  the headless training and Start menu checks passed before activation.
- The Windows x64 installer upgraded test 2 to test 3 in a dedicated Wine
  prefix. A settings fixture survived and the installed engine passed the
  headless training scenario. [Local package checksums](SHA256SUMS).
  The public updater index has not changed.

## Hands-on follow-up

Use a physical controller to complete the introductory flight on a handheld.
On native Windows, sign in with a new account, create a pilot, enter Training
from the title, switch input devices and finish the real scanner exercise.
Compare Assisted and Simulation landings with the player's own bindings.
