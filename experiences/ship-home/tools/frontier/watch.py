# SPDX-License-Identifier: GPL-3.0-or-later
"""Harbour watch. Octagonal lantern house under a local wind cap."""
from kit import *  # noqa: F401, F403

CENTRE = (4.13, 0., -2.95)


def tower():
    with place(CENTRE):
        # Inclined heavy legs, open diagonals, ring beam and a small stores
        # cabinet behind the ladder. The top landing surrounds all four sides.
        for sx in SIDES:
            for sz in SIDES:
                a, b = (sx*.806, 0, sz*.806), (sx*.582, 2.403, sz*.582)
                beam(a, b, .187, .187, CEDAR, WOOD)
                socket(a, .173, .178, INK)
                cyl(mix(a, b, .065), mix(a, b, .105), .141, BRASS, ALLOY, 8)
                beam(mix(a, b, .655), (sx*.973, 2.337, sz*.756), .121, .104, TEAK)
                if sx > 0:
                    beam(mix(a, b, .198), (sx*.641, 1.894, -sz*.623), .087, .081, INK, ENAMEL)
                beam(mix(a, b, .108), (-sx*.643, 2.15, sz*.625), .083, .094, INK, ENAMEL)
        for s in SIDES:
            box((-1.354, 1.216, .266*s), (.083, 2.432, .061), IVORY, ENAMEL)
            beam((-1.354, .824, .266*s), (-.353, .824, .316*s), .056, .063, IRON, ALLOY)
            tube([(-1.354, 2.2, .266*s), (-1.354, 2.682, .266*s), (-1.278, 2.766, .266*s),
                  (-1.176, 2.761, .266*s), (-1.154, 2.491, .266*s)], .029, BRASS, ALLOY)
        for i in range(10):
            cyl((-1.373, .146+.236*i, -.267), (-1.373, .146+.236*i, .267), .026, BRASS, ALLOY, 8)
        trunk((.049, 0, .032), .87, .71, .887, WHITE)
        trunk((.031, .721, .01), .762, .593, .834, IVORY)
        # A projecting octagonal gallery around the illuminated lookout.
        for y, h, r, c, finish in [
            (2.209, .131, 1.229, INK, ENAMEL), (2.34, .062, 1.336, BRASS, ALLOY),
            (2.402, .095, 1.337, TEAK, WOOD), (2.497, .096, .879, WHITE, HULL),
            (2.593, .215, .815, INK, ENAMEL), (2.808, .06, .888, BRASS, ALLOY),
            (2.868, .827, .793, "277586", WINDOW), (3.695, .135, .851, INK, ENAMEL),
            (3.83, .172, .973, WHITE, HULL), (4.002, .058, 1.158, BRASS, ALLOY)
        ]:
            cyl((0, y, 0), (0, y+h, 0), r, c, finish, 8)
        for i in range(8):
            with place(O, yaw(i*pi/4)):
                seat((0, 2.49, 1.267), .526, .029)
                if i not in (5, 6):
                    for y, d in [(2.719, .035), (2.973, .061)]:
                        beam((0, y, 1.267), (.896, y, .896), d, d, BRASS, ALLOY, .009)
                box((0, 3.27, .792), (.09, .891, .11), IVORY, ENAMEL)
                beam((0, 3.416, .807), (0, 4.052, 1.148), .069, .081, CEDAR)
                beam((0, 3.55, .792), (.56, 3.55, .56), .054, .052, BRASS, ALLOY)
                beam((.013, 3.614, .791), (.537, 3.614, .558), .048, .052, MILK, LIGHT)
                if i % 2:
                    cyl((0, 3.786, .769), (0, 3.786, 1.14), .032, BRASS, ALLOY, 6)
                    lantern((0, 3.602, 1.116), .97)
        # A long-range oil-glass optic in a brass gimbal over the gallery.
        with place((0, 3.193, 0), yaw(-pi/2)):
            for z, r, length_, c, mat in [
                (.817, .241, .14, INK, ENAMEL), (.957, .187, .254, IVORY, ENAMEL),
                (1.211, .218, .117, BRASS, ALLOY), (1.328, .178, .044, INK, ENAMEL),
                (1.372, .142, .027, MINT, LENS),
            ]:
                cyl((0, 0, z), (0, 0, z+length_), r, c, mat, 12)
        # Pennants bridge above the approach between two dedicated fastenings.
        beam((-.616, 3.775, .616), (-.896, 3.775, .896), .054, .061, INK, ENAMEL)
    festoon((3.234, 3.775, -2.054), (3.054, 3.168, 1.427), .49, 9)


def crown(biome):
    # Proportions and curvature are tied to the local weather. The octagonal
    # mounting ring, gallery, freestanding optic and windows never change.
    profiles = {
        "fen": [(1.372, .11), (.98, .15), (.59, .404), (.282, .96)],
        "reed": [(1.282, 0), (1.144, .27), (.727, .626), (.161, 1.52)],
        "orchard": [(1.327, 0), (1.211, .336), (.957, .679), (.552, .868), (.214, .908)],
        "autumn": [(1.361, 0), (1.101, .073), (.597, .412), (.931, .524), (.571, .688), (.263, 1.168)],
        "prism": [(1.293, 0), (.914, .455), (.582, .31), (.22, .609)],
        "ember": [(1.277, 0), (1.146, .235), (.753, .441), (.469, .441)],
        "steppe": [(1.343, .153), (.891, .098), (.635, .217), (.301, .518)],
    }
    profile = profiles[biome]
    facets = 12 if biome in ("prism", "reed", "orchard") else 8

    def point(i, k):
        a = tau*i/facets
        r, h = profile[k]
        if k == 0 and biome in ("fen", "steppe", "prism"):
            h += (.32 if biome == "fen" else .258)*(i % 2)
        return r*sin(a), h, r*cos(a)

    for i in range(facets):
        for j in range(len(profile)-1):
            a, b = point(i, j), point(i+1, j)
            k = TRIM if (i % 3 == 0 and biome != "ember") or (biome == "autumn" and j == 2) else FLY
            panel(a, b, point(i+1, j+1), point(i, j+1), WHITE, k)
            if j == 0:
                panel(a, b, madd(b, Y, -.099), madd(a, Y, -.099), INK, ENAMEL, a)
                beam(a, b, .042, .038, BRASS, ALLOY, .007)
                inner = [(p[0]*.73, -.05, p[2]*.73) for p in (a, b)]
                panel(madd(a, Y, -.099), madd(b, Y, -.099), inner[1], inner[0],
                      CEDAR, WOOD, scale(Y, -1))
        tube([point(i, k) for k in range(len(profile))], .027, BRASS, ALLOY, 6)
    r, top = profile[-1]
    socket((0, top-.018, 0), r+.042, .098, INK)
    if biome == "prism":
        for i in range(6):
            with place(O, yaw(i*tau/6)):
                with place((0, .36, .633), pitch(.375)):
                    turn(O, [(0, .063), (.478, .122), (.801+.264*(i % 2), .004)],
                         "88faff", GLOW, 5)
    if biome == "ember":
        for s in SIDES:
            with place((.087, .396, .255*s)):
                socket(O, .157, .893, INK)
                for y in [.21, .409, .897]:
                    socket((0, y, 0), .171, .044, BRASS, ALLOY)
                socket((0, .941, 0), .123, .156, "ff874c", LENS)
                socket((0, 1.091, 0), .209, .095, IRON)
    else:
        socket((0, top+.067, 0), .126, .25, BRASS, ALLOY)
        lantern((0, top+.49, 0), 1.069)
        socket((0, top+.676, 0), .096, .104, BRASS, ALLOY)
    flag_x = .321 if biome == "ember" else 0.
    cyl((flag_x, top+.037, 0), (flag_x, top+1.488, 0), .033, INK, ALLOY, 7)
    socket((flag_x, top+1.48, 0), .061, .098, MILK, LIGHT)
    with place((flag_x, top+1.127, 0), yaw(.619)):
        pennon(O, 1.24, .526)
