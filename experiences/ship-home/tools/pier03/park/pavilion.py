# SPDX-License-Identifier: GPL-3.0-or-later
"""Octagonal Echo Orchard pavilions, from mortised pile caps to the finial."""
from math import cos, pi, sin, tan, tau

from forge import (
    ALLOY, CANVAS, ENAMEL, PLAIN, WOOD, O, X, Y, Z, add, beam, box, choose, cyl,
    ell, hoop, meshes, mix, norm, pitch, place, rr, scale, shade, sub, tube, turn, yaw,
)
from furniture import INK, OAK, SAGE, acorn, arc, crest
from flowers import window_box
from quay import BRASS, BRONZE, GOLD, IVORY, JADE, PAINT, cap, mark_leaf, rivet

HALF = pi / 8
WIDTH = tan(HALF)
POSTS = 1.945
EDGE = 2.05
RADIUS = POSTS / cos(HALF)
CREAM = "f2d9a5"
RED = "a34f37"


def deck(linen, detail):
    # Eight clipped runs meet at mitred seams around a brass centrepiece.
    # The dark timber underneath is visible in the shadow line between boards.
    with place(O, yaw(HALF)):
        turn(O, [(-.204, 2.204), (-.014 if detail else 0., 2.217)],
             "6c422c" if detail else "af6d42", WOOD, 8)
        if detail:
            turn(O, [(-.02, .426), (.002, .426)], RED if linen else JADE, ENAMEL, 8)
    if not detail:
        return
    m = meshes[WOOD]
    boards = 10 if detail == 2 else 5
    hoop((0, .003, 0), .348, .014, BRASS, ALLOY, 24, 5)
    for i in range(8):
        with place(O, yaw(i * pi / 4)):
            for j in range(boards):
                near = .394 + (EDGE - .394) * j / boards + .003
                far = .394 + (EDGE - .394) * (j + 1) / boards - .003
                c = shade("b77445" if j < boards - 1 else "895338", rr(.91, 1.09))
                seed = (rr(0, 1), rr(0, 1))
                old = []
                for dx, y, level in [(0, -.043, .66), (0, -.006, .86), (.006, 0., 1.)]:
                    row = []
                    for z, sign in [(near + dx, -1), (near + dx, 1), (far - dx, 1), (far - dx, -1)]:
                        x = sign * (z * WIDTH - .002 - dx)
                        normal = Y if y == 0 else norm((sign * .61, .71, -1 if z < near + .01 else 1))
                        row.append(m.vertex((x, y, z), normal, shade(c, level), x * .36 + seed[0], z * .71 + seed[1]))
                    row.append(row[0])
                    if old and detail == 2:
                        m.connect(old, row)
                    old = row
                m.quad(*row[:4])
                if detail == 2 and j > 0:
                    for sign in (-1, 1):
                        z = (far + near) * .5
                        cap((sign * (z * WIDTH - .052), .0005, z), .014, BRASS, 6)
            with place((0, .005, .048), pitch(-pi / 2)):
                mark_leaf((0, -.26, 0), .247, .126, 0, GOLD)
            box((0, -.125, 2.044), (1.681, .119, .04), PAINT if linen else JADE, ENAMEL, .007)
            if detail == 2:
                box((0, -.143, 2.066), (1.68, .016, .009), BRASS, ALLOY, 0)
                for x in (-.641, .641):
                    rivet((x, -.112, 2.069), Z, .023, GOLD)
    turn(O, [(.001, .114), (.009, .096)], BRASS, ALLOY, 16)


def pillar(linen, detail):
    painted = SAGE if linen else INK
    timber = "cd9352" if linen else "a45e32"
    # Pile and shoe reach the low side of a bank, with X-bracing at each bay.
    # Carry each roof rib to its post. The fabric dome bears higher on
    # the shoulder than the countercurved copper roof.
    crest_y = 2.886 if linen else 2.562
    if not detail:
        box((0, (2.4 + crest_y) * .5, 0), (.138, crest_y - 2.349, .137), painted, ENAMEL, 0)
        box((0, .463, 0), (.158, 3.974, .158), timber, WOOD, 0)
        return
    box((0, -.816, 0), (.197, 1.403, .197), "795033", WOOD, .014 if detail == 2 else 0)
    box((0, -.237, 0), (.213, .066, .213), painted, ENAMEL, 0)
    n = 10 if detail == 2 else 6
    turn(O, [(0., .126), (.067, .126), (.113, .097), (.228, .097),
             (.286, .116), (.342, .116), (.42, .079)], painted, ENAMEL, n)
    turn(O, [(.402, .079), (.672, .076), (1.897, .069), (2.09, .073), (2.28, .101)],
         timber, WOOD, n, False)
    turn(O, [(2.18, .089), (2.21, .116), (2.262, .107), (2.313, .139), (2.43, .139)],
         painted, ENAMEL, n)
    turn(O, [(2.402, .118), (2.473, .071), (crest_y - .046, .062), (crest_y, .083)], timber, WOOD, n)
    if linen:
        beam((0, 2.439, .008), (0, 2.582, .291), .066, .067, OAK, WOOD, .011)
        beam((0, 2.456, -.034), (0, 3.032, -.286), .062, .07, OAK, WOOD, .011)
        turn(O, [(2.523, .089), (2.579, .103), (2.666, .067)], PAINT, ENAMEL, n)
        if detail == 2:
            turn(O, [(2.535, .096), (2.571, .106)], BRASS, ALLOY, n, False)
    if detail == 2:
        for h, r, w in [(.07, .124, .027), (.301, .119, .028), (.431, .084, .032),
                        (.846, .09, .077), (1.938, .083, .067), (2.185, .112, .036), (2.331, .146, .028)]:
            turn(O, [(h, r), (h + w, r)], GOLD, ALLOY, n, False)
        for i in range(5):
            with place(O, yaw(tau * i / 5)):
                mark_leaf((0, .899, .082), .171, .043, 0, BRASS)
                mark_leaf((0, 1.971, .081), .159, .043, pi, GOLD)
        rivet((0, -.246, .112), Z, .018, GOLD)


def rail(linen, detail):
    # Every visible couplet mirrors around its centre, including the inner face.
    rim = .014 if detail == 2 else 0.
    box((0, .867, 0), (1.56, .089, .121), "ad6235", WOOD, rim)
    box((0, .228, 0), (1.542, .071, .074), "8a4c2e", WOOD, rim)
    if detail == 2:
        box((0, .816, 0), (1.531, .025, .084), GOLD, ALLOY, .004)
    for j in (-1, 0, 1):
        with place((j * .479, .524, 0)):
            width = .217
            color = SAGE if linen else JADE
            for end in (-1, 1):
                if detail == 2:
                    px, py = (width, .256) if linen else (.263, .333)
                    loop = [(0, -.267, 0), (end * px * .62, -py * .47, 0),
                            (end * width, 0, 0), (end * px * .62, py * .47, 0), (0, .27, 0)]
                    tube(loop, .024, color, ENAMEL, 5)
                elif detail:
                    beam((0, -.27, 0), (end * width, 0, 0), .033, .034, color, ENAMEL, 0)
                    beam((end * width, 0, 0), (0, .268, 0), .033, .034, color, ENAMEL, 0)
            if detail == 2:
                ring = arc(O, .118, .143, 0, tau, 12)
                tube(ring, .014, BRASS, ALLOY, 4, closed=True)
                for side in (-1, 1):
                    tube([(0, .14 * side, 0), (0, .266 * side, 0)], .017, BRASS, ALLOY, 5)
                mark_leaf((0, -.132, 0), .258, .114, .19 if linen else -.11, GOLD)
            if not detail:
                box(O, (.053, .564, .064), color, ENAMEL, 0)


def lintel(linen, detail, door):
    tone = SAGE if linen else INK
    box((0, 2.385, 0), (1.711, .181, .133), "9c532e", WOOD, .013 if detail == 2 else 0.)
    if not detail:
        return
    if linen:
        for side in (-1, 1):
            beam((side * .79, 2.788, 0), (side * .403, 2.437, 0),
                 .043, .064, "aa6138", WOOD, .009)
        if detail == 2:
            # Pierced gable panel with an orchard sprig at its foot.
            tube(arc((0, 2.47, 0), .378, .246, 0., pi, 18), .019, SAGE, ENAMEL, 6)
            crest((0, 2.469, 0), .243, GOLD)
    box((0, 2.334, .058), (1.592, .042, .03), tone, ENAMEL, 0)
    for side in (-1, 1):
        # A carved knee follows the lower quarter of a circle. The brass
        # scroll below it joins the capital and the beam without crossing the door.
        sweep = arc((side * .266, 1.817, 0), .535, .523,
                    0 if side > 0 else pi, pi / 2, 8 if detail == 2 else 4)
        tube(sweep, .039, tone, ENAMEL, 7 if detail == 2 else 4)
        if detail == 2:
            trim = arc((side * .266, 1.817, .036), .535, .523,
                       0 if side > 0 else pi, pi / 2, 9)
            tube(trim, .009, GOLD, ALLOY, 4)
            knot = arc((side * .664, 2.209, 0), .083, .083, 0, tau, 10)
            tube(knot, .015, BRASS, ALLOY, 5, closed=True)
            rivet((.629 * side, 2.334, .08), Z, .017, GOLD)
    if door:
        box((0, 2.372, .06), (.527, .138, .055), tone, ENAMEL, .013)
        if detail == 2:
            for side in (-1, 1):
                with place((0, 2.346, .087)):
                    mark_leaf((.082 * side, 0, 0), .144, .043, -side * 1.43, BRASS)
            crest((0, 2.318, .09), .102, GOLD)


def panel(linen, detail, bay):
    # Each gore spans 45 degrees. Its actual surface is sampled in (edge,
    # radius) coordinates so the convexity, seams and ceiling always agree.
    count = (4, 16, 24)[detail] if linen else (2, 4, 10)[detail]
    vertical = (3, 5, 11)[detail]
    finish = CANVAS if linen else ENAMEL
    colors = ("e9b65c", "fff1c2") if linen else ("377c72", "3e8474")
    col = colors[bay % 2]
    m = meshes[finish]

    def surface(u, t):
        u = u * 2 - 1
        x = sin(HALF * u)
        z = cos(HALF * u)
        radius = .057 + 2.404 * t
        # The linen is raised into a dome, the copper has a swept eave.
        if linen:
            height = 2.578 + .991 * max(0., 1. - t * t) ** .72
            height += .058 * (1. - u * u) * t + .013 * sin(4 * pi * u) * t
            z -= .048 * (1. - u * u) * t
        else:
            height = 2.539 + 1.113 * (1. - t) ** 1.72
            height += .064 * (u * t) ** 2 + .034 * (1. - u * u) * sin(pi * t)
            z -= .069 * (1. - u * u) * t
        return radius * x, height, radius * z

    prev = []
    for i in range(vertical + 1):
        t = i / vertical
        row = []
        for j in range(count + 1):
            u = j / count
            p = surface(u, t)
            dy = sub(surface(u, min(1., t + .04)), surface(u, max(0., t - .04)))
            slope = -dy[1] / max(.001, dy[2])
            n = norm(((u - .5) * (.23 if linen else -.137), 1., slope))
            tint = shade(col, (.813 if i == vertical else 1.) * (.81 if j in [0, count] and detail else 1.))
            row.append(m.vertex(p, n, tint, t * 1.347, u * 1.184))
        if prev:
            m.connect(prev, row)
        prev = row
    edge = [surface(j / count, 1.) for j in range(count + 1)]
    if detail:
        seam = [surface(0., i / vertical) for i in range(vertical + 1)]
        tube(seam, .019 if linen else .022, "c68136" if linen else GOLD, ALLOY, 6 if detail == 2 else 4)
        # The carved timber ribs are also visible from the benches.
        tube([add(pt, (0, -.047, 0)) for pt in seam], .046, OAK, WOOD, 6)
        if detail == 2:
            for k in (.25, .5, .75):
                rib = [surface(k, i / vertical) for i in range(vertical + 1)]
                if linen:
                    tube(rib, .005, CREAM, CANVAS, 4)
                else:
                    tube(rib, .011, "35635b", ENAMEL, 5)
            if not linen:
                for t in (.36, .593, .796, .93):
                    tube([surface(j / count, t) for j in range(count + 1)], .009, "497f6f", ENAMEL, 4)
    # A pleated or lacquered fascia is readable from across the clearing.
    mat = CANVAS if linen else ENAMEL
    valance = meshes[mat]
    top = []
    bottom = []
    hem = []
    for j, p in enumerate(edge):
        u = j / count
        depth = (.098 + .147 * abs(sin(u * pi * 4)) ** .57) if linen else .144
        end = add(p, (0, -depth, -.013))
        color = ("b45439" if bay % 2 else "df7e33") if linen else "265855"
        top.append(valance.vertex(p, Z, color, u, 0))
        bottom.append(valance.vertex(end, Z, shade(color, .86), u, .19))
        hem.append(end)
    valance.connect(top, bottom)
    if detail:
        tube(hem, .012 if linen else .017, CREAM if linen else GOLD, ALLOY, 5)
        tube(edge, .016, GOLD if linen else BRASS, ALLOY, 5)
        if detail == 2:
            for j in (range(3, count, 6) if linen else range(1, count, 2)):
                x, y, z = edge[j]
                with place((x, y - (.176 if linen else .101), z + .006)):
                    if linen:
                        crest(O, .118, CREAM, CANVAS)
                    else:
                        for side in (-1, 1):
                            mark_leaf(O, .128, .044, 1.22 * side, GOLD)


def pavilion(linen, detail):
    deck(linen, detail)
    for i in range(8):
        with place(O, yaw((i + .5) * pi / 4)):
            with place((0, 0, RADIUS)):
                pillar(linen, detail)
        with place(O, yaw(i * pi / 4)):
            with place((0, 0, POSTS)):
                lintel(linen, detail, i == 0)
                if i:
                    rail(linen, detail)
                if detail:
                    for side in (-1, 1):
                        beam((side * .774, -.659, 0), (side * .336, -.151, 0), .077, .082, "6e422a", WOOD, 0.)
            if i in (1, 7):
                with place((0, 0, 2.114)):
                    window_box(linen, detail)
            panel(linen, detail, i)
    n = (6, 10, 16)[detail]
    # The eight ribs end in a turned ridge boss carrying a central acorn.
    turn(O, [(3.29, .094), (3.418, .177), (3.608, .245), (3.71, .111),
             (3.83, .041), (3.944, .036)], "a85938" if linen else INK, ENAMEL, n)
    ell((0, 3.932, 0), (.082, .139, .082), GOLD, ALLOY, n, 6)
    if detail:
        for y, radius in [(3.442, .178), (3.615, .242), (3.707, .122)]:
            hoop((0, y, 0), radius, .019, BRASS, ALLOY, n, 5)
        if linen:
            for i in range(6):
                with place(O, yaw(i * pi / 3)):
                    with place((0, 3.806, 0), pitch(.69)):
                        mark_leaf(O, .219, .097, 0., BRASS)
    cyl((0, 2.538, 0), (0, 3.426, 0), .017, BRASS, ALLOY, n)
    acorn((0, 2.32, 0), detail)


def cupola(detail):
    pavilion(False, detail)


def linen(detail):
    pavilion(True, detail)
