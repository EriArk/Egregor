# SPDX-License-Identifier: GPL-3.0-or-later
"""Build the reusable castings for one hull, one workshop and one island."""
from pathlib import Path
import sys
from rib import weld
from boarding import fittings
from hulls import YARDS
from shops import JOBS, works
from local import roof, barge, BIOMES, GALLERIES


def catalog():
    yield "airlocks", fittings
    yield from YARDS.items()
    for name in JOBS:
        yield name, works, name
    for item in GALLERIES:
        yield "gallery_"+item, roof, item
    for biome in BIOMES:
        yield "hold_"+biome, barge, biome


if __name__=="__main__":
    out = Path(sys.argv[1])
    only = set(sys.argv[2:])
    for name, draw, *args in catalog():
        if not only or name in only:
            print("SHAPE",name,flush=True)
            weld(out,name,draw,*args)
