# SPDX-License-Identifier: GPL-3.0-or-later
"""Deterministic input streams for the same packer used by the artisan village."""
import json
import sys
from pathlib import Path

import kit
import davits
import plant
import rams
import slips


def bake(output, only):
    parts = {}

    def make(key, build, *args):
        if only and key not in only:
            return
        name = "mooring_" + key
        print(name)
        kit.begin(name)
        build(*args)
        assert kit.f.M == (kit.X, kit.Y, kit.Z) and kit.f.T == kit.O
        kit.f.save(output / (name + ".bin"), kit.GROUPS)
        parts[name] = []

    make("sleeve", rams.sleeve)
    make("fork", rams.arms, False)
    make("clevis", rams.arms, True)
    for family, works in plant.TAKE_OFFS.items():
        make("shoe_" + family, rams.shoe, family)
        make("bed_" + family, slips.bed, family)
        make("davit_" + family, davits.davit, family)
        for work in works:
            make(family + "_" + work.__name__, plant.repeater, family, work)
    if only and len(parts) != len(set(only)):
        raise ValueError("Unknown cradle section")
    (output / "modules.json").write_text(json.dumps(parts), encoding="utf-8")


if __name__ == "__main__":
    bake(Path(sys.argv[1]), sys.argv[2:])
