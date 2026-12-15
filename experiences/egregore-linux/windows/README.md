# Egregore desktop test builds

The two platforms share the title, ship, account bridge and launcher's
update policy. The Windows build is native x86-64. Only the build lab uses
Wine. No OctoFox OS shell, emulators or existing user profile are bundled.

## Build the installer on Linux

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

## Signed test channel

Build 1 is the baseline. The signed index contains no public binaries.
A higher build is offered only after a maintainer completes these steps.

1. Increase `updates/build.txt` once for both targets. Capture a new 16:9
   gameplay screenshot of the feature in this build. Save it as
   `updates/news/N.jpg` (960 × 540, at most 512 KiB). Write
   `updates/news/N.json` with a short `title` (34 characters) and a `lines`
   array of two or three plain-language changes (70 characters each).
   See build 23. Mention what players can now do and where to find it.
   Rebuild both packages. Keep release names exactly as in the signing script.
   Check the card on the title screen with F2 or Y. Include both files in
   the source commit and verify that the image is available from main
   before publishing the signed index. Keep earlier images in place.
2. Verify both builds, source revision, licenses and distribution scope.
   When authorized, attach the artifacts to the OctoFox-OS GitHub release
   tagged `egregore-test-N`, replacing N with the integer in the file.
   Both assets must be accessible to testers without GitHub credentials.
3. Run `python3 updates/sign.py --windows /path/Egregore-Setup-x64.exe --linux /path/Egregore-Linux-x86_64.tar.gz`
   from the parent directory. Use the dedicated offline Ed25519 key
   (`--key` overrides its location). Back it up separately. Keep it out
   of the repository, release files and test fixtures.
4. Check the signature against `updates/testing.pub`, inspect the diff,
   and publish `updates/testing.json` on main after the assets are live.
   Restore a known good version with a higher number if necessary.

The launcher checks the index before starting the game, verifies the
Ed25519 signature, and streams the matching package through a size limit
and SHA-256 verification. It permits an offline start or a skipped download.
Windows installs into the next slot via `/S /UPDATE` and launches the host.
Linux extracts beside the existing installation and restores the previous
folder on a failed switch or process start. Before switching it checks the
extracted build marker against the signed version and checks the title
scene, script, transit scene and executables. This signature applies to launcher
updates. The private baseline installer has no Windows publisher certificate.

## Local acceptance

`tests/update.py <scratch> --port 18870 --windows <installer> --linux <archive>`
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
