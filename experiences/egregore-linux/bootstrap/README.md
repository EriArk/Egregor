# Egregore desktop launcher

The standalone launcher is distributed at [AbyssTail](https://abysstail.art/projects/egregore).
The PC client uses the same Fluxer account and save locations as earlier builds.
The desktop package installs for the current user. A new game install needs a writable local
directory, internet access, and about 2.2 GiB of free space. Keep extra space for subsequent
updates. First sign-in requires a Fluxer account.

## Install

- Windows 10 or 11 x64. Run Egregore-Setup-x64.exe. The installer unpacks only the launcher into a temporary folder, then lets you choose the game directory and desktop shortcut. The default is %LOCALAPPDATA%/Programs/Egregore.
- Linux x86-64. Extract Egregore-Launcher-Linux-x86_64.tar.gz, open the Egregore folder and run **Install Egregore**. From a terminal use `./"Install Egregore"`. Keep the accompanying libraries and artwork together until setup finishes. The default is ~/Games/Egregore. Use an executable filesystem. The reference environment is Debian 12 with X11, Mesa or a working vendor driver, CA certificates, D-Bus and a Secret Service keyring. Your desktop may request that you allow launching a new shortcut.

Setup starts the first download. Launch from the app menu or desktop. Settings allow automatic
updates when opening the launcher, file repair, manual checks, compatibility mode and removal.
The regular startup check lets you choose when to apply an update. Pausing or closing the launcher
retains already checked blocks. While an older verified build remains playable, you can choose it
during a network outage. The optional compatibility mode uses OpenGL.
Remove Egregore from launcher settings or Windows installed apps. Game saves and accounts are
stored outside the installation and are retained.

## Build

Use the source of the matching release. Start in experiences/egregore-linux. Review
[client and runtime dependencies](../DESKTOP_BUILD.md) and the
[Windows toolchain](../windows/README.md). A clean work directory is needed per target.
The Linux build also uses OpenSSL headers, pkg-config, patchelf and the Debian 12 Qt plugin set.
For Windows, use the UCRT64 libraries from the game build, a POSIX-threaded MinGW-w64 C++20
compiler and Unicode NSIS. Put the matching tools on PATH. The GUI uses unmodified shared Qt
libraries. All C++ source and the launcher artwork are included. The supplied public key verifies
official release signatures.

~~~sh
python3 -B bootstrap/build.py --work "$WORK/linux-objects" --out "$WORK/linux-launcher"
CXX=x86_64-w64-mingw32-g++-posix python3 -B bootstrap/build.py \
  --work "$WORK/windows-objects" --ucrt "$UCRT64" --out "$WORK/windows-launcher"
~~~

For the build 62 game package include the release notice in both final client trees
after platform packaging, before packing and signing.

~~~sh
cp bootstrap/DELIVERY.txt "$WORK/linux-game/"
cp bootstrap/DELIVERY.txt "$WORK/windows-game/"
~~~

For a local client run the built **egregore** or **egregore.exe** from the game directory.
A locally rebuilt client needs no publishing credentials. To test your own update service, use
your own HTTPS origin in engine.cpp, supply the corresponding public key in desktop.pub and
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
