# Egregore settings · 14 December 2026

These are Godot 4.7.2 captures from PikaOS x86-64, rendered on a GTX 1660 Ti.
Screenshots use a synthetic pilot. The live account check was separate.

[Main menu](title.png) · [Graphics](graphics.png) · [Audio](audio.png) ·
[Controls](controls.png) · [Flight](flight.png) · [Transit](transit.png)

## What ran

- The PC's pre-existing Fluxer session was verified through the desktop
  client's social sign-in flow for a one-time login. The game received
  its own backend session. On consecutive launches the installed client
  restored it automatically. Server player identity and appearance matched
  the desktop profile. The independent browser flow reached the Fluxer
  sign-in page but that browser had no active provider session.
- The installed client entered Ship Home. Mouse input changed the 3D scale
  from 100% to 85% and back. P opened pause, Game settings opened the same
  panel, Esc returned to pause and Save and quit exited normally.
- At 100% the ship viewport matched the 1920×1080 display, then the window
  and fullscreen again. Default 4× MSAA was active. The updated sky was
  rendered from the transit camera after correcting the longitude seam.
- The headless title and options tests passed. Godot joypad events covered
  tab switching, sound, separate left and right stick settings, a pilot
  transition, graphics reset and persistence in both directions.
- Shared start menu, flight modes, ship audio, boarding and regional calls
  passed. A fixed-frame audio test initially outran the background decoder.
  It passed with a real-time frame cap, then also under fixed FPS after
  bounding the asynchronous load wait by elapsed time.
- Integrated Ship Home was updated on the PC, Odin 2 and Flip 2. Odin
  passed the existing headless pause-menu test. The final sky-only update
  was applied to all three. The full desktop panel belongs to standalone
  Egregore. Physical controller, touch, second-player flight and a fresh
  browser login remain separate checks.

[Build and usage](../../../experiences/egregore-linux/README.md)
