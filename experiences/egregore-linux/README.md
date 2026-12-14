# Egregore for Linux

This development build runs the game independently of the OctoFox OS desktop.
Extract the whole directory to a permanent location, then run `./Egregore`.
Run `./install.py` there to add **Egregore** to your account's Games menu.
The latter requires Python 3 and does not copy the game or change your session.

The local x86-64 build targets PikaOS with compatible Qt 6 Core, Gui,
Network, QML, OpenSSL (libcrypto.so.4), a graphics driver, a browser and
a working desktop keyring. The launcher starts the included Godot runtime
in fullscreen by default. F11 switches display modes, including in flight.

1. Select **Sign in with Fluxer** and authorize in your browser. Return to
   Egregore. Signing into the OS shell is not required.
2. A new pilot selects a display name and creates a character before boarding.
   A returning pilot can choose **Appearance** or **Board ship** immediately
   after profile synchronization. The appearance belongs to the OctoFox account.
3. Use the mouse or direction keys to select features, outfits and colours.
   Q/E or the shoulder buttons change categories. Drag the preview or use
   the right stick to turn. **Save appearance** publishes the result.
4. Use the fitting station aboard the ship for owned clothes and dyes.
   Use **Save and quit** from the pause menu when leaving.

The launcher keeps its own login and local data. The default data directories
are `~/.local/share/Egregore` and `~/.local/share/egregore-game` under Linux.
Signing in does not import another installation's local saves.

## Settings

Open **Settings** on the title screen or **Pause → Game settings** in the
ship. Changes take effect immediately. Use Q/E or the shoulder buttons for
tabs, Left/Right or the arrows beside a value for adjustments and Esc or
the back button to return. **Reset tab** only changes the active category.

- **Graphics** sets fullscreen, 3D resolution, MSAA, vertical sync, the frame
  cap and effect intensity. At 100% the title renders at the window's pixel
  dimensions. Changing the scale leaves text and buttons sharp.
- **Audio** has separate master, music, ambience and effects levels. Preview
  plays a short sample through the selected channel.
- **Controls** changes camera distance, sensitivity, vertical inversion and
  both stick ranges. A 60% range maps 60% physical travel to full input.
- **Flight** selects assisted or simulation handling, approach assistance,
  hints, sky brightness, field fibres and region visibility.

Display settings and stick calibration stay on the machine. The other settings
use the pilot's local preference file, shared with the pause menu. Changes
before sign-in set first-use defaults. Normal quitting preserves the game
session in secure storage. Use **Sign out** and confirm to end it.

## Build from the OctoFox-OS source tree

Use CMake 3.24+, a C++20 compiler, Qt 6 development libraries including
Concurrent and QML, Qt6Keychain, OpenSSL, Python 3 and Godot 4.7.2.

```sh
cd experiences/egregore-linux
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build
python3 package.py --engine /path/to/godot --build build --dest /path/to/new/Egregore
```

Use a fresh destination. If bundling QtKeychain, supply both
`--keychain /path/to/libqt6keychain.so.1` and `--keychain-notice /path/to/copyright`.
Packaging syncs the avatar SDK, builds protected avatar resources and imports
the game without copying an account or save. Keep this local build private.
See LICENSING.md and the separate avatar terms before any redistribution.

## Title test

Run from this source directory with the packaged project in `$game`.

```sh
XDG_DATA_HOME="$(mktemp -d)" "$game/godot" --headless --path "$game/game" --script "$PWD/tests/title.gd"
```

This exercises the menu with synthetic presentation states and Godot key
events. It neither signs into Fluxer nor grants access to ship services.

Run the controller and ship transition test with an empty data directory.

```sh
data="$(mktemp -d)"
EGREGORE_TEST_DIR="$data" XDG_DATA_HOME="$data" "$game/godot" --headless --path "$game/game" --script "$PWD/tests/options.gd"
```
