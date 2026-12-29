# Desktop client build

Build in an isolated Linux x86-64 environment. Use this document for the
downloadable desktop client. See the [launcher build](bootstrap/README.md) for setup and source delivery. The existing
development, console and Armada commands do not produce a desktop release.

## Inputs

Use the source tree of the release, including the avatar pack, Qt and Godot
SDKs, client sources, local market bundle and pinned worker lock files.
Keep the original directory layout. No account or login state is required.

The Linux reference host is Debian 12 amd64 with GCC 12, Qt 6.4.2, OpenSSL 3
and QtKeychain. Install the following build dependencies in the build
environment. The Qt plugin set comes from the Debian Qt packages.

~~~sh
apt-get install --no-install-recommends \
  build-essential cmake ninja-build pkg-config libssl-dev qt6-base-dev \
  qt6-declarative-dev qt6-wayland qtkeychain-qt6-dev patchelf python3 \
  ca-certificates unzip curl
~~~

Use CPython 3.12 or newer for `package.py`. Debian's Python 3.11 can run
the native build and bundler. If necessary, run the export step in a
second compatible Linux userland with a newer Python and Qt libraries.
The compiled avatar packer must be runnable there.

Use the official Godot 4.7.2 stable Linux x86-64 editor and matching
non-Mono export templates. The SHA-256 of the editor executable is
`8d106cbe6144c2dc7e881d61d2429c1a8a76e6b22ef48bd5e48dcf934953f71e`.
Set `GODOT_EDITOR` to its absolute executable path, `TEMPLATES_TPZ` to
the official `Godot_v4.7.2-stable_export_templates.tpz` and `PYTHON` to
the Python 3.12+ executable. Use a new disk-backed directory for `WORK`.

Run the following commands from `experiences/egregore-linux`.

~~~sh
set -eu
mkdir -p "$WORK/tmp" "$WORK/profile" "$WORK/cache"
export TMPDIR="$WORK/tmp" TMP="$WORK/tmp" TEMP="$WORK/tmp"
export HOME="$WORK/profile" EGREGORE_TRANSPORT_CACHE="$WORK/cache"
export PYTHONDONTWRITEBYTECODE=1
unset OCTOFOX_CRATES_SOURCE OCTOFOX_BAZAAR_BUNDLE EGREGORE_TITLE OCTOFOX_DESKTOP_SESSION
printf '%s  %s\n' \
  f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011 \
  "$TEMPLATES_TPZ" | sha256sum -c -
unzip -q "$TEMPLATES_TPZ" -d "$WORK" templates/version.txt \
  templates/linux_release.x86_64 templates/windows_release_x86_64.exe
curl -fL 'https://codeload.github.com/astral-sh/python-build-standalone/tar.gz/refs/tags/20261211' \
  -o "$WORK/python-build-standalone-20261211.tar.gz"
~~~

The matching python-build-standalone source archive is also supplied in
`linux/upstream` in the third-party source download. The bundler checks
its SHA-256. It supplies the Python and native dependency notices.

## Character assets and the software archive

The archive contains the game and launcher source, the pack manifest and
the avatar packer. It follows the repository's export rules for artwork.
The original 3D models have their own licenses. To build from the software
archive, use the unchanged **avatar** directory of the corresponding game.
After installation, the slot name is in **runtime/current**. Set the path
below in the same shell in which you will run the build.

~~~sh
SLOT=$(cat "$INSTALL/runtime/current")
AVATAR="$INSTALL/runtime/versions/$SLOT/app/avatar"
test -f "$AVATAR/manifest.json"
~~~

This works with the runtime from either platform. With a complete checkout
and the separately licensed original assets you can omit the
--avatar-runtime option. The game host can also be rebuilt on its own and
run directly in a copy of the app directory. Never copy a profile or a
save into a build.

## Build and export

~~~sh
python3 -B tools/build_portable.py --build "$WORK/native" --jobs 2
"$PYTHON" -B package.py --engine "$GODOT_EDITOR" --build "$WORK/native" \
  --desktop-templates "$WORK/templates" --avatar-runtime "$AVATAR" --dest "$WORK/client"
python3 -B tools/bundle_linux.py --out "$WORK/client" --entry egregore \
  --python-build-source "$WORK/python-build-standalone-20261211.tar.gz"
cp bootstrap/runtime-notice/DELIVERY.txt "$WORK/client/"
python3 -B bootstrap/pack.py "$WORK/client" --check
~~~

The native build uses a copy of the host source and SDK. On Qt 6.4 it
materializes the exact frame prefix as a QByteArray because that Qt
release lacks the QByteArrayView overload. The workaround requires an
exact source match. The avatar packer decodes and compares each generated
geometry resource with the original input. CTest verifies offline pilot
admission, identity and save behavior using local fixtures.

The export step fetches only the interpreter and wheel inputs identified
by `transport.lock.json` and `voice.lock.json`. They can also be placed
in the cache before starting a network-isolated build. The step prepares
the PC-specific paths in a temporary copy, imports content, bakes coasts,
serializes and checks GPU shaders, and exports `godot.pck` with compiled
GDScript. It compiles all four first-party Python helpers with the
bundled CPython 3.13. Vendor Python libraries retain their own source
and notices. The Windows build reuses the same pack with the Windows
release template. See `windows/README.md` for the cross build.

The Linux bundler copies Qt, TLS and support libraries without modifying
them. The executable's run-time path points to the local `lib` directory.
Package names and versions are recorded in `runtime-licenses/sources.tsv`.
The OS supplies desktop services, display and graphics drivers, the audio
stack, fonts, trusted root certificates and a Secret Service keyring.

## Keeping update downloads small

For incremental releases the existing launcher reuses matching 4 MiB
blocks from the installed game. Adding one asset near the front of a
Godot export can shift every following block. To stabilize their positions,
use the previous verified pack from the same target family as a layout
reference. A clean build can skip this step. It produces the same resources.

~~~sh
python3 -B tools/test_reuse_pack.py
python3 -B tools/reuse_pack.py "$PREVIOUS/godot.pck" \
  "$WORK/client/godot.pck" "$WORK/candidate.pck"
~~~

The tool accepts standalone Godot 4.7.2 desktop or Armada packs. All
resource content, file names and directory entries come from the fresh
export. Free space is zeroed. The tool verifies each resource byte for
byte and keeps the original layout if transfer savings would be zero or
the extra padding would exceed 1 MiB. It writes to a new path only.

Compare the candidate against the fresh pack, launch it with the intended
engine and run the field checks below. For a release, place the tested
candidate at `godot.pck` in the staging directory before generating the
signed index. Keep the PC and Armada candidates separate. Ship the same
tested bytes for Linux x86-64 and Windows x86-64.

## Verification

Run the compiled player on a graphical display to check the command pipe.
The native host must receive the first frame while the title is active.
The editor flushes output differently and can hide a stalled Board ship
request. This check uses a disposable signed-out title and no account.

~~~sh
python3 -B tests/release_command_pipe.py "$WORK/client"
~~~

From a fresh test user, launch `"$WORK/client/egregore"` for the standard
renderer or add `--compatibility` for windowed OpenGL. The editor is not
required on the player's machine. The runtime and its pack must use the
same basename. Preserve `egregore-game` and the account and profile names
when testing upgrades.

For an isolated test of the actual exported scenes with the editor, run

~~~sh
export XDG_DATA_HOME="$WORK/test-data" EGREGORE_TEST_DIR="$WORK/test-data"
export XDG_CONFIG_HOME="$WORK/test-config" XDG_CACHE_HOME="$WORK/test-cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
for test in tests/offline_pilot.gd tests/title.gd tests/options.gd \
    ../ship-home/tests/wayfarer_living.gd
do
  "$GODOT_EDITOR" --headless --main-pack "$WORK/client/godot.pck" \
    --script "$PWD/$test"
done
"$WORK/client/records/python3" -I -B tests/voice_worker.py \
  "$WORK/client/records/field_voice.pyc"
"$WORK/client/records/python3" -I -B -c \
  'from twisted.internet import reactor, stdio, ssl; from wormhole import create; from wormhole.cli.public_relay import RENDEZVOUS_RELAY, TRANSIT_RELAY; from twisted.internet.endpoints import SSL4ClientEndpoint'
~~~

The PC launcher invokes `egregore --managed` with the installation as its
working directory. The launcher retains its installation lock until the
final child exits. An exit code of 72 asks the launcher to restart the
host with the same options. Code 74 requests a restart with
`--managed --compatibility`. A normal exit returns 0. The packed client
does not start the old Daily updater.
