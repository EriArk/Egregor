# SPDX-License-Identifier: GPL-3.0-or-later
"""Shared casting, cabochons, drapery and training wires, all in shore metres."""
from math import cos, pi, sin, tau

import kit as k
from kit import (ALLOY, CANVAS, CORD, ENAMEL, GOLD, INK, IVORY, LEAF, LIGHT, O, SIDES, WOOD, Z,
                 add, box, cyl, f, norm, pitch, place, roll, rr, shade, tube, turn)

BRONZE = "ae5e29"
HONEY = "ffcb65"
WALNUT = "562c25"
AQUA = "50939a"
SILK = "fff9dc"
CREAM = "ffedbd"
NIGHT = "233744"
WHITE = "ffffff"
RED = "bf3826"
# The alpha lane of otherwise opaque pier vertices is free for suspension
# points and dyes (except the potter's glaze). See porcelain.gdshader.
LINEN, GUILD, KETTLE, VAPOUR, KITCHEN = range(250, 255)


def batten(p, d, col=WALNUT, mat=WOOD):
    box(p, d, col, mat, 0)


def spar(a, b, width, col=WALNUT, mat=WOOD, depth=None):
    k.beam(a, b, width, depth or width, col, mat, 0)


def cabochon(p, r, col, mat=ALLOY, n=12, depth=.026):
    """An enamel or glass insert, facing the street."""
    with place(p, pitch(pi/2)):
        turn(O, [(-depth, r*.92), (0, r), (depth*.34, r*.9)], col, mat, n)


def roundel(p, r, t=.014, col=GOLD, n=16):
    with place(p, pitch(pi/2)):
        k.hoop(O, r, t, col, ALLOY, n, 5)


def arc(p, rx, ry, n=12, a=0., b=pi):
    return k.orchard.arc(p, rx, ry, a, b, n)


def window(centre, w, h, trim, count=3):
    with place(centre):
        batten(O, (w+.08, h+.08, .081), INK)
        batten((0, 0, .047), (w, h, .025), AQUA, CORD)
        for s in SIDES:
            batten((s*w*.5, 0, .076), (.043, h+.071, .061), trim, ENAMEL)
            batten((0, s*h*.5, .076), (w+.081, .048, .078), trim, ENAMEL)
        for j in range(1, count):
            batten((w*(j/count-.5), 0, .067), (.025, h, .021), IVORY)
        batten((0, h*.157, .069), (w, .022, .025), IVORY)


def fold(a, b, depth, tint=WHITE, curve=.026, scallop=0., slope=.0, n=7):
    """Curtain hanging from an inclined or level rail. Stitch the top
    line down and put movement only in the hem of the fabric."""
    mesh = f.meshes[CANVAS]
    last = []
    for i in range(n + 1):
        u = i / n
        x, y, z = k.mix(a, b, u)
        h = depth + slope * (u-.5) + scallop * sin(pi*u)
        column = []
        for v in [0., .55, .92, 1.]:
            r = u*tau*2.
            p = (x, y-v*h, z+curve*(sin(r)+.5*v)*(.4+.6*v))
            normal = norm((-.61*cos(r), .17, 1))
            pigmentation = shade(tint, (.89+.11*sin(r)) * (.69 if v == .92 else 1.))
            column.append(mesh.vertex(p, normal, pigmentation, u, 1-v, round(v*243)))
        if last:
            mesh.connect(last, column)
        last = column


def leaf(p, v, width, tint, twist=.0):
    """A folded, two-toned blade with a raised central vein."""
    x, y, z = v
    side = k.scale(norm((y, -x, twist)), width)
    mid = add(p, (x*.43, y*.43, z*.43))
    end = add(p, v)
    mesh = f.meshes[LEAF]
    for s in SIDES:
        n = norm(add(Z, k.scale(side, s*.22/width)))
        a = mesh.vertex(p, n, shade(tint, .68), 0, 0)
        b = mesh.vertex(add(mid, k.scale(side, s)), n, shade(tint, .88), 0, 1)
        c = mesh.vertex(add(mid, (0, 0, width*.45)), n, tint, .5, .5)
        d = mesh.vertex(end, n, shade(tint, 1.13), 1, 1)
        mesh.tri(a, b, c)
        mesh.tri(c, b, d)


def flower(p, r, tint):
    with place(p):
        for j in range(5):
            with place(B=roll(j*tau/5)):
                leaf(O, (0, r, .014), r*.47, tint)
        cabochon((0, 0, .015), .31*r, HONEY, n=6, depth=.008)


def spray(p, height, col, bud=None):
    """A climbing or hanging plant trained to a single spreading cane."""
    path = [add(p, (.031*sin(j*1.45), height*j/6, .031*j/6)) for j in range(7)]
    tube(path, .007, shade(col, .57), LEAF, 4)
    for j, at in enumerate(path):
        s = (-1)**j
        h = rr(.071, .124)
        leaf(at, (s*h, rr(.031, .106)*(1 if height > 0 else -1), rr(.021, .057)),
             .045, shade(col, rr(.84, 1.14)), rr(-.04, .04))
        if bud and j in (1, 4):
            flower(add(at, (-s*.033, 0, .038)), .048, bud)


def bulb(p, r=.068, col=HONEY):
    with place(p):
        turn(O, [(-r*1.2, .38*r), (-.79*r, .86*r), (0, r), (.84*r, .8*r),
                 (r*1.18, .37*r)], col, LIGHT, 8)
        for s in SIDES:
            y = s*r
            cyl((0, y, 0), (0, y*1.34, 0), r*.56, GOLD, ALLOY, 7)


def cord(p, q, drop, radius=.012, tint=GOLD, count=12):
    path = []
    for i in range(count+1):
        t = i/count
        path.append(add(k.mix(p, q, t), (0, -4*t*(1-t)*drop, 0)))
    tube(path, radius, tint, ALLOY, 5)
    return path
