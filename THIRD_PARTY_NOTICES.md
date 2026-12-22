# Third-party materials and licensing status

Original TrainerOS code is licensed under [GPL-3.0-or-later](LICENSE); see
[scope and redistribution](LICENSING.md). This inventory does not relicense
third-party materials or constitute completed legal clearance. Existing terms
remain in force. Distribution/image obligations need a separate review before release.

| Material | Existing record / terms |
| --- | --- |
| Egregore desktop voice | [Pinned distributions and hashes](experiences/egregore-linux/voice.lock.json) for LiveKit RTC, miniaudio, NumPy, protobuf, types-protobuf and aiofiles. The desktop bundles retain their wheel metadata and licence files alongside the libraries. |
| Ship Home fishing fight | Adapted from DRG Software Solutions LLC’s [Tidewater CatchMinigame](https://github.com/dgreenheck/tidewater/blob/4811ba48d795197de5621985f404e765c0b7c0ef/src/game/CatchMinigame.js). The game includes the [MIT notice](experiences/ship-home/licenses/Tidewater.txt). |
| Shared Trainer avatar pack | [Per-part sources, CC BY attribution and owner-supplied inputs](assets/avatar/README.md); art is separate from the code licence; remaining public redistribution records are explicit |
| Avatar crop / bob hairstyles | Anime hair style 20 and 14 by only3dstock, CGTrader Royalty Free License (no AI); [exact sources and packaging boundary](assets/avatar/README.md) |
| Crates example project screenshots | [Attribution, upstream sources and included notices](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/assets/crates/examples/README.md); MIT, GPL-3.0 and GPL-2.0-or-later as recorded per project; no project binaries included |
| Nunito for Egregore shop counters | [SIL OFL 1.1](experiences/ship-home/licenses/Nunito-OFL.txt) · Latin and Cyrillic variable fonts from `@fontsource-variable/nunito` 5.3.1, unpacked from WOFF2 to TTF for Godot. |
| Fredoka, Chakra Petch, Bungee fonts | [Font provenance](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/assets/fonts/README.md); included SIL OFL 1.1 texts |
| PokeAPI reference data | [BSD notice](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/data/licenses/PokeAPI.txt); names/design rights are separate |
| Community gym-badge recreations | [Author, CC BY 3.0 and provenance](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/assets/badges/README.md); underlying designs are not cleared by attribution |
| Dolphin integration patch | [Source SPDX notice](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/packaging/emulators/dolphin/TrainerNetplay.inc), GPL-2.0-or-later; [maintenance](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/emulators/dolphin.md) |
| Linux Iris encoder patches | [Pinned source, upstream attribution, GPL-2.0 text and build procedure](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/packaging/kernel/iris/README.md); separate diagnostic kernel module, no firmware or binary bundled |
| PulseAudioQt Plasma shutdown patch | [Pinned KDE source, LGPL terms, build, version guard and rollback](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/packaging/host/pulseaudio-qt/README.md); optional host library, no binary bundled |
| Emulator builds and changes | [Per-emulator records](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/emulators/README.md); each upstream's actual license/source obligations apply |
| Flycast arcade dependency catalogue | Generated from the pinned Flycast native table (GPL-2.0-or-later), containing MAME ROM metadata (LGPL-2.1-or-later); [authors, exact source and retained notices](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/packaging/emulators/flycast/arcade-catalog.NOTICE). No ROM/BIOS/key/EEPROM bytes included |
| SameBoy linked-pair core | [Pinned source, MIT licence and maintained changes](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/emulators/sameboy.md); retain upstream notices with source/binaries |
| Linked-save preparation dependencies | [Pinned Python environment](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/packaging/emulators/handheld/linked-save-requirements.txt), including Magic Wormhole, Twisted and cryptography; retain each installed distribution's licence/notice and review the full tree under #115 before image redistribution |
| Qt, SDL, OpenSSL, QtKeychain and other linked dependencies | External build/runtime dependencies; review the exact versions and redistribution conditions when packaging |
| libarchive cartridge reader | External linked dependency, checked 3.8.7; preserve the upstream [COPYING and per-file notices](https://github.com/libarchive/libarchive/blob/v3.8.7/COPYING), including the host package's codec dependencies; no upstream decoder source is copied into TrainerOS |
| PSP content reader dependencies | [Pinned PPSSPP/libchdr recipe](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/tools/ppsspp-content/README.md); package includes PPSSPP and libchdr/LZMA/Zstd license notices. Native sources are fetched at recorded revisions, not relicensed as original TrainerOS code |
| PS2 ZSO reader | Dynamically uses the system liblz4 package; retain its upstream/package notices in redistributions. Decoder source is not copied into TrainerOS; [reader and dependencies](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/tools/ps2-lan/README.md) |
| Practice runtime dependencies | [Runtime installer](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/tools/install-practice-runtime.py); external components retain their own notices |
| Generated collection illustrations | [Generation record](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/assets/series/generation.json); provenance is not trademark/design clearance |
| Private art/sprite packs and game media | Not licensed for redistribution by this repository; screenshots may depict separately supplied material |

ROMs, BIOS/firmware, keys, commercial saves and private media packs must not be
added to the repository or assumed to be included in a public image. Existing
README screenshots are retained pending the owner's replacement pass; retaining
them does not resolve their underlying asset rights.

Pending decisions and release checks are tracked in
[public readiness](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/PUBLIC_READINESS.md), alongside the existing artwork and
image-distribution issues. Game compatibility references do not imply affiliation
with game, console, service or emulator owners.

## Source compatibility review — 2026-10-06

Review scope: direct libraries in `CMakeLists.txt`, maintained emulator integration
boundaries and existing notices. No apparent blocker to GPLv3 was identified in
these declared dependencies. This is not an exhaustive audit of transitive codecs,
system packages or a built image's source/notice delivery.

- **Qt 6:** upstream provides LGPLv3/GPLv3 options for the relevant open-source
  libraries; some Qt modules have GPL-only options. Preserve module-specific and
  third-party notices. [Qt licensing](https://doc.qt.io/qt-6/licensing.html).
- **QtKeychain:** upstream's three-clause BSD terms require preserved source/binary
  notices and prohibit endorsement without permission.
  [Upstream COPYING](https://github.com/frankosterfeld/qtkeychain/blob/main/COPYING).
- **SDL2:** zlib license; preserve its notice and distinguish modifications.
  [Upstream license](https://github.com/libsdl-org/SDL/blob/SDL2/LICENSE.txt).
- **OpenSSL 3:** Apache-2.0. CMake requires version 3; do not substitute the
  differently licensed legacy OpenSSL 1.x without a new compatibility review.
  [Upstream license](https://github.com/openssl/openssl/blob/openssl-3.0/LICENSE.txt).
- **Dolphin modifications:** GPL-2.0-or-later already permits the GPLv3 option;
    existing file notices stay unchanged. These are built with the separate emulator.
- **DoubleCherryGB:** the maintained upstream uses AGPL-3.0 according to its actual
- **RMG and rmg-netplay-server modifications:** GPL-3.0-only, built as separate
  emulator/server programs. Preserve [the upstream license](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/packaging/emulators/rmg/LICENSE.upstream)
  and existing file notices with the maintained launch/TLS patches; see
  [the maintenance record](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/emulators/RMG.md). This does not clear #115.
- **DoubleCherryGB:** the maintained upstream uses AGPL-3.0 according to its actual
  license file. It remains an external emulator/core with its own obligations;
  TrainerOS's root license does not replace them. See [maintenance](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/emulators/doublecherrygb.md).
- **Practice engine:** pinned Pokemon Showdown/Node dependencies are external and
  retain their upstream terms/notices; the installer already carries the supplied
  Node license. Review the exact dependency tree with release artifacts.

The reusable adapter folders contain a copy of the GPL text and a scope notice
so original source does not lose its license when copied to another project.

Social uses unmodified **Phosphor Icons** regular SVGs under MIT, pinned to
`2b75f3ad12b420c9504ef05df8d2564a28f8500e`. The complete notice is in
[assets/icons/phosphor/LICENSE](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/assets/icons/phosphor/LICENSE) and embedded in
the application resources. Fluxer uses the same icon family. Its React application
code is not bundled; the native client uses the provider's documented HTTP API.

## Files: libfm-qt and Papirus (17 October 2026)

Files uses the system libfm-qt 2.4 library (PCManFM-Qt, LGPL-2.1-or-later), without modifying its file operation implementation. Runtime dependencies retain their upstream licenses. Source: https://github.com/lxqt/libfm-qt. Selected Papirus SVG icons are GPL-3.0; exact source revision, license and authors are preserved in `assets/icons/files/`. Files controls reuse the existing Phosphor MIT / original TrainerOS icon notices in `assets/icons/files-controls/README.md`.

## Runtime card artwork (14 November 2026)

Collection SVGs and their PNG renders are original code-authored designs under
GPL-3.0-or-later, replacing the historical generated scenes. Crates use the
[Kenney Pirate Kit CC0 model](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/assets/crates/models/kenney/LICENSE.txt), with
original geometric adaptations. Platform photographs retain their individual
Public Domain, CC0 or CC BY-SA 3.0 terms, including resized derivatives:
[authors, source links and licences](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/assets/platforms/README.md),
[hashes and transformations](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/assets/platforms/sources.json). The photograph
credits and Kenney notice are installed with the application. These notices
do not clear unrelated artwork or the wider public-asset review (#116).
