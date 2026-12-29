# Egregore desktop delivery

The Windows and Linux launcher includes its own runtime, artwork and a public
Ed25519 key. The game is downloaded into the folder selected by the player.
The desktop channel is separate from the OctoFox OS Ship Home channel and
does not use developer accounts. Game account checks, save paths and pilot
identity remain the responsibility of the game.

## Packaging and activation

Pass the standalone compiled game directory for one platform to `pack.py`.
For [Armada](../armada/README.md) use `--target armada-aarch64`. Both
executables must be Linux AArch64. The offline installer checks a pinned
catalog before using bundled blocks, including during repair. The updater
uses the separate `armada.pub` for network content.

| Platform | Update path under `https://abysstail.art/downloads/egregore/` | Verification key |
| --- | --- | --- |
| Linux x86-64 launcher 2.x | `v2/linux-x86_64/` | `desktop-linux-v2.pub` |
| Windows x64 launcher 2.x | `v2/windows-x86_64/` | `desktop-windows-v2.pub` |
| Armada ARM64 | `v1/armada-aarch64/` | `armada.pub` |

Keep the previous x86-64 `v1` catalogs and objects at build 63 for launcher
1.0. Launcher 2.x accepts `desktop.pub` only for installed build 62 or 63
slot indexes. It checks the files again before offline play or block reuse.
Only a current platform signature on build 64 or later can authorize a
desktop network update or a cached `latest.json`. The local folder markers,
catalog format, game identity and save locations stay the same. Players
install the PC launcher 2.3 once in the existing managed installation folder.
Launchers from 2.1 onward start in automatic mode unless the player explicitly disabled it.
The first game download still runs in an empty installation. An existing slot
keeps the saved choice even when setup opens the launcher again.

On PC the packer expects the x86-64 entry point `egregore.exe` or `egregore`,
the matching Godot player and `godot.pck` at its side, runtime dependencies
and notices. Use a staging directory without links. The packer refuses
unsafe names, common development files and uncompiled first-party workers.
Two vendor C files read by Autobahn at runtime are explicitly allowed.
The publisher must independently review the staged content, licenses and
contents of the Godot export.

```sh
python3 -B pack.py "$PAYLOAD" --check
python3 -B pack.py "$PAYLOAD" "$NEW_CHANNEL_DIR" --build "$BUILD" --signing-key "$PRIVATE_KEY"
```

Use a new output directory and keep the signing key outside source, staging
and upload directories. The public PEM supplied to `Engine` must be the
counterpart of the signing key. Use a new, strictly increasing build number
for each changed release. The first desktop v2 build is 64. Signing never
uploads files.

Publish the contents of `$NEW_CHANNEL_DIR` at the platform path in the
table above. Upload all `objects/` first. Check hashes
and serve each object as a regular binary file with HTTP 200, no redirects
and no transformations. Install `index.json` by atomic replacement only
after objects are reachable. The index should bypass caches. Content-hashed
objects can be cached indefinitely. Keep objects referenced by unfinished
downloads available. If a release needs rollback, sign the previous files
under a higher build number.

## Engine contract

Use `Engine` and `engine.h` with Qt 6 Core and Network, C++20, OpenSSL 3
or later and a working Qt TLS backend. Connect `changed` on the owning
event thread, call `check()` when opening the launcher and offer `install()`
for a fresh download or upgrade. The same operation resumes after `cancel()`.
`repair()` rechecks installed files before obtaining damaged or missing blocks.
A healthy up-to-date install does not trigger another game download.

Use `doneBytes / progressBytes` only during the current progress phase.
`downloadBytes` accounts for objects missing at the beginning of the transfer.
`totalBytes` is installed content size and `requiredFreeBytes` includes the new
slot, missing objects and working room. A negative `freeBytes` means that
filesystem capacity could not be measured. Machine-readable `code` values are
`busy`, `folder`, `signature`, `manifest`, `rollback`, `network`, `timeout`,
`space`, `io` and `corrupt`.

Start the game only when `playable` is true and `busy` is false. Use
`executable()` directly, with `directory()` as its working directory. Desktop
uses its separate application runtime. Armada 2.2 prepends the installed
`launcher/lib` directory to the game host's library search path so existing
builds can use OpenSSL 3. The host clears this override before starting Godot.
On Armada the index request permits 20 seconds idle and 30 seconds total
to accommodate a cold TLS handshake. A valid local game can be played
offline. The engine holds its cross-process lock from the first check to
destruction or uninstall. Keep it alive and disable install, repair and
uninstall while a game child is running. Wait for `Idle` after calling
`uninstall()` before removing the launcher itself.

## Local layout and recovery

The launcher claims only an empty `runtime` directory or a directory with
its own platform marker. The signed catalog includes all approved relative
paths, file roles, sizes, full SHA-256 digests and block order. Each object
is at most 4 MiB. Small files are grouped to avoid thousands of requests.
The launcher rejects redirects, invalid signatures, conflicting builds,
downgrades, unsafe paths, link traversal and unexpected executable-directory
contents. Installation needs no archive extractor or downloaded installer.

A completed object goes into `runtime/objects` atomically. Cancellation or a
lost connection preserves those objects, so at most the in-flight transfers
need to be repeated. Matching blocks in the installed game also count
toward a new build. The engine assembles an inactive version under
`runtime/versions`, verifies the finished files on disk and only then switches
`runtime/current` atomically. The previous slot survives the switch.
Uninstall only targets launcher-managed data enumerated by signed manifests
and the launcher's cache. Player profiles and saves live elsewhere.

## Verification

Run the isolated Linux tests with a disk-backed temporary directory,
Python 3.11+, OpenSSL CLI, CMake and the native Qt dependencies.

```sh
cmake -S tests -B "$PC_SCRATCH/bootstrap-test" -DCMAKE_BUILD_TYPE=Release
cmake --build "$PC_SCRATCH/bootstrap-test" --parallel 2
ctest --test-dir "$PC_SCRATCH/bootstrap-test" --output-on-failure
python3 -B tests/rehearsal.py "$PC_SCRATCH/bootstrap-test/egregore_engine_probe" "$PAYLOAD" --build 64
```

The test target alone enables `EGREGORE_ENGINE_TEST`. It accepts only
HTTPS loopback origins and uses temporary test signing keys and temporary
TLS certificates. Keep it out of release packages. For Windows checks use
the cross-built probe with its own Qt DLLs and TLS plugin, an isolated Wine
prefix with the standard Z drive mapping, and add `--wine` to the rehearsal.
The full-package rehearsal compares every installed file, confirms offline
availability, damages one PCK block, validates the single-object repair
and checks removal. Gameplay and real-device acceptance are separate checks.
