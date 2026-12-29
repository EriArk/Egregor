# Standalone Egregore on Armada Linux

[Русский](ARMADA_RU.md)

## Install or move from the old Daily launcher

Download [Launcher 2.2 for Armada ARM64](https://abysstail.art/downloads/egregore/Egregore-Launcher-Armada-aarch64.tar.gz) (2.9 MB).
Build 67 needs about 574 MB on first install or 160 MB from build 66.
Allow 1.5 GiB free for installation.
Future launches install signed game updates automatically by default.

**No window or a missing `libcrypto.so.3` error?** An affected launcher
cannot download its own fix. Download the new archive once. Extract it into
a fresh folder, including `lib/`, and install over the existing managed
installation. Keep your game, saves and keyring. No system package changes
are needed. The new setup window shows **2.2** at the bottom.

Already installed the full build 64? Use **Apps → Egregore** to check for
updates. Enable **Download updates automatically** once in the older launcher
to keep it and its offline repair files.
For an old Daily installation, use your original Armada account.

1. Close the game and the old launcher. Leave the old installation in place.
2. Extract the **entire** archive in your home folder, for example with Ark.
   Open the extracted Egregore folder. Run **Install Egregore**. If necessary,
   enable execution in Properties → Permissions. No administrator rights are needed.
3. Keep the suggested folder and select **Install**. If setup recognises
   your installation, select **Update launcher** or **Reinstall launcher**.
   Wait for **Play**.
   If you close setup during a download, run **Install Egregore** again
   and select the same folder. Verified blocks are reused.
   Future launches use **Apps → Egregore**. Signing in and online services
   still require a connection.

The default destination is `~/.local/opt/egregore-arm64/managed`. Only a
recognised Daily shortcut switches, after the game is verified. If a custom
entry is left in place, open `launcher/egregore-launcher` in that folder.
Keep `current`, the old game directory, your keyring and both save directories.
Use **Verify and repair** in launcher settings. The small launcher downloads
missing blocks. The full package also supports offline repair of its bundled
game. The launcher accepts later signed builds from the Armada channel
when published. A server outage leaves the installed game available.

To uninstall even when the installed launcher cannot open, run **Install
Egregore** again, select the existing game folder, choose **Uninstall game**
and confirm the location. This works offline. You can also use **Uninstall
Egregore** in launcher settings. Your pilot and saves are retained.
Unchanged migrated Daily shortcuts are restored. The old
`~/.local/opt/egregore-arm64/current/launch` can also start Daily directly.
Returning to an older binary does not roll back your saves.

This build uses Armada's system Qt 6 and Qt6Keychain. Launcher 2.2
provides OpenSSL 3 to setup, the installed launcher and the game. Starting
with build 65, Egregore includes its own ARM64 networking and voice modules.
It is independent of Ship Home and OS updates.

## Build the network launcher

The [launcher source](https://abysstail.art/downloads/egregore/sources/egregore-launcher-2.2.tar.gz)
can be built independently. On AArch64 Linux, install Python 3, a C++20
compiler, pkg-config, Qt 6 development packages for Widgets and Network,
OpenSSL 3 with headers and binutils. Set `EGREGORE_ARMADA_OPENSSL` to
a directory containing regular files `libcrypto.so.3`, `libssl.so.3`,
`copyright` and `Apache-2.0.txt`. Use a matching, verified ARM64 pair
with its copyright notice and the Apache 2.0 license. The 2.2 release uses
Ubuntu Noble arm64 libssl3t64 3.0.13-0ubuntu3.18 (glibc 2.38 or later).
The SHA256 of the .deb is
`c32cf1b23fd72bce119ddd73f742cbc988fab9cb72d183b6838f53e022eb0e61`.
For a new release use the current security update and test both binaries
without a system copy of OpenSSL 3. The two libraries and notices are
included in the launcher's file inventory. This applies to offline builds too.
In `experiences/egregore-linux` run the following with clean directories.

```sh
python3 -B bootstrap/build.py --armada --work "$HOME/egregore-build/obj" --out "$HOME/egregore-build/installer"
```

The archive is `Egregore-Launcher-Armada-aarch64.tar.gz`. It excludes the
game, uses the system Qt libraries and checks the live catalog with
`bootstrap/armada.pub`. To export matching launcher source from a checkout
use `python3 -B bootstrap/source_archive.py HEAD "$SOURCE_DIR" --launchers`.

## Build the full installer

After building the game [as below](#build-the-game-for-the-signed-armada-channel),
run this from `experiences/egregore-linux` with an ARM64 Qt toolchain. Use a
separate build directory for each target. Use a fresh output directory.

```sh
python3 -B bootstrap/build.py --armada --offline-game "$PAYLOAD" \
  --work "$ARM_LAUNCHER_BUILD" --out "$INSTALLER_OUTPUT"
```

For an official release, add `--offline-index "$SIGNED_INDEX"`. The packager
rebuilds all blocks, checks the signed payload against the compiled tree and
verifies the signature with [armada.pub](../bootstrap/armada.pub). Use that
same index for the embedded game and the live channel. Keep the private key
on the signing host. Local builds without that option use a disposable key
for one pinned offline index only. Downloads from `v1/armada-aarch64/` always
require the Armada release signature. A newer verified game takes precedence
over an older bundle. Use a higher build number for the next update.
Without `--offline-game`, the launcher requires a live feed. Building is local.

## Legacy Daily playtests on Odin 2

These notes describe the earlier loose installation with a separate
Godot runtime. The retired Daily channel cannot update it automatically.

After each tested batch on main, stage the standalone game in a fresh sibling
directory named `dev-<short commit>`. Keep the public build number, launcher
and signed feed unchanged. Rebuild the native binaries whenever their inputs
change. Verify the staged files, runtime links and libraries before switching
`current`. If the game is running, wait for the player to close it. Keep the
previous target for rollback and leave launch to the player.

Open **Apps → Egregore**. The launcher still displays the last Daily number.
The active directory identifies the test revision until a newer signed Daily
replaces it. Check the files and build marker before reusing any old target.

### Stage a legacy update

Build the CMake targets `egregore` and `egregore-launcher` for Linux AArch64 using the matching Qt
development kit, OpenSSL 3 and Qt6Keychain. Use the same checkout for the
host and a clean Linux Daily stage. Never stage a live user directory.

```sh
python3 experiences/egregore-linux/armada/stage.py "$linux_stage" "$arm_build/egregore" "$empty_destination"
```

Transfer the result to a new directory under `~/.local/opt/egregore-arm64`.
Verify its checksum and run the following in the new directory on the handheld.

```sh
set -eu
ln -s "$HOME/.local/share/octofox/runtimes/godot-4.7.2/godot" godot
ln -s "$HOME/.local/share/TrainerOS/platform/records" records
test -x godot
test -x records/venv/bin/python
test -f records/secure-channel.py
ldd -r ./egregore
```

Check for missing libraries and unresolved symbols. Switch the sibling
`current` symlink atomically after closing the game. Keep the previous
directory for rollback. The user desktop entry `art.abysstail.Egregore.desktop`
points to the absolute path of `current/launch` and uses `egregore.svg`.
The compatibility action passes `--compatibility`. The launcher checks the ARM-specific record at startup and preserves the runtime links. The first preview requires a one-time launcher bootstrap. OS OTA and Ship Home use
independent install paths.

Keep `~/.local/share/Egregore` and `~/.local/share/egregore-game` intact.
The first is the host profile and the second holds game data. Ship Home uses
`~/.local/share/octofox-ship-home`. Sign in through Fluxer on first use.
Never include a user session, account credential or save in a build.

## Build the game for the signed Armada channel

Run from `experiences/egregore-linux` in a clean build environment with
Python 3.12+ and the [desktop export inputs](../DESKTOP_BUILD.md#inputs).
Set `GODOT_EDITOR` to the native Godot 4.7.2 editor. Extract
`templates/version.txt` and `templates/linux_release.arm64` from the matching
official archive and point `TEMPLATES` at that `templates` directory.
Prepare the Qt source copy with the build machine's Python and the target's
Qt version on the pkg-config path. On Qt 6.4 this applies the same byte
conversion used for the desktop release. Build with CMake 3.24+, Ninja,
Qt 6.4+, Qt6Keychain and OpenSSL 3. For a cross build, supply an AArch64
CMake toolchain with the matching host Qt tools, and put the **build
machine's** native `egregore_avatar_pack` in `ARM_BUILD`. The two tools can
be built together on a native ARM64 machine. Use new directories outside
the checkout for `ARM_SRC`, `ARM_BUILD` and `PAYLOAD`.

```sh
python3 -B -c 'import pathlib,sys; from tools.build_portable import prepare; prepare(pathlib.Path(sys.argv[1]))' "$ARM_SRC"
cmake -S "$ARM_SRC/experiences/egregore-linux" -B "$ARM_BUILD" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON
cmake --build "$ARM_BUILD" --parallel 2 --target egregore egregore_avatar_pack
python3 -B package.py --build "$ARM_BUILD" --engine "$GODOT_EDITOR" \
  --armada-templates "$TEMPLATES" --dest "$PAYLOAD"
python3 -B bootstrap/pack.py "$PAYLOAD" --target armada-aarch64 \
  --build "$(cat updates/build.txt)" --check
```

The output includes `egregore`, the ARM64 release player `godot`, a Mobile
`godot.pck` with the standalone title and news, the avatar pack and notices.
The launcher is built separately. Skip `armada/stage.py` and the desktop
library bundler for this channel. No runtime symlinks are needed. Armada
provides `TrainerOS/platform/records` and `traineros-voice` under
`${XDG_DATA_HOME:-$HOME/.local/share}`, plus the system worker
`/var/opt/traineros/integrations/fluxer-voice.py`.

For local signing, use a fresh channel directory, an increasing build number
and an Ed25519 key outside the source, payload and channel directories.
This writes the signed index and objects locally.

```sh
python3 -B bootstrap/pack.py "$PAYLOAD" "$NEW_CHANNEL_DIR" --target armada-aarch64 \
  --build "$BUILD" --signing-key "$PRIVATE_KEY"
```

Run `python3 -B armada/test_package.py` for offline staging checks with
stand-ins for the native tools and `python3 -B bootstrap/tests/test_pack.py`
for architecture and signature checks with a temporary key.
