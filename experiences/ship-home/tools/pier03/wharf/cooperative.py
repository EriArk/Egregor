# SPDX-License-Identifier: GPL-3.0-or-later
"""Echo Orchard packing house. Coordinates are relative to the working press's
parent, so the original staff, moving parcel and service anchors stay in place.
"""

from itertools import pairwise
from math import atan2, hypot, pi

from botanics import little_pot, trailing_vine
from forge import (
    ALLOY, ENAMEL, PLAIN, WOOD, O, X, Y, Z,
    beam, box, cyl, hanging, hoop, pitch, place, rand, roll, rounded,
    rr, scale, shade, turn, yaw,
)
from nursery import banner, canvas_roof, festival_light, pillar
from quay import (
    BRASS, BRONZE, GOLD, IVORY, JADE, LOG, TABLETOP,
    bollard, cap, hawser, lamp_post, mark_leaf, plank_zone, rivet,
)

TEAL = "275969"
INK = "203942"
HAZEL = "974c2c"


def lintel(center, width, height, emblem=True):
    """A rolled timber name plate, with space for the dynamic text."""
    with place(center, pitch(pi / 2)):
        rounded(O, (width, 0.123, height), LOG, WOOD, 0.081, 0.02)
        rounded((0, 0.054, 0), (width - 0.034, 0.035, height - 0.029), BRASS, ALLOY, 0.074, 0.012)
        rounded((0, 0.069, 0), (width - 0.088, 0.022, height - 0.077), INK, ENAMEL, 0.059, 0.009)
        for sign in [-1, 1]:
            x = (width * 0.5 - 0.099) * sign
            cap((x, 0.08, 0), 0.022, GOLD)
            if emblem:
                with place((x - 0.156 * sign, 0.081, 0.075), pitch(-pi / 2)):
                    for side in (-1, 0, 1):
                        mark_leaf((side * 0.004, 0, 0), 0.19 - 0.067 * abs(side), 0.058, side * 0.88, GOLD)


def promenade():
    rand.seed(33015)
    # Top of the first board is 9 mm above the terrace. At x=-11.94 the
    # canted timbers meet the level boardwalk without a lip.
    length = hypot(2, 0.105)
    with place((-12.94, -0.0525, -1.635), roll(atan2(0.105, 2))):
        box((0, -0.129, 0), (length, 0.08, 3.24), LOG, WOOD)
        plank_zone(-length / 2, length / 2, 1.645, -1.645, 7, False)
    box((-7.535, -0.119, -1.635), (8.81, 0.073, 3.244), LOG)
    plank_zone(-11.94, -3.13, 0.01, -3.28, 27, False)
    # The loading rail bounds only one side. The near side serves the plots.
    for z in (-3.27, -0.003):
        box((-7.535, -0.088, z), (8.81, 0.109, 0.05), HAZEL, WOOD, 0.008)
        for i in range(8):
            x = -11.72 + i * 1.192
            box((x, -0.084, z), (0.118, 0.108, 0.059), BRONZE, ALLOY, 0.008)
            rivet((x, -0.081, z + (0.031 if z > -1.0 else -0.031)), Z, 0.012, GOLD)
    posts = [-11.683, -8.92, -6.15, -3.45]
    for i, x in enumerate(posts):
        if i in (0, 2):
            lamp_post((x, 0, -3.05), 1.136, i == 0)
        else:
            bollard((x, 0, -3.05))
    for a, b in pairwise(posts):
        for h in (0.38, 0.612):
            hawser((a, h, -3.05), (b, h, -3.05), 0.114, 0.022)
    for x in (-10.096, -8.866):
        cyl((x, 0.006, -3.098), (x, 1.176, -3.098), 0.04, JADE)
        for y in (0.103, 0.792, 1.152):
            cyl((x, y, -3.098), (x, y + 0.049, -3.098), 0.056, BRASS)
    lintel((-9.48, 1, -3.151), 1.91, 0.368, False)


def deck():
    box((0, -0.132, -0.64), (6.221, 0.073, 5.24), LOG)
    plank_zone(-3.13, 3.13, 2, -3.28, 16)
    for z in (-3.084, 1.807):
        xs = [-2.906, -1.463, 0, 1.463, 2.906]
        for x in xs:
            # Notched hardwood posts with iron feet and short brass ferrules.
            with place((x, 0.0, z)):
                box((0, 0.33, 0), (0.132, 0.66, 0.132), LOG, WOOD, 0.016)
                for h in (0.05, 0.567):
                    box((0, h, 0), (0.151, 0.092, 0.151), BRONZE, ALLOY, 0.009)
                box((0, 0.678, 0), (0.169, 0.058, 0.169), BRASS, ALLOY, 0.017)
                cap((0, 0.708, 0), 0.032, GOLD)
        for h in (0.239, 0.51):
            for a, b in pairwise(xs):
                box(((a + b) / 2, h, z), (b - a - 0.105, 0.071, 0.068), HAZEL, WOOD, 0.012)
                for x in (a + 0.1, b - 0.1):
                    box((x, h, z), (0.046, 0.078, 0.079), BRASS, ALLOY, 0.006)
    for y in (0.24, 0.51):
        box((2.906, y, -0.638), (0.091, 0.113, 4.78), JADE, ENAMEL, 0.014)


def beamwork():
    # The curved roof shares its seam and canvas profiles with the nursery.
    # Reverse it to face the garden, with an ink-blue sail and a flax lining.
    with place((0, 0, -0.59), (scale(X, -1.035), Y, scale(Z, -1.035))):
        canvas_roof("276675", "f9d893")
    for x in (-2.68, 2.68):
        with place(O, yaw(pi)):
            pillar(-x, 0.76, True)
            pillar(-x, -1.62, False)
        box((x, 0.454, 0.435), (0.109, 0.849, 2.233), TEAL, ENAMEL, 0.022)
        box((x, 0.891, 0.435), (0.153, 0.077, 2.276), HAZEL, WOOD, 0.018)
        for i in range(9):
            box((x, 0.45, -0.522 + 0.238 * i), (0.134, 0.665, 0.207), shade(LOG, rr(0.9, 1.3)), WOOD, 0.01)
        box((x, 2.694, 0.411), (0.145, 0.143, 3.319), LOG, WOOD, 0.018)
        beam((x, 2.338, -0.75), (x, 2.67, -1.213), 0.087, 0.085, HAZEL)
    for z in (-0.76, 1.62):
        box((0, 2.688, z), (5.486, 0.134, 0.169), LOG, WOOD, 0.018)
        box((0, 2.688, z - 0.084), (5.351, 0.026, 0.018), BRASS, ALLOY, 0.006)
    for side in (-1, 1):
        x = 2.19 * side
        beam((x, 2.667, -0.78), (x, 2.667, -1.285), 0.089, 0.071, HAZEL)
        festival_light((x, 2.657, -1.225))
        with hanging(251 if side > 0 else 252), place((2.678 * side, 2.631, -1.229), yaw(pi)):
            banner(O, side * 0.24, 0.437)
        for z in (-1.295, -0.765):
            box((side * 1.167, 2.637, z), (0.091, 0.285, 0.067), LOG, WOOD, 0.011)
        beam((side * 1.167, 2.607, -1.295), (side * 1.167, 2.677, -0.765), 0.074, 0.067, BRASS)
    with place((0, 2.30, -1.284), yaw(pi)):
        lintel(O, 3.94, 0.559)
    # The two inherited dome lights are suspended from this transom.
    box((0, 2.594, -0.54), (4.938, 0.094, 0.105), HAZEL)
    for x in (-1.97, 1.97):
        beam((x, 2.594, -0.54), (x, 2.679, -0.76), 0.085, 0.076, LOG)


def shelves():
    # Open centre window between slatted storage bays. Seed tins and potted
    # seedlings share the counter's enamel livery without blocking the crew.
    for s in (-1, 1):
        xc = 1.916 * s
        for i in range(7):
            box((xc + (i - 3) * 0.199, 1.043, 1.637), (0.191, 2.082, 0.081),
                shade("784b36", rr(0.86, 1.16)), WOOD, 0.01)
        for y in (0.535, 1.081, 1.662):
            rounded((xc, y, 1.461), (1.404, 0.079, 0.395), TABLETOP, WOOD, 0.033, 0.012, 3)
            box((xc, y - 0.014, 1.266), (1.333, 0.034, 0.023), BRASS, ALLOY, 0.004)
            for i in range(4):
                x = xc + (i - 1.5) * 0.332
                if y > 1.6 and i == 2:
                    little_pot((x, y + 0.041, 1.415), 0.139, 1 if s > 0 else 3, True)
                    continue
                height = rr(0.155, 0.298)
                with place((x, y + 0.041, 1.443)):
                    turn(O, [(0, 0.101), (0.025, 0.112), (height - 0.026, 0.111),
                             (height, 0.101)], (JADE, "da6838", TEAL, "bd9245")[i], ENAMEL, 12)
                    cyl((0, height, 0), (0, height + 0.024, 0), 0.112, BRASS, ALLOY, 10)
                    box((0, height * 0.49, -0.113), (0.097, 0.073, 0.008), IVORY, PLAIN, 0.003)
                    box((0, height * 0.49, -0.118), (0.054, 0.009, 0.004), TEAL, PLAIN, 0)
        with place((1.302 * s, 1.704, 1.33), yaw(pi)):
            trailing_vine(O, 0.099, 0.351, 0.074, s > 0)
    for x in (-1.194, 1.194):
        box((x, 1.294, 1.62), (0.094, 1.808, 0.094), LOG, WOOD, 0.016)
    box((0, 2.101, 1.62), (5.376, 0.098, 0.121), LOG, WOOD, 0.016)
    box((0, 0.427, 1.61), (2.419, 0.849, 0.11), HAZEL, WOOD, 0.013)
    rounded((0, 0.843, 1.61), (2.563, 0.109, 0.233), TABLETOP, WOOD, 0.035, 0.014, 3)


def counter():
    # Keep the live display and rollers unobstructed. Fit a brass bezel over
    # the existing panel, then bind the loose vertical staves at both ends.
    for h in (0.083, 0.477):
        box((0.05, h, -0.835), (2.599, 0.039, 0.022), GOLD, ALLOY, 0.006)
    for side in (-1, 1):
        x = 0.05 + 1.278 * side
        box((x, 0.28, -0.835), (0.044, 0.434, 0.023), BRASS, ALLOY, 0.005)
        for h in (0.083, 0.478):
            rivet((x, h, -0.852), scale(Z, -1), 0.016, BRONZE)
        for xx in (1.475, 1.85, 2.543):
            x = xx * side
            box((x, 0.283, -0.765), (0.071, 0.547, 0.071), LOG, WOOD, 0.013)
            for h in (0.084, 0.512):
                box((x, h, -0.783), (0.09, 0.085, 0.062), BRASS, ALLOY, 0.011)
                rivet((x, h, -0.813), scale(Z, -1), 0.014, GOLD)
        with place((1.665 * side, 0.163, -0.754), yaw(pi)):
            for sign in (-1, 0, 1):
                mark_leaf((0, 0.01, 0), 0.229 - abs(sign) * 0.075, 0.076, sign * 0.815, GOLD)
    for z in (-0.751, 0.119):
        box((-0.187, 0.573, z), (3.951, 0.077, 0.053), HAZEL, WOOD, 0.012)
        box((-0.187, 0.59, z), (3.956, 0.023, 0.061), BRASS, ALLOY, 0.004)


def guard_cases():
    # These guards fit the static shipping cases at either end of the
    # conveyor. The separately animated parcel travels between them.
    for x in (-2.25, 2.28):
        for y, z, w in ((0.012, -1.09, 0.49), (0.5, -1.12, 0.46)):
            with place((x, y, z)):
                d = w * 0.5
                for k in range(4):
                    col = shade("ad6136" if y > 0.2 else "366962", rr(0.91, 1.13))
                    box((0, (k + 0.5) * w * 0.24, -d - 0.003), (w, w * 0.24 - 0.006, 0.01), col, WOOD, 0.003)
                for sign in (-1, 1):
                    for h in (0.034, 0.96 * w - 0.034):
                        point = (sign * 0.34 * w, h, -d - 0.0135)
                        box(point, (0.062, 0.062, 0.016), BRASS, ALLOY, 0.005)
                        rivet((point[0], h, point[2] - 0.008), scale(Z, -1), 0.01, BRONZE)
                        box((sign * d, h, 0), (0.012, 0.031, w), HAZEL, WOOD, 0.004)
                    box((sign * d, 0.68 * w, 0), (0.015, 0.072, w * 0.44), LOG, WOOD, 0.005)
                    box((sign * (d + 0.008), 0.68 * w, 0), (0.009, 0.029, w * 0.31), INK, ENAMEL, 0.003)
                for line in (-0.013, 0.013):
                    box((0, w * 0.55 + line, -w * 0.51 - 0.013), (0.092, 0.008, 0.004), TEAL, PLAIN, 0)


def press_trim():
    with place((0.05, 0.28, -0.846), pitch(-pi / 2)):
        rounded(O, (2.52, 0.011, 0.36), INK, ENAMEL, 0.03, 0.004, 3)
    # The live dial's original needle remains proud of the cream face.
    with place((-2.26, 1.24, -0.115), pitch(-pi / 2)):
        hoop(O, 0.223, 0.014, BRASS, ALLOY, 24, 6)
        hoop((0, 0.011, 0), 0.201, 0.007, BRONZE, ALLOY, 24, 5)
        turn(O, [(0.018, 0.03), (0.055, 0.032), (0.059, 0.023)], GOLD, ALLOY, 12)
        cap((0, 0.059, 0), 0.011, BRONZE)
    for x in (2.05, 2.34):
        for h in (0.592, 0.911):
            hoop((x, h, -0.25), 0.143, 0.012, BRASS, ALLOY, 12, 5)
        turn((x, 1.01, -0.25), [(0, 0.09), (0.023, 0.083), (0.063, 0.053)], TEAL, ENAMEL, 12)
    for z in (-0.61, 0.027):
        for h in (0.628, 1.318):
            turn((1.32, h, z), [(0, 0.079), (0.022, 0.081), (0.047, 0.061)], BRASS, ALLOY, 12)
    for x in (1.119, 1.521):
        box((x, 1.44, -0.281), (0.053, 0.186, 0.879), BRONZE, ALLOY, 0.013)
        rivet((x, 1.44, -0.721), scale(Z, -1), 0.018, GOLD)


def packing_house():
    rand.seed(33017)
    deck()
    beamwork()
    shelves()
    counter()
    guard_cases()
    press_trim()
