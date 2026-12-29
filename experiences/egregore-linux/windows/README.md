# Egregore for Windows x86-64

For the current standalone desktop release see the [launcher](../bootstrap/README.md) and [game build](../DESKTOP_BUILD.md). The historical Daily installers and upload commands are retired.

The two platforms share the title, ship, account bridge and launcher's
update policy. The Windows build is native x86-64. Only the build lab uses
Wine. No OctoFox OS shell, emulators or existing user profile are bundled.

## Build the downloadable game

Work in a clean cross-build directory on disk. The examples below assume
`EG` points to `experiences/egregore-linux`, `NATIVE` to the native Qt
build with generated moc and resource files, `LINUX` to the compiled PC
staging directory and `TEMPLATES` to the matching verified Godot release
templates. Keep the templates' `version.txt` beside the Windows executable.
Use the UCRT64 SDK described below, a disposable Wine prefix and a display
such as Xvfb. Set the transport cache to the pinned packages if building
without network access.

```sh
JOBS=2 bash "$EG/windows/cross.sh" "$NATIVE" --pc
python3 -B "$EG/windows/stage.py" --pc --prefix "$PWD/ucrt64" \
  --linux "$LINUX" --bin "$PWD" --engine "$TEMPLATES/windows_release_x86_64.exe" \
  --out "$PWD/windows-x86_64"
cp "$EG/bootstrap/runtime-notice/DELIVERY.txt" "$PWD/windows-x86_64/"
python3 -B "$EG/bootstrap/pack.py" "$PWD/windows-x86_64" --check
```

The launcher starts `egregore.exe --managed` in the game directory, keeping
the installation lock while the game runs. Exit 72 asks it to restart in
the same mode. Exit 74 requests `--compatibility` for windowed OpenGL.
The engine reads `godot.pck` beside `godot.exe`. The bundled Windows
interpreter compiles the four application workers during staging. Third-party
packages keep their runtime modules and notices. Stage the separate launcher
with `python3 -B "$EG/windows/qt_runtime.py" --prefix "$PWD/ucrt64" --out "$LAUNCHER"`
after placing the launcher executable in its own clean directory.

Test the real payload with a fresh prefix and no SDK on the Windows path.
Check the first-run title and quit, the voice worker test, and a disconnected
pilot using the account test fixture in a separate test build. Exclude test
binaries, profiles, installers and signing material from the download tree.
Record exact runtime versions and matching source archives before release.

## Legacy developer installer on Linux

Use the Linux build steps in the parent README, keeping the native build
directory (including Qt's generated moc and resource files) and the clean
staging directory. The tested Qt versions use matching moc format 69.
Cross-build from a clean directory on a path without spaces. Put the
MSYS2 UCRT64 prefix at `$PWD/ucrt64`. Install the Qt6 base and declarative
packages, QtKeychain and OpenSSL with their runtime dependencies in that
prefix. The [Qt deployment guide](https://doc.qt.io/qt-6/windows-deployment.html)
describes the platform plugin layout. For this build the SDK was Qt 6.12.1,
the cross compiler was Debian MinGW-w64 GCC 15.2 POSIX targeting UCRT,
and the installer compiler was NSIS 3.13. Use the official Windows x64
Godot 4.7.2 standalone executable matching the importer. Keep release
artifacts outside the repository.

```sh
# EG is the absolute path to experiences/egregore-linux
# NATIVE is the CMake build directory, LINUX is the staged bundle
# ENGINE points to the extracted Godot_v4.7.2-stable_win64.exe
bash "$EG/windows/cross.sh" "$NATIVE"
python3 "$EG/windows/stage.py" --prefix ucrt64 --linux "$LINUX" \
  --bin "$PWD" --engine "$ENGINE" --out "$PWD/dist"
makensis "-DBUILD=$(cat "$EG/updates/build.txt")" "-DDIST=$PWD/dist" \
  "-DOUTPUT=$PWD/Egregore-Setup-x64.exe" "$EG/windows/setup.nsi"
```

Review the remaining OS imports. Test the installer in a clean account
without the SDK on PATH. It uses per-user version directories and ordinary
Start and desktop shortcuts. The app, engine, launcher, plugin DLLs,
runtime notices and protected avatar pack ship together. The Linux tarball
must have one top-level `Egregore/` directory including `.egregore-bundle`.
Use a dedicated installation directory since updates replace the bundle.

## Legacy signed Daily channel

This checkout produces developer builds that include readable game scripts.
Never place them in a public release, a public source archive or the old
systemd queue. Keep build numbers and the signed index unchanged during
local work. The launcher installed by Daily 61 uses its historical, public
read-only distribution endpoint. Changing repository visibility does not
grant those clients access to private releases.

1. Build and test locally from the private repository. A private release
   requires a separate explicit request from the owner. Only the maintainer
   uses GitHub credentials and the existing offline signing key, outside
   the checkout. There is no public release step.
2. For an authorized internal release, increase `updates/build.txt` for both platforms. Include a gameplay
   screenshot in `updates/news/N.jpg` (960 × 540, at most 512 KiB) and
   `updates/news/N.json` with a short title (34 characters) and two or
   three plain-language lines (70 characters each). Keep earlier images.
   Add the matching [daily-N.json](../../ship-home/data/i18n/daily-57.json)
   to the local catalog. Put the title first, then one row per line in the
   original order. Each row contains English, Russian, Simplified Chinese,
   Spanish, Brazilian Portuguese and Japanese. Both clients display the
   original card when an exact translation is unavailable. The signed feed
   stays unchanged. From egregore-linux run
   `python3 tools/languages.py --check-fonts` with FontTools. Rebuild missing
   glyphs with `python3 tools/languages.py --subset /path/to/NotoSansCJK-Regular.ttc`
   and recheck the staged package with
   `python3 tools/languages.py --game "$LINUX/game" --check-fonts`.
   Commit and push the reviewed source to the private main branch.
3. Stage the Linux directory first. In a Vulkan desktop session with the
   same Godot runtime as the build, run
   `python3 tools/bake_shaders.py "$LINUX" --avatar "$SHIP_TEST_DESCRIPTOR"`
   from the parent directory. Use a generated local sample pilot. This runs
   the isolated boarding test on Forward+ and Mobile. Only Godot Vulkan
   shader groups go into `game/.godot/shader_cache`. Pipeline caches stay
   on each machine. Start again from fresh staging if the game changes.
4. Stage Windows and an [Armada tree](../armada/README.md) in `$ARMADA`
   from that Linux bundle. Publishing verifies the three shader sets match.
   In the cross-build
   environment with Wine, a display and NSIS, replace the standalone makensis
   command with the normal release target below. Use a new output directory.
   This builds all three packages, tests the installer and packaged game under
   disposable profiles and checks their contents.

```sh
bash "$EG/updates/package-daily.sh" "$LINUX" "$PWD/dist" "$PWD/daily-$(cat "$EG/updates/build.txt")" "$ARMADA"
```

For an explicitly requested internal release only, pass
`--publish-private` before the paths. This checks the identity and privacy
of EriArk/Egregor, signs the staged files and verifies the private GitHub
asset metadata. It updates the private record only. Fetch and fast-forward
the private checkout after an upload. The legacy `--publish` option fails
before packaging. No user service is required.

The launcher checks the index before starting the game, verifies the
Ed25519 signature, and streams the matching package through a size limit
and SHA-256 verification. It permits an offline start or a skipped download.
Windows installs into the next slot via `/S /UPDATE` and launches the host.
Linux extracts beside the existing installation and restores the previous
folder on a failed switch or process start. Before switching it checks the
extracted build marker against the signed version and checks the title
scene, script, transit scene and executables. This signature applies to launcher
updates. The Windows installer has no Windows publisher certificate.

## Local acceptance

`tests/update.py <scratch> --port 18870 --windows <installer> --linux <archive> --armada <arm-archive>`
creates an isolated test public directory and a separate test key, replacing
the endpoints and public key in a temporary source copy. Compile that copy
as a build-0 launcher with `EGREGORE_BUILD=0` and use only in a disposable
installation. Serve only the generated `public` subdirectory on loopback.
Keep the test launcher and private fixtures out of both packages. Verify
boot, an upgrade while preserving bindings, refusal of a modified index
and damaged package, and uninstall with local data intact.


## First frame

Ship Home and standalone Egregore share a neutral boot frame. To refresh
it after changing the title scene, render the packaged game with an isolated
data directory. Inspect the PNG before replacing the shared asset.

```sh
XDG_DATA_HOME="$(mktemp -d)" EGREGORE_BOOT_PNG="$PWD/boot.png" \
  godot --windowed --resolution 1280x720 --path /path/to/Egregore/game \
  --script "$PWD/tests/boot_frame.gd"
```
