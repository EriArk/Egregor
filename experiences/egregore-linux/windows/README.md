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

## Signed Daily channel

Accumulate changes on main. Publish **Daily** only when the owner asks for a release. Old launchers still need the same public key, wire name
`testing`, index `updates/testing.json` and tag prefix `egregore-test-`.
This is separate from OS OTA and Crates. A release is a GitHub prerelease
and never becomes the repository's default OS download.

1. On the maintainer PC use `bash updates/install-daily.sh` from the parent
   directory on initial setup and after changes to the publisher. This
   installs user units and a local copy of the uploader with the public
   key. Keep the private signing key in ~/.config/egregore-updates/testing.pem
   outside the checkout. The uploader requires gh access to this repo.
2. Increase `updates/build.txt` for both platforms. Include a gameplay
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
   Commit and push the reviewed, distributable source to main.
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
   disposable profiles and checks their contents. Without the explicit
   `--publish` flag no release is signed or queued. Use the following command
   only when the owner has requested publication.

```sh
bash "$EG/updates/package-daily.sh" --publish "$LINUX" "$PWD/dist" "$PWD/daily-$(cat "$EG/updates/build.txt")" "$ARMADA"
journalctl --user -u egregore-daily.service -n 25
```

The user service wakes on a signed pair and retries pending uploads every
ten minutes while the user manager is running. It resumes drafts, checks
both GitHub digests and public downloads, then advances the signed index
with the previous file SHA as a precondition. A failed pair leaves the
previous version available. Fetch and fast-forward main after publication.
For recovery use a higher build number with the known good source.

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
