# SPDX-License-Identifier: GPL-3.0-or-later
"""Produce the Promenade kit as deterministic, single-surface village meshes."""
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "village"))

import kit
import lofts
from porches import ENAMELS, banquet, porch
from roofyards import laundry, nursery
from vanes import GLYPHS, vane


def bake(work, only):
    modules = {}

    def write(key, build, *args):
        if only and key not in only:
            return
        name = "street_" + key
        print(name)
        kit.begin(name)
        # For an attic, the two scalars in the village packer's span field
        # locate the vane bearing (X, Y). Its Z is always -.12 m.
        modules[name] = build(*args) or []
        assert kit.f.M == (kit.X, kit.Y, kit.Z) and kit.f.T == kit.O
        kit.f.save(work / (name + ".bin"), kit.GROUPS)

    for region in [lofts.orchard, lofts.autumn, lofts.steppe, lofts.reed,
                   lofts.fen, lofts.prism, lofts.ember]:
        write("loft_" + region.__name__, region)
    for style in ENAMELS:
        write("porch_" + style, porch, style)
        write("nursery_" + style, nursery, style)
        write("laundry_" + style, laundry, style)
    for job in GLYPHS:
        write("vane_" + job, vane, job)
    for progress, name in enumerate(["breakfast", "kneading", "supper"]):
        write(name, banquet, progress)
    if only and len(modules) != len(set(only)):
        raise ValueError("Unknown Promenade module")
    (work / "modules.json").write_text(json.dumps(modules), encoding="utf-8")


if __name__ == "__main__":
    bake(Path(sys.argv[1]), sys.argv[2:])
