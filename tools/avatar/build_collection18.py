# SPDX-License-Identifier: GPL-3.0-or-later
"""Bake wardrobe 18 from a separate pristine revision 17 pack."""

import argparse
import hashlib
import json
import shutil
from pathlib import Path

from build_pack import GLB
from expedition_outfits import STYLES, build
from garment_motion import DRAPED, bake_motion
from make_separates import CUTS, separate
from package_ship_garments import PACK, ROOT, build_piece, wardrobe_icons
from package_ship_garments import STYLES as ALL_STYLES


def bake(source):
    m = json.loads((source / "manifest.json").read_text())
    if m["revision"] != 17 or source.resolve() == PACK.resolve():
        raise ValueError("Use a separate revision 17 pack")
    clothing = m["wearables"]
    for item, (_, slot, tint, color) in CUTS.items():
        name = "wear-" + item + ".glb"
        separate(source, item, PACK / name)
        clothing[item] = {
            "slot": slot,
            "file": name,
            "tintMaterial": tint,
            "tintRole": "shirtColor" if slot == "top" else "shortsColor",
            "defaultColor": color,
        }
    # A swim outfit occupies the whole body, even when its sole mesh is shorts.
    for item in ("reef-suit", "aloha-shorts", "sunset-shorts"):
        clothing[item]["covers"] = ["bottom"]
        m["outfitSets"][item] = [item]
    m["outfitSets"]["reef-set"] = ["reef-top", "reef-shorts"]
    for item in DRAPED:
        if "." in item:
            continue
        file = PACK / clothing[item]["file"]
        if item not in CUTS:
            shutil.copyfile(source / file.name, file)
        bake_motion(file, item)
    outfits = ROOT / "experiences/ship-home/assets/outfits"
    template = GLB(PACK / "template.glb")
    for style in ALL_STYLES:
        if style in STYLES:
            build(style, outfits)
        model = GLB(outfits / (style + ".glb"))
        for node in model.g["nodes"]:
            key = style + "." + node["name"].lower()
            clothing[key] = build_piece(model, node, key, template)
    for entry in clothing.values():
        file = PACK / entry["file"]
        entry["sha256"] = m["files"][file.name] = hashlib.sha256(file.read_bytes()).hexdigest()
    m["revision"] = 18
    (PACK / "manifest.json").write_text(json.dumps(m, indent=2) + "\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, nargs="?")
    parser.add_argument("--icons", type=Path, help="Install the output of render_clothing.gd")
    args = parser.parse_args()
    if args.icons:
        for name in [*CUTS, "reef-set"]:
            file = name + ".png"
            shutil.copyfile(args.icons / file, ROOT / "assets/avatar/wardrobe-icons" / file)
        shutil.copyfile(
            args.icons / "garments.png", ROOT / "experiences/ship-home/assets/fabricator/garments.png"
        )
        wardrobe_icons()
    elif args.source:
        bake(args.source)
    else:
        parser.error("Supply the revision 17 folder or --icons")
