# SPDX-License-Identifier: GPL-3.0-or-later
"""Bakery in metres. +Z faces the customer. Static contact and grain are baked."""
from pathlib import Path
import sys

TOOLS = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(TOOLS / folder) for folder in
                ("keel", "frontier_crown", "anchorages", "lantern", "pier03/wharf")]
from rig import *  # Existing Egregore lathes, hull sections and cutting tools

# Surface codes in COLOR.a. LIGHT and LIT also inform the offline tracer.
CLOTH, TINT, HERB, LOCAL = CANVAS, LEAF, CORD, COAT
EMBER, FLAME, PROOF, BREAD = 12, 13, 14, 15
DRIVE, DIAL, SHUTTER, DOOR = 16, 32, 48, 64
GLAZED, GILT, MILK = "fffdf9", "ffc66f", "ffedc4"
DULL, INOX, GRAPHITE = "b77546", "bdb8aa", "332239"
APRON, WALNUT, CHERRY, MAPLE = "722b32", "562d2c", "a04b2e", "d88148"
BARK, BRICK, SOFT, JADE = "341e28", "dc6b48", "eed2aa", "207c76"
RUBY, YOLK, STEM, MEAL = "c33642", "ffae36", "8ba047", "ffdf9f"
SIDES = (-1, 1)
AXIS = 1.31     # Oven door and rail centre
BINS = -2.075   # Flour rack centre
WHEEL = (2.21, 1.137, .107)
NEEDLE = (AXIS, 2.281, -.435)


def facing(p):
    """Lathe axis starts in the wall, points into the room."""
    return place(p, pitch(pi/2))


def button(p, r, c=GILT, material=ALLOY, count=8, h=None):
    h = r*.44 if h is None else h
    with facing(p):
        turn(O, [(0, r, .73), (.78*h, r), (h, .68*r)], c, material, count)


def border(p, r, w, c=GILT, material=ALLOY, n=24):
    with facing(p):
        hoop(O, r, w, c, material, n, 5)


def plank(p, d, c, mat=WOOD):
    box(p, d, c, mat, 0)


def medallion(p, w, h, c, mat=ALLOY):
    x, y, z = p
    with facing((x, y, z)):
        plate_y([(0, -h), (w, 0), (0, h), (-w, 0)], 0, .007, shade(c, .67), c, mat)


def sprig(x, y, z, size=1., angle=0., c=GILT, mat=ALLOY):
    """Raised stem and alternating kernels of the baker's ear of grain."""
    with place((x, y, z), roll(angle)):
        plank((0, .067*size, 0), (.011*size, .15*size, .012*size), c, mat)
        for i in range(3):
            for s in SIDES:
                with place((s*.023*size, (.042+.037*i)*size, .003), roll(-s*.70)):
                    ell(O, (.013*size, .034*size, .008*size), c, mat, 5, 3, .17)
        ell((0, .155*size, .001), (.015*size, .032*size, .008*size), c, mat, 6, 3, .12)


def loop(p, w, h, r, c, mat=ALLOY):
    """Pull joined through its backing plate at both ends."""
    with place(p):
        tube([(-w, 0, 0), (-w, 0, h*.67), (-w*.8, 0, h),
              (w*.8, 0, h), (w, 0, h*.67), (w, 0, 0)], r, c, mat, 7)


def tambour(x, base, top, z, w, count, mode):
    # Rigid leading edge, narrow slats rolling round a .134 m header.
    # The shader bends the shared strip around the same drum on opening.
    depth = (top-base)/count
    for i in range(count):
        y = base+(i+.5)*depth
        wood = mode == SHUTTER
        tone = shade(MAPLE if wood else "5b4d55", rr(.88, 1.1))
        box((x, y, z), (w, depth*.967, .025), tone,
            mode+(WOOD if wood else ALLOY), .005)
        for s in SIDES:
            plank((x+s*(w*.5-.071), y, z+.014), (.041, depth*.987, .008),
                  DULL if i%3 else GILT, mode+ALLOY)
    for i in (0, 1, count-2):
        plank((x, base+(i+.4)*depth, z+.016), (w, .02, .012), GILT, mode+ALLOY)
    loop((x, base+depth*1.4, z+.011), .108, .047, .011, GILT, mode+ALLOY)
    for s in SIDES:
        sprig(x+s*.025, (top+base)*.5-.11, z+.022, 1.26, -.32*s, GILT, mode+ALLOY)
