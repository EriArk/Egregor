#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Original shipboard woodwork. Local parts follow the existing game anchors."""
import sys
from sewing import part
import saloon
import berth
import aquarium
import wardrobe
import galley
import workshop


def bake(out):
    for side in ("port", "starboard"):
        with part(out,"living/_"+side):
            saloon.build(side=="port")
    for room in (berth,aquarium,wardrobe,galley,workshop):
        with part(out,"living/_"+room.__name__):
            room.build()
    # Existing saves may carry a framed picture on the fitting booth wall.
    with part(out,"living/_locker_back"):
        wardrobe.build(False)


if __name__=="__main__":
    bake(sys.argv[1])
