# Native development

OctoFox OS is a C++20 / Qt Quick handheld shell on ArmadaOS. Development builds
also run as an ordinary application; building the source does not install an
Armada image, configure emulators or replace the desktop session.

Start with [the documentation index](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/README.md), [current tasks](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/CURRENT_TASKS.md)
and [engineering workflow](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/DEVELOPMENT_WORKFLOW.md).

## Dependencies

The authoritative list is [CMakeLists.txt](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/CMakeLists.txt):

- CMake 3.24+, a C++20 compiler and Ninja (recommended).
- Qt 6.4+: Core, Gui, Qml, Quick, Sql, Network, Xml, Multimedia, WebSockets and
  Concurrent; Qt Test when `BUILD_TESTING=ON`.
- Linux Files: Qt Widgets, pkg-config, GIO (`gio-2.0`) and libfm-qt6 development library.
- Browser: matching Qt WebEngine Quick 6.9+; without it the build explicitly lacks
  the embedded browser. See [runtime packaging](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/packaging/linux/BROWSER_RUNTIME.md).
- Avatar preview: matching Qt Quick 3D, Quick Timeline, AssetUtils and the Assimp
  importer plugins/dependencies. The shared GLB service is independent of the
  preview renderer; see [the avatar contract](../sdk/AVATAR.md).
  Normal builds require these development modules at configure time. An explicitly
  reduced development build may set `-DTRAINER_AVATAR_PREVIEW=OFF`; this emits a
  warning and must not be delivered as the complete shell. A missing dependency
  no longer silently replaces the player's character with an emblem.
- Qt6Keychain and a working platform keychain for real account credentials.
- OpenSSL 3 Crypto and SDL2 2.0.14+, including development headers/CMake packages.
- PS2 ZSO identity helper: system liblz4 (`lz4-libs` on Fedora, `liblz4-1`
  on Debian). It is dynamically loaded by the isolated Python reader;
  missing library rejects ZSO without changing other disc routes.
- libarchive headers and runtime library for the PC archive importer and bounded ZIP/7z cartridge reading
  (checked 3.8.7). Fedora: `libarchive-devel` in the builder and `libarchive` at
  runtime; MSYS2 UCRT64: `mingw-w64-ucrt-x86_64-libarchive`. Keep its dependent
  codecs with the host package; linking a Windows build is not ARM64 delivery.
- The QSQLITE driver and Qt Quick, Controls, Window, Shapes, QML WorkerScript/Models and
  QtMultimedia runtime modules. Use one matching Qt/compiler ABI.
- ffmpeg for the generated-video preview test; working multimedia backend/plugins
  and a graphical session for checks that decode and present video.

Package names depend on the build host. The checked Fedora 44 ARM64 builder uses
`qt6-qtwebengine-devel`, `libfm-qt-devel` and `glib2-devel` in addition to the
existing Qt/SDL/OpenSSL toolchain. Install development dependencies in the builder.
The avatar renderer additionally needs `qt6-qtquick3d-devel` and
`qt6-qtquicktimeline-devel` at the matching Qt version. The handheld runtime needs
`qt6-qtquick3d`, `qt6-qtquicktimeline` and their package dependencies, including
the AssetUtils QML module and Assimp importer. A successful CMake configuration
does not establish that those runtime plugins were deployed; open a real GLB in
the profile and wardrobe on each target device.
Do not mutate the handheld host merely to compile. A complete fresh-machine build
remains #117; the old Ubuntu command did not cover Files/Browser and was removed.

## Build and run on Linux

```sh
git clone https://github.com/EriArk/OctoFox-OS.git
cd OctoFox-OS
cmake -S . -B build/native -G Ninja -DCMAKE_BUILD_TYPE=Debug -DBUILD_TESTING=ON
cmake --build build/native --parallel 2
./build/native/traineros --windowed --data-dir "$PWD/build/dev-data"
```

Use a disposable data directory while developing. The source checkout does not
contain the owner's library, credentials, saves or private artwork. `--ephemeral` selects
the development fixture instead of persistent personal data; it is not evidence
of a live account, supported save or working multiplayer connection.

On Linux with X11 or Xwayland, install the build with `cmake --install` and add
`--desktop-apps` to run Ship Home and desktop applications from the shell.
The desktop compositor handles window switching and the controller stays
available to the game. Install the Ship Home desktop entry with
`experiences/ship-home/install-dev.py --godot /absolute/path/to/godot`.
Crates uses native packages for the host architecture and the current Trainer.

Omit `--windowed` to request fullscreen in the existing graphical session.
Supply `-DCMAKE_PREFIX_PATH=/path/to/qt` if Qt is outside the system prefix.
Build natively on ARM64 or use a proper toolchain/sysroot; a Windows executable
cannot run on ArmadaOS.

## Verification

```sh
ctest --test-dir build/native -N
ctest --test-dir build/native --output-on-failure
```

Use the actual CTest inventory rather than historical test counts. For a bounded
change, run the relevant tests; broader input/storage/lifecycle changes warrant
the affected wider suite. Some QML tests configure offscreen/software rendering,
while media/platform tests have their own environment requirements. Host checks
do not establish handheld GPU, physical input, microphone or internet acceptance.
Never point automated tests at personal game saves or the normal data directory.

GitHub Actions is disabled by owner decision. There are no automatic or manual
Actions workflows to run. Use local/native checks and record their exact scope.
Documentation-only changes need content/link/diff checks, not emulator tests.

## Windows development

The established host toolchain is MSYS2 UCRT64 GCC with matching UCRT64 Qt/SDL.
Do not mix those libraries with an MSVC Qt installation. Example after installing
the matching dependencies (adjust the MSYS2 location):

SVG icons require the matching `mingw-w64-ucrt-x86_64-qt6-svg` runtime package,
including its image-format plugin. Qt Base alone builds the app but cannot render
those icons; keep QtSvg and the rest of Qt on the same version/toolchain.

```powershell
$env:PATH = "C:\msys64\ucrt64\bin;$env:PATH"
cmake -S . -B build/native -G Ninja -DCMAKE_BUILD_TYPE=Debug -DCMAKE_PREFIX_PATH=C:/msys64/ucrt64 -DCMAKE_CXX_COMPILER=C:/msys64/ucrt64/bin/g++.exe
cmake --build build/native --parallel 2
./build/native/traineros.exe --windowed --data-dir ./build/dev-data
```

## Current application boundaries

Five primaries: Home / Games / GameHub / Social / Apps. Returning to a primary
restores its place. Ordinary launch prepares a supported binding and starts the
game; a missing dependency is an explicit preparation error, not an editor.
Home owns current-game options; Start owns system widgets/actions. Minimize keeps
the same process; explicit Exit owns fresh capture and applicable save confirmation.
Game-specific capabilities require exact adapters; ordinary launch does not.
See [product contract](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/PRODUCT_SPEC.md) and [architecture](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/ARCHITECTURE.md).

## Handheld deployment

Prepared Flip 2 and Odin 2 installations have device evidence; this is not a
claim of a finished public image or a universal installer. Read the dated
[session installation/recovery record](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/SESSION_PROTOTYPE.md),
[first-run behavior](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/FIRST_RUN.md) and [startup acceptance](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/STARTUP_EXPERIENCE_AUDIT.md)
before reviewing privileged helpers under `packaging/`. Preserve the existing
session, emulators, account settings and saves. Do not run every installer script
as a substitute for understanding its target and rollback.

New work follows the current task register, not the archived prototype's next steps.

## Dedicated desktop target — 30 November 2026

The existing --desktop-apps option above remains useful for development/compatibility in another Linux session. It is **not** the agreed final desktop experience. See [OctoFox Desktop session and unified settings specification (RU)](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/OCTOFOX_DESKTOP_SESSION_RU.md): independent display-manager login, a selected Wayland compositor, real Workspace/Overlay windows, same adaptive shell and system settings across modes, verified distro/GPU support. Keep the existing Gamescope/Armada integration and recovery; the design does not certify a new installer or build.
