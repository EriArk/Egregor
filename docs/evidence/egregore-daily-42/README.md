# Egregore Daily 42

## On the bridge

Short glints outside the canopy stream against the actual motion of the ship or fighter. They fade at rest. Density follows the Particles setting. A clear course can start immediately. The autopilot checks intervening hazards, atmosphere and jump restrictions, and reports its current leg and remaining distance.

![Cruise from the pilot seat](flight.jpg)

The computer is beside the workshop. The two crew consoles now have seated cockpit views.

![Port console](left.jpg)
![Workshop and terminal](workshop.jpg)

## Controls and outfits

Choose Auto, PlayStation, Xbox or Switch in Settings → Controls. Use the left stick or D-pad for menu steps. The bottom button confirms on PlayStation and Xbox, the right button on Switch. Fishing accepts stick input. The fighter follows the active steering mode of the ship. To select the wand directly hold D-pad down and tap the top face button. Deck use is cosmetic.

Wardrobe tiles equip immediately. Choose a suit in Sets or put it away to return to everyday clothes. Port shops show the garments before purchase.

![Port shop](shop.jpg)

## Validation

Linux captures use a test pilot, simulated crew and shop fixtures. Automated Godot checks covered menu navigation, both helm modes, lateral drift and stopping, controller movement, crew boarding, fishing, outfits, workshop, route planning, docking and multi-sector travel. The screenshots show rendering on a PC. Automated input does not establish physical controller feel.

The login API passed 50 tests using a disposable PostgreSQL instance. A public smoke test stopped at the Fluxer redirect. A repeated request with the original browser cookie received the same redirect. A different browser received recovery instructions. No real player signed in during that check.

A Wine fixture exercised the installer template with a custom folder containing spaces, followed by a silent upgrade with the same registry key. The old version directory was removed and an unrelated file was preserved. A native Windows sign-in is still pending.

## Published build

[Daily 42 for Windows and Linux](https://github.com/EriArk/OctoFox-OS/releases/tag/egregore-test-42) uses source 58529d05 and signed feed 28543dc1. The public index matched the signature and both package digests.

- In the Windows installer under Wine, the test selected a [folder with spaces](windows-folder.png) through the directory page. The installed binary and flight effect matched staging.
- A separate clean Wine profile ran the unmodified Daily 41 launcher. It [downloaded Daily 42](windows-update.png) from GitHub, installed it, preserved a marker in the save directory, removed the previous program slot and [opened the new title screen](windows-title.jpg).
- Both packaged clients opened a distinct authorization URL after **Open browser again**. An isolated browser handler compared hashes of the URLs. This stopped before real account authorization.
- The installed Linux Ship Home passed the flight checks. On Odin 2 the staged build passed Start menu, menu controls, helm parity and flight set checks. Flip 2 received the same game revision. Physical gamepad handling and a native Windows login still need player feedback.
