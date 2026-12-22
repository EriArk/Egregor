# Egregore Daily 41 · Flight sets

A new pilot starts in an everyday tee, denim breeches, ankle socks and canvas shoes.
The two flight suits are standard ship equipment. They need no purchase, fabricator job or paid outfit slot.

- In **Appearance → Sets**, choose Dawn or Tide, then **Save appearance**. Select the same tile again to take it off.
- On board, open **Wardrobe → Sets**, choose a suit, then **Wear set**. **Take off** restores the clothes underneath.
- At the lower airlock, change suits for a single spacewalk with the shoulder buttons. The airlock favours a worn set and otherwise recalls the previous flight kit. The pack unfolds outside.

The ordinary outfit stays in the account recipe. The worn flight set is a per-pilot preference in the local game data. Other crew clients receive the flight set identifier alongside the public appearance. Another device has its own preference.

## Captures

The Linux editor and wardrobe below use a test pilot and a simulated wardrobe catalogue. The airlock captures show the new geometry in a ship test scene.

![Appearance with both flight sets](choices.jpg)
![Ship wardrobe](booth.jpg)
![Dawn in the locker](dawn.jpg)
![Tide in the locker](tide.jpg)

## Reproduction

Run the ship tests with isolated user storage. Set SHIP_TEST_DESCRIPTOR to an SDK character descriptor for flight_sets.gd. That scenario checks preview, equip, cancellation, profile isolation, selection at the airlock and restoring the original clothes. The eva.gd scenario covers sealing, flight, return and reloading.

The Windows installer and executable are x64 builds exercised on Linux with Wine. The title tests simulate account state. Native Windows, real browser login on that platform and physical controller testing remain open.

## Daily delivery on 15 December 2026

- Verified the signed Daily 41 index and both package hashes. The Windows x64 installer ran in a clean Wine profile. A separate Daily 40 desktop shortcut downloaded the public Windows update, installed 41 and started the Fluxer sign-in screen. The installed game executable, pilot editor, flight outfit and airlock scripts matched the staged files. No live account was used in Wine.
- The Linux package was installed locally, keeping Daily 40 for rollback. Daily 41 started with isolated user storage. The automatic Linux download from Daily 40 slowed sharply around 65–75 MB. The same slowdown occurred with curl. Skipping the update launched Daily 40 safely. Retest the uninterrupted Linux download on another network.
- Ship Home revision `7438f269cd19f07d` was selected on Odin 2 and Flip 2. Ship startup, flight sets and the EVA scenario passed headlessly on Odin 2. Flip 2 was install-only.

![Daily 40 downloading 41 on Windows under Wine](windows-update.png)
![Daily 41 after the automatic Windows update under Wine](windows-login.png)
