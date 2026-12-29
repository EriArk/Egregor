# Egregore desktop launcher

The standalone launcher is distributed at [AbyssTail](https://abysstail.art/projects/egregore).
The PC client uses the same Fluxer account and save locations as earlier builds.
The desktop package installs for the current user. A new game install needs a writable local
directory, internet access, and about 2.2 GiB of free space. Keep extra space for subsequent
updates. First sign-in requires a Fluxer account.

## Install

**Updating PC build 62 or 63.** Close the game and the old launcher. Download
[PC launcher 2.3](https://abysstail.art/projects/egregore#install) once and select the
same installation folder, the one containing `launcher` and `runtime`. Keep
both directories in place. Setup checks the existing files and downloads the
missing parts of the current build. Later updates use the new launcher. Launcher 1.0 stays
on its original channel at build 63. For the older Daily distribution, keep
that copy and use the suggested empty folder instead.

- Armada ARM64. Download the [launcher](https://abysstail.art/downloads/egregore/Egregore-Launcher-Armada-aarch64.tar.gz), extract the entire archive and run **Install Egregore**. Keep the old Daily installation and use the suggested folder. The launcher downloads and verifies the game. Follow [Armada setup and recovery](../armada/README.md) or [инструкция на русском](../armada/ARMADA_RU.md).
- Windows 10 or 11 x64. Run Egregore-Setup-x64.exe. The installer unpacks only the launcher into a temporary folder, then lets you choose the game directory and desktop shortcut. The default is %LOCALAPPDATA%/Programs/Egregore.
- Linux x86-64. Extract Egregore-Launcher-Linux-x86_64.tar.gz, open the Egregore folder and run **Install Egregore**. From a terminal use `./"Install Egregore"`. Keep the accompanying libraries and artwork together until setup finishes. The default is ~/Games/Egregore. Use an executable filesystem. The reference environment is Debian 12 with X11, Mesa or a working vendor driver, CA certificates, D-Bus and a Secret Service keyring. Your desktop may request that you allow launching a new shortcut.

On all three platforms, setup starts the first download. Launch from the app menu or desktop.
Launchers from 2.1 onward check for signed game updates at startup, download the missing blocks and install
the update by default. Turn off **Download updates automatically** in Settings to choose when to
apply updates. Reinstalling the launcher preserves your choice. On 2.0, enable the same option once.
Game updates do not replace the launcher. Settings also offer repair, manual checks, compatibility
mode and removal. Pausing or closing the launcher retains already checked blocks. While an older verified build remains playable, you can choose it
during a network outage. The optional compatibility mode uses OpenGL.

**Run setup again** (2.3 for PC, 2.2 for Armada) to manage an existing installation. It looks
for a recognised launcher inventory in the last selected or default folder.
Select the folder containing `launcher` and `runtime` if you moved the game.
**Update launcher** or **Reinstall launcher** checks and replaces the
launcher, then checks your game. **Uninstall game** works offline even if
the old launcher cannot start. Check the displayed location before confirming.
Your pilot and saved games are stored separately and are retained.
Setup removes shortcuts that point to this copy even if its executable is missing.
It leaves shortcuts to other installations in place.
You can also uninstall from launcher settings or Windows installed apps.

## Build

Use the source of the matching release. Start in experiences/egregore-linux. Review
[client and runtime dependencies](../DESKTOP_BUILD.md) and the
[Windows toolchain](../windows/README.md). A clean work directory is needed per target.
The Linux build also uses OpenSSL headers, pkg-config, patchelf and the Debian 12 Qt plugin set.
For Windows, use the UCRT64 libraries from the game build, a POSIX-threaded MinGW-w64 C++20
compiler and Unicode NSIS. Put the matching tools on PATH. The GUI uses unmodified shared Qt
libraries. All C++ source and the launcher artwork are included. Each target
uses its own public key to verify update catalogs. Windows Setup itself has
no Authenticode signature. Compare the installer with [the published checksums](https://abysstail.art/downloads/egregore/SHA256SUMS).

~~~sh
python3 -B bootstrap/build.py --work "$WORK/linux-objects" --out "$WORK/linux-launcher"
CXX=x86_64-w64-mingw32-g++-posix python3 -B bootstrap/build.py \
  --work "$WORK/windows-objects" --ucrt "$UCRT64" --out "$WORK/windows-launcher"
~~~

The launcher includes [its own notice](DELIVERY.txt). Keep the original
[runtime notice](runtime-notice/DELIVERY.txt) with the game files. Its 1.0
label identifies the reused desktop runtime. Build 66 updates the game pack
on both platforms and retains the host from build 65. Before packing and signing,
copy the runtime notice into each game directory.

~~~sh
cp bootstrap/runtime-notice/DELIVERY.txt "$WORK/linux-game/"
cp bootstrap/runtime-notice/DELIVERY.txt "$WORK/windows-game/"
~~~

For a local client run the built **egregore** or **egregore.exe** from the game directory.
A locally rebuilt client needs no publishing credentials. To test your own update service, use
your own HTTPS origin in engine.cpp, supply the matching Ed25519 public key in
`desktop-linux-v2.pub` or `desktop-windows-v2.pub`, use a separate installation root and
rebuild the launcher. Keep the signing key outside all client and source directories.
See [engine documentation](ENGINE.md) for packaging, recovery and loopback tests.

## Runtime boundaries

- The shell never overwrites a foreign installation. An existing launcher can be replaced by running
  setup in the same directory. Its game, profile and preferences stay separate.
- launcher/ contains the native GUI, shared libraries and resources. launcher.files is the local setup
  inventory. runtime/ contains the verified game and its caches. Never place personal files in either.
- During play the launcher keeps its directory and engine locks. The host runs with --managed.
  Exit 72 requests a title restart. Exit 74 selects the compatibility renderer for that session.
  Neither hands control back to the updater while a game process still needs the old files.
- The UI reads the device language on first use and stores its own override separately. It never
  edits the game's language, sign-in, settings or Start menu.
- For distribution publish all objects first. Verify them over HTTPS, then replace each index atomically.
  Keep already published objects available for interrupted transfers. A build number identifies one
  signed catalog per platform. Never reuse that number for replacement bytes.
- Publish the matching source and runtime notices with each release. The source link is also in the
  launcher footer. See [delivery notices](DELIVERY.txt) and the component-specific licenses.

## Corresponding source

Run the following from a checkout at the approved client revision. This command
uses the repository's export attributes. It excludes separate model geometry.
Use the installed avatar resource directory as described in [the client build](../DESKTOP_BUILD.md).

~~~sh
python3 -B bootstrap/source_archive.py HEAD "$WORK/source-output"
~~~
