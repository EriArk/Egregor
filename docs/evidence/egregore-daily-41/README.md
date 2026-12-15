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
