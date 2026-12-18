# Standalone Egregore on Armada Linux

This is a local native AArch64 build. It uses its own title, SDK host,
OctoFox sign-in and save directory. It can open from Apps or the KDE desktop
without starting Ship Home. An existing Godot 4.7.2 runtime and the platform
record helper are required. Daily 44 adds the signed Egregore-Armada-aarch64.tar.gz update. The desktop Linux tarball is x86-64.

## Local playtests on Odin 2

After each tested batch on main, stage the standalone game in a fresh sibling
directory named `dev-<short commit>`. Keep the public build number, launcher
and signed feed unchanged. Rebuild the native binaries whenever their inputs
change. Verify the staged files, runtime links and libraries before switching
`current`. If the game is running, wait for the player to close it. Keep the
previous target for rollback and leave launch to the player.

Open **Apps → Egregore**. The launcher still displays the last Daily number.
The active directory identifies the test revision until a newer signed Daily
replaces it. Check the files and build marker before reusing any old target.

## Stage an update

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
