# Egregore for Linux and Ship Home · 14 December 2026

Godot 4.7.2, PikaOS x86-64, Vulkan on a GTX 1660 Ti. Images below are
1280×720 game captures with a test pilot. No private login data is included.

[Launch and build](../../../experiences/egregore-linux/README.md) ·
[Ship Home](../../../experiences/ship-home/README.md)

![Sign in](welcome.png)
![Pilot editor](face.png)
![Ship fitting station](pieces.png)
![Intercepted signal](signal.png)

## Checked

- Built the native game host and Qt shell. Staged a new game project with
  132 verified protected avatar resources. The Linux desktop entry opened
  a signed-out title at 1920×1080 with the fullscreen flag. The shell was
  not launched by the game. Qt used X11 fallback on this host.
- The title test passed after fixing four unparented controls at shutdown.
  It checks sign-in, cancellation, name and appearance requirements, the
  returning pilot menu and exit confirmation via Godot key events.
  External X11 keystroke injection did not establish a manual input pass.
- A separate test executable supplied the account service responses and
  loopback callback. It reached the editor, changed hair and outfit, saved
  the appearance, boarded through the SDK, equipped an owned top and
  opened complete outfits. The distributed local build contains neither
  this fixture nor its credentials.
- Qt account, core, profile interaction, platform and network runs had no
  failures. Eight cases skipped due to Windows or external test dependencies,
  including the festival network fixtures. These runs do not verify multiplayer.
- Godot passed boarding, start menu, studio, cabin stations, workshop,
  regional simulation, dock, drift orders and stray calls. Workshop also
  passed under Vulkan. The signals check includes expiry, a failed save,
  retry, acceptance and a single payout.
- Integrated Ship Home was updated on the PC and Flip 2. The signals
  check passed on both. The PC shell executable was updated for its
  next launch. Odin 2 did not establish an SSH session on either attempt.

## Pending

Verify browser authorization and restored sign-in with Fluxer on a live
account. Compare the same appearance in both clients, check a physical
controller and touch, and test shared flight. The standalone host does
not include the OS lobby transport. Check Odin when reachable. This
local Linux package has not been tested on other distributions.
