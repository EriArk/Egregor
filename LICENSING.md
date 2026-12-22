# TrainerOS licensing

Copyright (C) 2026 EriArk and TrainerOS contributors.

TrainerOS is free software: you can redistribute it and/or modify it under the
terms of the GNU General Public License as published by the Free Software
Foundation, either version 3 of the License, or (at your option) any later version.

TrainerOS is distributed in the hope that it will be useful, but WITHOUT ANY
WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A
PARTICULAR PURPOSE. See the GNU General Public License for more details.

You should have received a copy of the GNU General Public License along with
TrainerOS. If not, see <https://www.gnu.org/licenses/>.

**SPDX identifier: `GPL-3.0-or-later`.** The complete, unmodified GPL version 3
text is in [LICENSE](LICENSE). The grant above explicitly permits later versions;
the presence of the version 3 text does not limit the project to GPL-3.0-only.

The #267 art studies retain explicit [per-source notices](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/design/art-direction-267/README.md#provenance-and-licences):
Kenney's source model is CC0, Evan-Amos console photographs carry public-domain
dedications, and original SVG/adaptation code and outputs use GPL-3.0-or-later.
The studies are not included in runtime assets.

## Scope and existing notices

This is the default license for original TrainerOS source code, tests, build and
integration scripts, configuration and accompanying original technical documents.
It includes original code copied into the reusable adapter knowledge base.
A more specific existing file/component notice remains authoritative for that
material; preserve its author, license text and attribution when redistributing.

The default software grant does not relicense separately supplied materials:

- Fonts in `assets/fonts/` retain their SIL Open Font License notices.
- The shared Trainer character and wardrobe retain their [asset provenance and
  separate license boundaries](assets/avatar/README.md); they are not relicensed
  under the software GPL grant.
- Crates example screenshots retain their [upstream terms and attribution](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/assets/crates/examples/README.md).
- PokeAPI-derived reference data retains `data/licenses/PokeAPI.txt`.
- Original code-authored Cuboid creatures and their rendered output have the
  explicit [GPL-3.0-or-later asset notice](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/data/licenses/CuboidCreatures.md).
- Runtime league medallions are original TrainerOS geometry, GPL-3.0-or-later.
  Historical badge recreations retain their author/license/provenance in
  `assets/badges/legacy-manifest.json`; they are excluded from runtime resources.
- The Dolphin patch/bridge and its reusable copy retain GPL-2.0-or-later.
- The separately built Linux Iris kernel patches retain GPL-2.0-only; see
  [their source and license record](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/packaging/kernel/iris/README.md).
- External libraries, engines, emulator sources/binaries and dependencies keep
  their upstream licenses, whether installed separately or included in an image.
- Artwork, sprites, screenshots, audio, game media, game names, character designs
  and trademarks are not cleared or relicensed by this software grant. Existing
  asset-specific permissions remain applicable; unresolved public-art review is #116.

See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for the inventory. No rights
to ROMs, BIOS, firmware, encryption keys, commercial saves or private media packs
are granted by TrainerOS. These boundaries identify separate materials; they do
not add restrictions to the GPL-covered original code.

## Redistribution and source

Keep this notice, the complete license and applicable third-party notices with
redistributed copies. Binary distribution must satisfy GPL requirements for
Corresponding Source and any applicable installation information. Publish the
exact source revision, patches and build/install material that produced the
binary, rather than pointing only to a moving branch or an upstream project.

Software source archives exclude standalone avatar model geometry with separate
asset terms. Code, build recipes, asset manifests and notices remain included;
the filtered exact-revision archive records the omitted paths and hashes in
`TRAINEROS-SOURCE-CONTENTS.json`. Future Git exports apply the same boundary via
`.gitattributes`; original working files and Git history are not rewritten.
This does not supply a replacement avatar pack or clear distribution of loose
runtime GLB/cache files. Asset packaging and permissions remain a separate review;
see [the current release evidence](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/docs/evidence/2026-11-03-release-delivery/README.md).

The license choice does not certify a future Armada-based image or every emulator
package. Release artifact/source/relink/notice verification remains in #115 and
the image work under #70/#71. Independently distributed emulators are not silently
relicensed by sharing an image or being launched by TrainerOS.

## License text provenance

The isolated Remote Play socket transport links pinned libdatachannel/libjuice
(MPL-2.0), usrsctp (its BSD notices) and plog (MIT). Exact revisions and preserved
notices are in [its build record](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/tools/remote-play-stream/transport/README.md).
The development helper does not add those components to the ordinary shell or
clear the release/image redistribution gate.

The optional Gamescope capture companion retains upstream BSD-2-Clause and the
reused punktfunk patch's MIT notice in `tools/gamescope-capture/`. Its pinned
sources, bounded patch and build/install recipe are recorded there. It is not
relicensed as original TrainerOS code; the two development-device installations
do not certify the future image's full redistribution gate (#115).

`LICENSE` is the unmodified SPDX license-list copy of
[GPL-3.0-or-later](https://raw.githubusercontent.com/spdx/license-list-data/main/text/GPL-3.0-or-later.txt),
retrieved on 2026-10-06. Its SHA-256 is
`fb981668c18a279e285fc4d83fba1e836cc84dd4daa73c9697d3cfd2d8aca6e0`.
The copyright on the license text itself belongs to the Free Software Foundation;
it is distinct from copyright in TrainerOS.

## Firmware requirement metadata

`data/firmware/firmware.json` is derived from libretro-core-info under MIT.
The upstream revision and regeneration procedure are in [its README](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/data/firmware/README.md);
retain [its MIT notice](https://github.com/EriArk/OctoFox-OS/blob/215d43954a1b56d35de250c980e031af64269da5/data/firmware/LICENSE). This metadata contains names and checksums,
not BIOS images, firmware, ROMs or console keys.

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
