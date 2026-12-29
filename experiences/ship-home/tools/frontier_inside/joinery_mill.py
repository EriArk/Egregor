# SPDX-License-Identifier: GPL-3.0-or-later
"""Wind-driven workshops. Local +Z faces a customer. All measurements in m."""
from contextlib import contextmanager
from math import atan2, cos, pi, sin, tau
from foundry import (ALLOY, CANVAS, CORD, ENAMEL, FLOOR, GLASS, LEAF, LIGHT, LIT,
                     O, PLAIN, POT, WOOD, Y, Z, add, beam, box,
                     choose, cyl, ell, hoop, meshes, mix, norm, pitch, place, roll,
                     rr, shade, tube, turn, yaw)
from hall.metalwork import disc, rim
from west.fittings import rivet, star
from fittings import (band, bell_lamp, crescent, cuff, jewel, lens, pipe,
                      slab, top, tumbler)
import kit as village
import trades

SIDES = (-1, 1)
# The local dye comes from the existing island palette and the craft.
LOCAL, TRADE = CORD, FLOOR
WHITE, CREAM, OCHRE, GOLD = 'ffffff', 'ffedc4', 'da8741', 'f1b95e'
DARK, TEAK, OAK, BARK = '4f2f28', 'ab6439', '85462b', '633d34'
COPPER, BRASS, IRON, INK = 'c37349', 'cf8b42', '445168', '183040'
MINT, TEAL, AQUA, JADE = '92f2dc', '20626a', '67e8fc', '2c9582'
HONEY, CORAL, RED, INDIGO = 'ffca69', 'f57647', 'b84536', '3e4970'


@contextmanager
def district_parts():
    """Collect all window detail levels into the current indoor mesh."""
    old = village.GROUPS[:]
    village.GROUPS[:] = [list(meshes)] * 6
    try:
        yield
    finally:
        village.GROUPS[:] = old


def board(p, size, color, finish=WOOD, bevel=0.):
    box(p, size, color, finish, bevel)


def face(p, w, h, color, finish=ENAMEL):
    """One unbroken panel. Use XY plane in the local frame."""
    m = meshes[finish]
    m.quad(*[m.vertex(add(p, ((u-.5)*w, (v-.5)*h, 0)), Z, color, u, v)
             for u, v in [(0, 0), (1, 0), (1, 1), (0, 1)]])


def studs(p, w, h, r=.018):
    for s in SIDES:
        for j in SIDES:
            rivet(add(p, (s*w*.5, j*h*.5, 0)), r)


def dial(p, r, angle=-.43):
    with place(p):
        disc(O, r, INK, ENAMEL, .066)
        disc((0, 0, .007), r*.877, CREAM, PLAIN)
        crescent((0, 0, .014), r, r*.084, GOLD)
        for i in range(-4, 5):
            with place((0, 0, .015), roll(i*.52)):
                board((0, r*.69, 0), (.071*r, r*(.176 if i%2 else .28), .007), INK, ENAMEL)
        with place(O, roll(angle)):
            board((0, .268*r, .03), (r*.093, r*.871, .018), RED, ENAMEL, .006)
        disc((0, 0, .051), r*.127, BRASS, ALLOY, .024, 10)


def sprig(p, height, spread, cold=False):
    with place(p):
        for j in range(13):
            tilt = rr(.81, 1.31) if j < 6 else rr(.04, .82)
            with place(B=yaw(2.4*j)), place(B=roll(tilt)):
                color = choose(['468b79','378681','aede88'] if cold else ['49844a','77ac48','afc944'])
                village.orchard.frond(rr(.65, 1.)*(height if j >= 6 else spread), color)


def pottery(p, r, color, leaf=True):
    with place(p):
        turn(O, [(0, .683*r), (1.18*r, r), (1.32*r, 1.047*r), (1.41*r, r)], color, POT, 10)
        cuff((0, 1.21*r, 0), r*1.079, .125*r, GOLD, ALLOY, 10)
        cuff((0, 1.415*r, 0), r*.811, .036*r, DARK, WOOD, 10)
        if leaf:
            sprig((0, 1.43*r, 0), 2.9*r, 1.92*r, color==TEAL)


def windrose(p, size, mat=LIT):
    """Five sails echo the waymark at the entrance to the street."""
    with place(p, village.uniform(size)):
        for i in range(5):
            with place(B=roll(i*tau/5+.24)):
                village.quad((-.06,.21,0), (-.107,.88,0), (.399,.645,0), (.161,.16,0),
                             Z, CORAL if i==0 else CREAM, mat)
        disc((0,0,.01),.157,GOLD,ALLOY,.032,12)
