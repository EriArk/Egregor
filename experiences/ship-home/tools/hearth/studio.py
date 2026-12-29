# SPDX-License-Identifier: GPL-3.0-or-later
"""Joinery in metres. +Z is the finished face, including inside each wall bay."""
from math import atan2, cos, pi, sin, tau

from forge import (ALLOY, CANVAS, CORD, ENAMEL, LEAF, LIGHT, O, PLAIN, POT,
                   WOOD, X, Y, Z, add, beam, box, choose, cross, cyl, dot, ell,
                   hoop, length, madd, meshes, mix, norm, pitch, place, roll,
                   rounded, rr, scale, shade, sub, tube, turn, yaw)

SIDES = (-1, 1)
STYLES = ("terrace", "estuary", "basin")
LAYOUTS = ("mews", "elbow", "gallery")
# Single opaque pass per module. 9 belongs to the pier's alpha pass.
DYE = CORD
(TRADE, LIT, SKY, WATER, FIRE, SUN, NEEDLE, FABRIC, KNOTS, TICK, MOTES,
 EMBERS, FESTOON, PANE, PILE) = range(10, 25)
INK, IRON, BLACK = "1e2736", "384452", "201b23"
CREAM, MILK, HONEY = "ffebc3", "ffffff", "ffcf74"
AMBER, COPPER, BRASS, GOLD = "fc9a3d", "c4673f", "d18b45", "ffc86d"
MAROON, RUST, RED = "723033", "a3472c", "da4c38"
BARK, CHESTNUT, MALT, OAK = "47252a", "71362a", "a75a32", "d28a49"
TEAL, LAGOON, TURQUOISE, MINT = "174454", "157275", "44beb1", "8beacb"


def slab(p, size, color, mat=WOOD):
    box(p, size, color, mat, 0)


def polygon(points, color, mat, normal=Z, density=.58):
    """Convex, flat face. Use planar UVs in its own plane."""
    m = meshes[mat]
    u = norm(cross(Y if abs(normal[1]) < .81 else Z, normal))
    v = cross(normal, u)
    ids = [m.vertex(p, normal, color, density*dot(u, p), density*dot(v, p)) for p in points]
    for i in range(2, len(ids)):
        m.tri(ids[0], ids[i-1], ids[i])


def face(p, w, h, color, mat=ENAMEL):
    m = meshes[mat]
    m.quad(*[m.vertex(add(p, ((u-.5)*w, (v-.5)*h, 0)), Z, color, u, v)
             for u, v in ((0, 0), (1, 0), (1, 1), (0, 1))])


def bar(a, b, w, d, c, mat=WOOD, r=0):
    """Bar in the facade plane, preserving its depth and grain."""
    x, y, _ = sub(b, a)
    with place(mix(a, b, .5), roll(atan2(y, x))):
        box(O, (length(sub(b, a))+.001, w, d), c, mat, r, 0)


def disc(p, radius, color, mat=ALLOY, depth=.017, n=16, aspect=1.):
    with place(p, pitch(pi*.5)):
        turn(O, [(-depth, radius), (0, radius)], color, mat, n, sc=(1., aspect))


def ring(p, radius, thick, color, mat=ALLOY, n=20):
    with place(p, pitch(pi*.5)):
        hoop(O, radius, thick, color, mat, n, 5)


def biconvex(p, dx, dy, color, mat=ALLOY):
    """Faceted almond jewel or leaf on a vertical surface."""
    m = meshes[mat]
    pts = [add(p, q) for q in ((0, dy, 0), (-dx, .12*dy, 0), (-dx*.7, -.58*dy, 0),
                               (0, -dy, 0), (dx*.7, -.58*dy, 0), (dx, .12*dy, 0))]
    mid = m.vertex(add(p, (0, 0, .37*dx)), Z, color, .5, .5)
    ids = [m.vertex(q, norm(add(Z, scale(sub(q, p), .63/max(dx, dy)))),
                    shade(color, .76), i/6, 0) for i, q in enumerate(pts)]
    for i, j in enumerate(ids):
        m.tri(mid, ids[i-1], j)


def rosette(p, radius, petals=6, c=GOLD, mat=ALLOY):
    with place(p):
        for i in range(petals):
            with place(B=roll(i*tau/petals)):
                biconvex((0, .57*radius, 0), radius*.93/petals, radius*.43, c, mat)
        disc((0, 0, radius*.095), radius*.19, HONEY, LIT, radius*.15, 8)


def strand(a, b, bow, points=13):
    return [add(mix(a, b, j/points), (0, -4*bow*(j/points)*(1-j/points), 0))
            for j in range(points+1)]


def bob(p, r, c, mat=ALLOY):
    ell(p, (r, r, r), c, mat, 7, 4, .24)


def lantern(at, k, kind="terrace", lit=LIGHT):
    """Local foot at zero. Square pierced tin, ribbed pearl, or faceted vial."""
    with place(at):
        if kind == "terrace":
            n = 8
            profile = [(.11, .57), (.33, .85), (1.53, .98), (1.88, .54)]
        elif kind == "estuary":
            n = 12
            profile = [(.11, .43), (.34, .8), (.88, 1.), (1.36, .92), (1.65, .72), (1.88, .43)]
        else:
            n = 6
            profile = [(.11, .23), (.73, .89), (1.54, .89), (1.88, .49)]
        turn(O, [(k*y, k*r, .67+.33*sin(1.6*y)) for y, r in profile], "ffde90", lit, n)
        for y, r in (profile[0], profile[-1]):
            turn(O, [((y-.11)*k, k*(r+.14)), ((y+.11)*k, k*(r+.14))], BRASS, ALLOY, n)
        for i in range(0, n, 2):
            a = i*tau/n
            tube([(cos(a)*r*k, y*k, sin(a)*r*k) for y, r in profile],
                 k*.055, CHESTNUT, ALLOY, 4)
        turn(O, [(1.93*k, .77*k), (2.14*k, .32*k), (2.26*k, .22*k)], COPPER, ALLOY, n)
        bob((0, -.04*k, 0), k*.19, GOLD)


def spindle(at, h, r, color=MALT, n=9):
    """Socketed rail or post, carved foot and capital."""
    with place(at):
        turn(O, [(h*y, r*w, .75+.25*w) for y, w in (
            (0, .86), (.07, 1.), (.105, .68), (.18, .6), (.24, .82),
            (.305, .57), (.72, .71), (.78, 1.), (.835, .72), (.93, .86), (1, .86)
        )], color, WOOD, n)
        for y in (.104, .828):
            turn(O, [((y-.021)*h, r*.825), ((y+.021)*h, r*.825)], BRASS, ALLOY, n)


def tapered(points, radii, color, mat=WOOD, n=6):
    tube(points, radii, color, mat, n)


def potted(at, r, h, tint, mat=ENAMEL):
    """Recessed mouth. Return the planting point."""
    with place(at):
        turn(O, [(0, r*.63), (h*.14, r*.68), (h*.68, r), (h*.84, r*.96),
                 (h*.87, r*.77), (h*.94, r*.81), (h, r*.89)], tint, mat, 11)
        for f, k in ((.46, .876), (.936, .848)):
            hoop((0, f*h, 0), k*r, .065*r, GOLD, ALLOY, 11, 4)
        turn(O, [(h, r*.79), (h+.002, r*.79)], BLACK, PLAIN, 11)
    return add(at, (0, h, 0))


def foliage(p, q, width, color, mat=LEAF, curl=0.):
    """Creased lanceolate leaf. Its spine follows the light."""
    m = meshes[mat]
    u = sub(q, p)
    side = norm(cross(u, (0, 1, .23)))
    n = norm(cross(side, u))
    mid = add(mix(p, q, .495), (0, curl, 0))
    a = m.vertex(p, n, shade(color, .58), 0, .5)
    b = m.vertex(q, n, shade(color, 1.16), 1, .5)
    c = m.vertex(madd(mid, n, -.28*width), n, shade(color, .82), .49, .5)
    for sign in SIDES:
        e = m.vertex(madd(mid, side, sign*width), norm(madd(n, side, -.42*sign)),
                     shade(color, 1.+sign*.11), .52, .5+sign*.5)
        m.tri(a, e, c)
        m.tri(c, e, b)


def fern(p, h, palette=("216454", "468950", "8aac4c"), mat=LEAF):
    for j in range(17):
        a = 2.4*j
        k = (j+1)/17
        r = h*(1.-.69*k)*rr(.59, 1.)
        q = add(p, (r*cos(a), (.88*k-.17)*h*rr(.68, 1.32), r*sin(a)))
        foliage(p, q, h*rr(.062, .145), choose(palette), mat, h*.22)
