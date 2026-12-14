# Egregore desktop test 1 · 14 December 2026

The [title](windows-title.png), [bindings after upgrade](windows-bindings.png)
and [detail settings](windows-detail.png) are actual Windows client frames
from the isolated Wine test desktop. The pilot was signed out. The two
custom input values were assigned in build 0.

- PikaOS x86-64, Godot 4.7.2, Qt 6, Windows UCRT64, NSIS. No Windows VM.
  The first Windows render ran on NVIDIA Vulkan and the isolated install
  and upgrade checks used Wine with software Vulkan. No native Windows
  hardware or live Windows sign-in was tested. A separate signed-out
  fixture emitted the sign-in request over the redirected child output.
- The title and options tests passed in fresh data directories. They exercise
  pre-login and in-game settings, a held movement key during mouse look,
  keyboard and mouse assignments, physical pad-button swaps via injected
  events, profile transfer, a remap reload, presets, scene distance, shadows
  and returning to the game. No physical Windows controller was used.
- The Windows installer created a per-user install, uninstaller and shortcuts.
  An isolated build-0 launcher fetched a locally signed test index and
  full installer on loopback, activated build 1 and restarted the client.
  A byte comparison confirmed that the keyboard and mouse bindings survived.
  Uninstall retained the bindings. No production credentials or test update
  key were bundled.
- A second loopback test switched Linux bundles and started the new game.
  The Linux launcher rejected a changed signed payload and a damaged package
  independently and launched the original test installation in both cases.
  Build 1 is the baseline. The installers are private local artifacts.
- Ship Home passed start menu, flight modes, boarding, ship audio and roaming
  calls on the development host. Its integrated build was refreshed on PC
  and on both handhelds. Odin 2 passed the headless start-menu check.
  Standalone settings, launcher and keybindings are desktop-only.

## Local artifact SHA-256

```
e9c28b300ac756ce9f8962c73c68b5b55199b22ea8fbcff3995b20d1a59c3aa0  Egregore-Setup-x64.exe
349fe7b6bf281d365f0332aa98279aad50af1c24fdce3cea25e884be66dc8ca0  Egregore-Linux-x86_64.tar.gz
```
