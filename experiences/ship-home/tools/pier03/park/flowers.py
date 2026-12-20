# SPDX-License-Identifier: GPL-3.0-or-later
"""Warm cedar, reclaimed brick, daisies, poppies, bells and scattered buds."""
from math import cos, pi, sin, tau
from random import Random

from forge import (
    ALLOY, ENAMEL, LEAF, PLAIN, WOOD, O, X, Y, Z, add, basis, box, choose, cyl,
    ell, madd, meshes, mix, norm, place, rr, scale, shade, tube, turn, yaw,
)
from quay import BRASS, GOLD, JADE, PAINT, mark_leaf, rivet

OLIVE = ("5b8b39", "74a44d", "85aa39", "54864c", "55944e", "79af6b", "417948")
PETALS = (
    ("f75558", "ff9996", "fab42b", 5), ("e59bf1", "ffc8dc", "ffbe40", 6),
    ("f39c26", "ffdf37", "91442a", 8), ("fff9cb", "fffdf4", "e39d27", 9),
    ("7165da", "939eff", "ffca67", 6), ("ed547a", "ff98cb", "ffce46", 7),
)


def blade(root, direction, radius, rise, arc, width, c, detail):
    # The midrib is creased along its length. The tip sags over the planter edge.
    m = meshes[LEAF]
    dx = (cos(direction), 0, -sin(direction))
    dz = (sin(direction), 0, cos(direction))
    n = norm(add(scale(dz, -rise), scale(Y, radius)))
    if n[1] < 0:
        n = scale(n, -1)
    low = m.vertex(root, n, shade(c, .56), 0, .5, 0)
    peak = m.vertex(add(root, (dz[0] * radius, rise, dz[2] * radius)), n, shade(c, 1.15), 1., .5, 117)
    spine = add(root, (dz[0] * radius * .52, .6 * rise + arc, dz[2] * radius * .52))
    a = m.vertex(madd(spine, dx, -width), norm(madd(n, dx, -.52)), c, .52, 0, 58)
    b = m.vertex(madd(spine, dx, width), norm(madd(n, dx, .52)), c, .52, 1, 58)
    if detail == 2:
        mid = m.vertex(madd(spine, n, width * .37), n, shade(c, 1.14), .52, .5, 58)
        m.tri(low, a, mid)
        m.tri(a, peak, mid)
        m.tri(mid, peak, b)
        m.tri(low, mid, b)
    else:
        m.tri(low, a, b)
        m.tri(a, b, peak)


def flower(at, direction, r, kind, detail):
    # Narrow petal roots open outwards. Two rings of differing height keep
    # white daisies and shorter bell-like corollas distinct in silhouette.
    deep, pale, pollen, count = PETALS[kind]
    m = meshes[LEAF]
    with place(at, basis(direction)):
        core = m.vertex(O, Y, shade(deep, .75), 0, 2.5, 240)
        if not detail:
            row = []
            for i in range(6):
                p = (r * cos(i * pi / 3), r * .34, r * sin(i * pi / 3))
                row.append(m.vertex(p, Y, pale, 1., 2.5, 240))
            for i in range(6):
                m.tri(core, row[i - 1], row[i])
            return
        if detail == 1:
            count = 5
        cone = .58 if kind in (0, 4, 5) else .29
        button = []
        for i in range(count):
            a = tau * i / count
            axis, wide = (sin(a), 0, cos(a)), (cos(a), 0, -sin(a))
            tip = add(scale(axis, r * 1.02), scale(Y, r * (cone + .086 * sin(i * 2))))
            shoulder = add(scale(axis, r * .82), scale(Y, r * cone * .79))
            normal = norm(madd(Y, axis, -cone))
            width = r * 2.35 / count
            left = m.vertex(madd(shoulder, wide, -width), normal, deep, .81, 2.05, 240)
            right = m.vertex(madd(shoulder, wide, width), normal, deep, .81, 2.95, 240)
            top = m.vertex(tip, normal, pale, 1., 2.5, 240)
            if detail == 2:
                fold = m.vertex(add(scale(axis, .59 * r), scale(Y, .18 * r * cone)),
                                normal, deep, .57, 2.5, 240)
                m.tri(core, left, fold)
                m.tri(core, fold, right)
                for edge, sign in ((left, -1.), (right, 1.)):
                    outer = add(scale(axis, .947 * r), scale(Y, .943 * tip[1]))
                    rim = m.vertex(madd(outer, wide, width * sign * .793),
                                   norm(madd(normal, wide, -.156 * sign)),
                                   shade(pale, .96), .94, 2.5 + .32 * sign, 240)
                    m.tri(fold, edge, rim)
                    m.tri(fold, rim, top)
            else:
                m.tri(core, left, top)
                m.tri(core, top, right)
            button.append(m.vertex((.274 * r * sin(a), .18 * r, .274 * r * cos(a)),
                                   norm(add(Y, axis)), pollen, .31, 2.41, 240))
        centre = m.vertex((0, r * .29, 0), Y, shade(pollen, 1.25), .36, 2.5, 240)
        for i in range(count):
            m.tri(centre, button[i - 1], button[i])
            if detail == 2:
                m.tri(core, button[i - 1], button[i])


def plant(p, h, r, kind, detail, seed):
    g = Random(seed)
    d = g.random() * tau
    angle = g.uniform(.21, 1.07)
    face = (sin(angle) * sin(d), cos(angle), sin(angle) * cos(d))
    stem = (sin(d) * h * .21, h, cos(d) * h * .21)
    tip = add(p, stem)
    if detail:
        m = meshes[LEAF]
        # Triangular stem. Its movement is anchored at the same two points
        # as the corolla instead of stretching the flower in a gust.
        rings = []
        for pt, flex in [(p, 0), (tip, 240)]:
            rings.append([m.vertex(add(pt, (.004 * sin(a), 0, .004 * cos(a))),
                                   (sin(a), 0, cos(a)), "5a7c39", .4, .15, flex)
                          for a in (0, 2.094, 4.189, 0)])
        m.connect(*rings)
    flower(tip, face, r, kind, detail)
    for j in range((3, 6, 11)[detail]):
        t = g.uniform(.36, .94)
        blade(p, d + j * 2.4, t * .232, h * g.uniform(.27, .96), g.uniform(.018, .061),
              g.uniform(.025, .066), g.choice(OLIVE), detail)
    if detail == 2:
        # Leaves spilling over a raised edge.
        for j in range(3):
            blade(p, d + j * 2.34, .206, g.uniform(-.117, .065), .145,
                  g.uniform(.031, .057), g.choice(OLIVE), detail)


def border(soil, size, detail, seed, palette, rows=3, count=10):
    g = Random(seed)
    for i in range(count):
        for row in range(rows):
            z = ((row + .5) / rows - .5) * size[1]
            x = ((i + .5) / count - .5) * size[0]
            if rows > 1 and abs(x) > size[0] * .401:
                z *= .71
            z += g.uniform(-.049, .049)
            x += g.uniform(-.056, .056)
            h = g.uniform(.193, .394) + (.093 if row == 1 and rows == 3 else 0.)
            kind = g.choice(palette)
            r = g.uniform(.054, .096)
            sprout = g.randrange(1 << 25)
            plant((x, soil, z), h, r, kind, detail, sprout)
            if detail == 2 and rows == 3:
                plant((x + .068, soil, z - .095), h * .73, r * .614,
                      3 if i % 2 else kind, detail, sprout + 1)


def cedar(detail):
    bevel = .009 if detail == 2 else 0.
    box((0, .035, 0), (2.073, .524, .913), "54392b", PLAIN, .009)
    if detail:
        for side in (1, -1):
            for width, z in ((2.101, .47), (.915, 1.033)):
                with place(O, yaw((0 if width > 1 else pi / 2) + (0 if side == 1 else pi))):
                    box((0, .047, z), (width, .538, .054), "6f422c", WOOD, 0)
                    for j in (0, 1, 2):
                        box((0, .043 + .096 * j, z + .008), (width, .092, .063),
                            ("8e4f2b", "ad653b", "bb7846")[j], WOOD, bevel)
                    box((0, .313, z), (width + .031, .069, .089), JADE, ENAMEL, bevel)
                    if detail == 2:
                        box((0, .334, z + .047), (width + .023, .009, .006), BRASS, ALLOY, .002)
                        for i in (0, -1, 1):
                            mark_leaf((0, .078, z + .044), .177, .083, i * .78, GOLD)
                        for x in (-width * .304, width * .304):
                            box((x, .158, z + .039), (.057, .318, .019), "477867", ENAMEL, .005)
                            for y in (.047, .259):
                                rivet((x, y, z + .049), Z, .014, GOLD)
            for end in (-1, 1):
                box((side * 1.044, .044, end * .454), (.132, .623, .132), "965438", WOOD, bevel)
                box((side * 1.044, .317, end * .454), (.132, .085, .132), BRASS, ALLOY, bevel)
    else:
        box((0, .012, 0), (2.18, .527, 1.02), "995c38", WOOD, 0.)
        box((0, .28, 0), (2.22, .062, 1.04), JADE, ENAMEL, 0.)
    border(.295, (2.027, .838), detail, 27041, [1, 3, 3, 0, 5, 4])


def brick(detail):
    # Bonded arc bricks surround a stadium-shaped planter. The two courses
    # have offset vertical joints, covered by a ring of sandstone coping.
    n = (8, 12, 24)[detail]
    for x in (-.59, .59):
        turn((x, 0, 0), [(-.23, .491), (.29, .491)], "945845" if not detail else "b1876b",
             PLAIN, n)
        turn((x, 0, 0), [(.289, .449), (.293, .449)], "503725", PLAIN, n)
    box((0, .029, 0), (1.18, .522, .98), "b88162", PLAIN, 0.)
    box((0, .289, 0), (1.18, .019, .886), "4f3529", PLAIN, 0.)
    if detail:
        palette = ("b3694b", "b65a3b", "b74f39", "ca7551", "d17a54")
        for side in (-1, 1):
            with place(O, yaw(0 if side > 0 else pi)):
                for i, (height, depth, width, pieces) in enumerate([
                    (-.056, .34, .091, 5), (.177, .118, .092, 6), (.284, .09, .105, 5)
                ]):
                    paint = (lambda: shade("dcab7b", rr(.91, 1.07))) if i == 2 else (lambda: choose(palette))
                    for j in range(pieces):
                        x = -.59 + (j + .5) * 1.18 / pieces
                        box((x, height, .46), (1.18 / pieces - .004, depth, width), paint(), PLAIN,
                            .011 if detail == 2 else 0.)
                    curves = pieces + 1
                    a = pi * .5 / curves
                    for j in range(curves):
                        with place((.59, 0, 0), yaw((2 * j + 1) * a)):
                            box((0, height, .445), (.993 * sin(a), depth, width),
                                paint(), PLAIN, .014 if detail == 2 else 0.)
    border(.288, (2.002, .847), detail, 4285, [3, 2, 4, 2, 0])


def window_box(linen, detail):
    rim = .009 if detail == 2 else 0.
    box((0, .68, 0), (1.214, .206, .252), "995635", WOOD, rim)
    box((0, .794, 0), (1.226, .052, .29), PAINT if linen else JADE, ENAMEL, rim)
    if detail:
        box((0, .819, 0), (1.164, .021, .225), "564233", PLAIN, .005)
        for x in (-.495, 0, .495):
            box((x, .673, .132), (.049, .196, .012), BRASS, ALLOY, .004)
            if detail == 2:
                rivet((x, .728, .14), Z, .014, GOLD)
        for x in (-.434, .434):
            box((x, .557, -.03), (.055, .043, .313), JADE, ENAMEL, rim)
            box((x, .684, -.156), (.055, .396, .046), JADE, ENAMEL, rim)
    palette = [3, 0, 5, 4] if linen else [2, 3, 2, 0]
    border(.816, (1.139, .081), detail, 1565 if linen else 9546, palette, 1, 9)
