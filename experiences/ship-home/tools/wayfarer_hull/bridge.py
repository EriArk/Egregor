# SPDX-License-Identifier: GPL-3.0-or-later
"""Low, illuminated model of the lounge behind the exterior glazing."""

from math import cos, pi, sin, tau

from common import (
    AMBER,
    BRIGHT,
    BRONZE,
    CARMINE,
    DARK,
    ICE,
    INK,
    IVORY,
    JADE,
    LINER,
    MINT,
    SIDES,
    STEEL,
    TEAL,
    envelope,
    glow,
    grid,
    insert,
    plate,
    skin,
    strip,
)
from forge import (
    ALLOY,
    CANVAS,
    ENAMEL,
    LEAF,
    LIGHT,
    WOOD,
    O,
    Y,
    Z,
    add,
    beam,
    box,
    cross,
    cyl,
    ell,
    hoop,
    mix,
    norm,
    pitch,
    place,
    roll,
    rounded,
    scale,
    smooth,
    sub,
    tube,
    turn,
    yaw,
)
from foundry import GLASS, LIT
from shell import CABIN_AT, CABIN_X, CABIN_Z, canopy, crown

# The windscreen narrows and sweeps aft towards the roof. The lower collar
# follows the curvature of the dish right around the pressure seam.
HOOD = [
    # Ellipse radii, height, dish-following weight, colour, next surface.
    (CABIN_X, CABIN_Z, 0.0, 1.0, INK, ALLOY),
    (3.185, 2.624, 0.036, 0.978, STEEL, ALLOY),
    (3.191, 2.624, 0.081, 0.91, BRIGHT, ALLOY),
    (3.119, 2.553, 0.157, 0.803, STEEL, ALLOY),
    (3.071, 2.513, 0.174, 0.79, DARK, ALLOY),
    (3.04, 2.487, 0.199, 0.773, INK, GLASS),
    (2.963, 2.422, 0.451, 0.596, INK, GLASS),
    (2.84, 2.314, 0.699, 0.413, INK, GLASS),
    (2.657, 2.158, 0.932, 0.246, INK, GLASS),
    (2.42, 1.971, 1.108, 0.123, INK, GLASS),
    (2.121, 1.732, 1.239, 0.041, INK, GLASS),
    (1.823, 1.49, 1.329, 0.0, DARK, ALLOY),
    (1.898, 1.561, 1.343, 0.0, STEEL, ALLOY),
    (1.918, 1.579, 1.365, 0.0, TEAL, ENAMEL),
    (1.904, 1.565, 1.422, 0.0, BRIGHT, ALLOY),
    (1.85, 1.521, 1.448, 0.0, JADE, ENAMEL),
    (1.75, 1.43, 1.462, 0.0, IVORY, ENAMEL),
    (1.64, 1.348, 1.505, 0.0, IVORY, ENAMEL),
    (1.462, 1.184, 1.56, 0.0, IVORY, ENAMEL),
    (1.17, 0.955, 1.63, 0.0, IVORY, ENAMEL),
    (0.78, 0.63, 1.69, 0.0, IVORY, ENAMEL),
    (0.36, 0.29, 1.721, 0.0, IVORY, ENAMEL),
    (0.0, 0.0, 1.727, 0.0, IVORY, ENAMEL),
]
DECK = 0.189
LOWER, UPPER = 5, 11
EXTRUSION = 128
SHIFT = 0.166


def at(i, a, bias=0.0):
    x, z = canopy(a)
    rx, rz, y, ratio, _, _ = HOOD[i]
    step = SHIFT * smooth(LOWER, UPPER, i)
    return ((rx + bias) * sin(a), y + crown(x, z) * ratio, CABIN_AT + step - (rz + bias) * cos(a))


def mullion(angle):
    """A box-section windscreen frame rolls under the upper flange."""

    def point(i):
        a = angle * (1.0 - 0.034 * smooth(LOWER, UPPER, i))
        p = at(i, a)
        up = norm(sub(at(i + 1, a), at(i - 1, a)))
        across = norm(sub(at(i, a + 0.001), at(i, a - 0.001)))
        outward = norm(cross(up, across))
        return p, across, outward

    shape = [
        (-0.063, -0.003, INK),
        (-0.054, 0.019, DARK),
        (-0.038, 0.025, BRIGHT),
        (-0.027, 0.026, STEEL),
        (0.027, 0.026, BRIGHT),
        (0.038, 0.025, DARK),
        (0.054, 0.019, INK),
        (0.063, -0.003, INK),
        (0.039, -0.028, INK),
        (-0.039, -0.028, INK),
        (-0.063, -0.003, INK),
    ]

    def corner(i, j):
        p, t, n = point(i)
        x, y, _ = shape[j]
        return add(p, add(scale(t, x), scale(n, y)))

    for j, (dx, dy, col) in enumerate(shape[:-1]):
        for i in range(LOWER - 1, UPPER):
            p, t, n = point(i)
            normal = norm(add(scale(n, dy), scale(t, dx * 0.36)))
            strip(
                ALLOY, col, [corner(i, j), corner(i, j + 1)], [corner(i + 1, j), corner(i + 1, j + 1)], normal
            )
    for i in (LOWER, UPPER - 1):
        p, t, n = point(i)
        ell(add(p, scale(n, 0.026)), (0.014, 0.014, 0.014), LINER, ALLOY, 6, 3)


def window():
    rings = [0, 2, 5, 7, 8, 9, 11, 14, 17, 19, 22]
    envelope(64, len(rings) - 1, lambda u, v: at(rings[round(v * (len(rings) - 1))], tau * u))
    for i, (_, _, _, _, colour, mat) in enumerate(HOOD[:-1]):

        def sample(u, v, i=i, colour=colour, mat=mat):
            a = u * tau
            j = i + int(v)
            p = at(j, a)
            first = max(j - 1, 0)
            last = min(j + 1, len(HOOD) - 1)
            if mat == GLASS:
                first = max(first, LOWER)
                last = min(last, UPPER)
            slope = sub(at(last, a), at(first, a))
            n = Y if j == len(HOOD) - 1 else norm(cross(slope, sub(at(j, a + 0.001), at(j, a - 0.001))))
            return p, n, colour, u * 12.0, p[1]

        grid(mat, EXTRUSION, 1, sample)
    for s in SIDES:
        for a in (0.532, 1.336, 2.217, 2.768):
            mullion(s * a)
    for i, lip, col in [
        (1, 0.013, DARK),
        (4, 0.022, INK),
        (11, 0.025, INK),
        (13, 0.013, STEEL),
        (16, 0.011, INK),
    ]:
        tube([at(i, tau * j / EXTRUSION, 0.004) for j in range(EXTRUSION + 1)], lip, col, ALLOY, 6, closed=True)
    for j in range(22):
        a = (j + 0.5) * tau / 22
        x, y, z = at(14, a)
        ell((x, y - 0.021, z), (0.018, 0.016, 0.018), BRIGHT, ALLOY, 7, 3)
        if j % 2 == 0:
            path = [at(i, a, 0.003) for i in range(16, 22)]
            tube(path, 0.0023, LINER, ALLOY, 4)


def seat():
    leather = "b06541"
    seams = "663321"
    buckle = "d09c65"
    with place((0.0, DECK, -2.793)):
        turn(O, [(0.0, 0.354), (0.051, 0.351), (0.072, 0.268), (0.131, 0.191)], INK, ALLOY, 20)
        hoop((0.0, 0.065, 0.0), 0.272, 0.009, BRONZE, ALLOY, 18, 5)
        rounded((0.0, 0.160, 0.028), (0.705, 0.132, 0.515), JADE, ENAMEL, 0.121, 0.034, 3)
        rounded((0.0, 0.226, 0.029), (0.613, 0.096, 0.527), leather, CANVAS, 0.092, 0.034, 3)
        with place((0.0, 0.461, 0.216), pitch(0.165)):
            plate(O, 0.671, 0.604, 0.173, TEAL, ENAMEL, 0.131, 0.048, 5)
            plate((0.0, 0.038, -0.063), 0.637, 0.546, 0.127, seams, CANVAS, 0.097, 0.041, 5)
            for i in range(-3, 4):
                plate((i * 0.079, 0.042, -0.128), 0.08, 0.468, 0.068, leather, CANVAS, 0.037, 0.026, 3)
            for s in SIDES:
                # Rolled side bolsters, webbing and small brass strap buckles.
                with place((s * 0.287, 0.027, -0.124), yaw(s * 0.27)):
                    plate(O, 0.127, 0.489, 0.119, "ad6946", CANVAS, 0.055, 0.032, 4)
                    plate((0.0, 0.0, -0.057), 0.011, 0.406, 0.012, buckle, CANVAS, 0.005, 0.002, 2)
                with place((s * 0.114, 0.11, -0.171), roll(-s * 0.103)), place(O, yaw(pi)):
                    plate(O, 0.056, 0.378, 0.027, "412018", CANVAS, 0.018, 0.009, 2)
                    for y in (-0.09, 0.132):
                        plate((0.0, y, 0.018), 0.086, 0.062, 0.018, buckle, ALLOY, 0.013, 0.004, 3)
                        plate((0.0, y, 0.028), 0.057, 0.029, 0.008, INK, ALLOY, 0.007, 0.002, 2)
                cyl((s * 0.127, 0.237, 0.0), (s * 0.127, 0.42, 0.0), 0.014, BRIGHT, ALLOY, 7)
            rounded((0.0, 0.416, -0.024), (0.561, 0.186, 0.197), leather, CANVAS, 0.079, 0.07, 5)
            for s in SIDES:
                rounded((s * 0.198, 0.416, -0.024), (0.018, 0.190, 0.202), seams, CANVAS, 0.007, 0.006, 2)
        for s in SIDES:
            rounded((s * 0.352, 0.318, 0.018), (0.111, 0.128, 0.464), LINER, ALLOY, 0.047, 0.029, 3)
            rounded((s * 0.352, 0.366, 0.024), (0.105, 0.074, 0.465), "aa6840", CANVAS, 0.041, 0.023, 3)
            cyl((s * 0.352, 0.348, -0.18), (s * 0.327, 0.518, -0.259), 0.026, STEEL, ALLOY, 8)
            ell((s * 0.327, 0.526, -0.259), (0.044, 0.055, 0.042), INK, ENAMEL, 9, 4)
            ell((s * 0.327, 0.572, -0.26), (0.012, 0.012, 0.011), CARMINE, LIT, 6, 3)


def dial(j):
    """Both faces of the small helm repeater share one physical panel."""
    plate(O, 0.626, 0.138, 0.014, INK, ALLOY, 0.038, 0.004, 3)

    def bar(x, y, w, h, c):
        strip(
            LIT,
            c,
            [(x + k * w * 0.5, y - h * 0.5, 0.00771) for k in SIDES],
            [(x + k * w * 0.5, y + h * 0.5, 0.00771) for k in SIDES],
            Z,
        )

    for side in SIDES:
        turn_face = side * 0.249
        for i in range(11):
            a = 0.665 + 3.829 * i / 10.0
            x = turn_face + 0.035 * cos(a)
            y = -0.012 + 0.035 * sin(a)
            bar(x, y, 0.008, 0.008, AMBER if i == 10 else ICE)
        bar(turn_face, -0.018, 0.023, 0.012, ICE)
    for i in range(-11, 12):
        amp = 0.008 + 0.043 * abs(sin(j * 0.94 + i * 1.84))
        bar(i * 0.0163, -0.034 + 0.5 * amp, 0.008, amp, MINT)
    bar(0.0, 0.027, 0.278, 0.005, TEAL)
    for i in range(-2, 3):
        bar(0.073 * i, 0.044, 0.029, 0.006, ICE if i == 2 else MINT)


def controls():
    with place((0.0, 0.154, -3.235)):
        rounded((0.0, 0.121, 0.0), (1.07, 0.236, 0.277), DARK, ALLOY, 0.082, 0.023)
        for s in SIDES:
            beam((s * 0.412, 0.037, 0.0), (s * 0.873, 0.199, 0.148), 0.13, 0.164, STEEL, ALLOY, 0.018)
    for i in (-1, 0, 1):
        with place((0.0, 0.0, -1.536), yaw(i * 0.401)), place((0.0, 0.477, -1.874), pitch(-0.136)):
            plate(O, 0.758, 0.237, 0.144, JADE, ENAMEL, 0.039, 0.019, 4)
            for k in SIDES:
                with place((0.0, 0.014, k * 0.074), yaw(0.0 if k > 0 else pi)):
                    dial(i)
                    for s in SIDES:
                        cyl((s * 0.333, 0.0, 0.0), (s * 0.333, 0.0, 0.021), 0.021, BRONZE, ALLOY, 8)
            plate((0.0, -0.087, -0.075), 0.511, 0.01, 0.007, TEAL, LIT, 0.005, 0.002)
    glow((0.0, 0.475, -3.502), (0.0, 0.211, -1.0), "36e3f1", 0.394, 0.47)


def cups():
    for k in SIDES:
        with place((k * 0.129, 0.3397, 0.042), yaw(k * 0.611)):
            turn(
                O,
                [(0.0, 0.041), (0.069, 0.049), (0.074, 0.044), (0.066, 0.039), (0.01, 0.032)],
                IVORY,
                ENAMEL,
                12,
                False,
            )
            turn(O, [(0.062, 0.038), (0.064, 0.039)], "42272a", ALLOY, 10)
            with place((k * 0.045, 0.036, 0.0), pitch(pi * 0.5)):
                hoop(O, 0.021, 0.006, IVORY, ENAMEL, 9, 5)
    with place((0.029, 0.350, 0.147), yaw(0.214)):
        box(O, (0.182, 0.021, 0.096), "a6774e", WOOD, 0.004)
        box((0.0, 0.012, 0.0), (0.177, 0.005, 0.091), IVORY, CANVAS, 0.001)
        for k in SIDES:
            box((k * 0.051, 0.015, 0.006), (0.024, 0.001, 0.047), JADE, ENAMEL, 0.0)


def lantern():
    with place((0, 0.0, -0.156)):
        turn(
            O,
            [(0.333, 0.081), (0.359, 0.079), (0.378, 0.043), (0.401, 0.019), (0.639, 0.011), (0.665, 0.042)],
            BRONZE,
            ALLOY,
            14,
        )

        # Fluted fabric shade around the warm bulb.
        def cloth(u, v):
            a = tau * u
            r = 0.138 - 0.078 * v + 0.007 * cos(18.0 * a)
            return r * cos(a), 0.596 + 0.092 * v, r * sin(a)

        skin(LIGHT, "ffc274", 36, 2, cloth, lambda p: (p[0], 0.5, p[2]))
        turn(O, [(0.583, 0.036), (0.592, 0.124), (0.604, 0.139)], "fff0ba", LIGHT, 18)
        turn(O, [(0.688, 0.061), (0.707, 0.041), (0.718, 0.014)], BRONZE, ALLOY, 16)
        hoop((0.0, 0.599, 0.0), 0.138, 0.005, BRONZE, ALLOY, 24, 5)
        glow((0.0, 0.619, 0.087), (0.0, 0.06, 0.74), AMBER, 0.476)


def diner(s):
    cloth = "607844" if s < 0 else "b2593c"
    edging = "354833" if s < 0 else "723528"
    with place((s * 1.622, DECK, -1.699), yaw(pi + s * 0.494)):
        # Curved banquette and brass portholes under the clerestory.
        plate((0.0, 0.43, -0.444), 1.336, 0.906, 0.126, "563524", WOOD, 0.126, 0.037, 5)
        for k in SIDES:
            plate((k * 0.279, 0.627, -0.375), 0.535, 0.255, 0.041, BRONZE, ALLOY, 0.119, 0.015, 4)
            plate((k * 0.279, 0.627, -0.347), 0.498, 0.221, 0.019, INK, ENAMEL, 0.102, 0.008, 5)
        plate((0.0, 0.419, -0.322), 1.189, 0.227, 0.16, edging, CANVAS, 0.073, 0.047, 3)
        for i in range(-5, 6):
            plate((0.099 * i, 0.405, -0.25), 0.100, 0.217, 0.065, cloth, CANVAS, 0.04, 0.021, 3)
        for k in SIDES:
            with place((k * 0.486, 0.0, -0.028)):
                rounded((0.0, 0.091, 0.0), (0.386, 0.166, 0.532), "734329", WOOD, 0.068, 0.023, 3)
                rounded((0.0, 0.187, 0.0), (0.381, 0.076, 0.532), cloth, CANVAS, 0.051, 0.026, 3)
                with place((k * 0.147, 0.326, 0.0), roll(0.086 * k)):
                    rounded(O, (0.122, 0.405, 0.53), edging, CANVAS, 0.048, 0.029, 4)
                    for j in range(-2, 3):
                        box((-k * 0.067, 0.012, j * 0.096), (0.056, 0.311, 0.092), cloth, CANVAS, 0.023)
                    box((-k * 0.086, 0.14, 0.0), (0.044, 0.122, 0.193), IVORY, CANVAS, 0.013)
                box((0.0, 0.068, 0.267), (0.248, 0.018, 0.008), AMBER, LIT, 0.002)
        turn(
            O, [(0.0, 0.124), (0.036, 0.065), (0.071, 0.031), (0.274, 0.031), (0.303, 0.104)], BRONZE, ALLOY, 12
        )
        turn(O, [(0.302, 0.288), (0.316, 0.294), (0.34, 0.288)], "ab6732", WOOD, 28)
        hoop((0.0, 0.332, 0.0), 0.289, 0.007, BRONZE, ALLOY, 24, 5)
        cups()
        lantern()
        if s < 0:
            plant()


def plant():
    # A brass bracket spans the setback to the bench mounting board.
    box((0.489, 0.872, -0.322), (0.163, 0.027, 0.259), BRONZE, ALLOY, 0.007)
    with place((0.489, 0.942, -0.232)):
        turn(O, [(-0.06, 0.067), (0.0, 0.079)], "7b4728", ENAMEL, 12)
        for j in range(5):
            c = (0.093 * cos(j * 1.29), -0.028, 0.089 * sin(j * 1.407))
            vine = [(0.0, -0.013, 0.0)]
            for i in range(5):
                shift = (0.026 * cos(j + i), -0.053 * i * (1.0 + 0.08 * j), 0.031 * sin(2 * i + j))
                p = add(c, shift)
                vine.append(p)
                with place(p, roll(0.575 * (-1 if i % 2 else 1))):
                    ell(O, (0.034, 0.072, 0.021), "a6b840" if i % 2 else "649334", LEAF, 6, 3)
            tube(vine, 0.004, "415b34", LEAF, 4)


def liner():
    def lining(u, v):
        a = u * tau
        p = at(LOWER, a, -0.018)
        q = (2.828 * sin(a), DECK, CABIN_AT - 2.279 * cos(a))
        return mix(q, p, v)

    skin(ENAMEL, "302323", 84, 3, lining, lambda p: (-p[0], 0, CABIN_AT - p[2]))
    with place((0.0, 0.0, CABIN_AT)):
        turn(O, [(0.113, 2.991), (DECK, 2.994)], "553221", WOOD, 64, True, (1.0, 0.824))
        turn((0.0, 0.0, SHIFT), [(1.313, 1.828), (1.389, 1.837)], JADE, ENAMEL, 56, True, (1.0, 0.818))
    for i in range(-3, 4):
        with place((0.0, 0.0, CABIN_AT), yaw(i * 0.384)):
            plate((0.0, 0.672, 1.405), 0.631, 1.04, 0.192, "482e22", WOOD, 0.095, 0.034, 4)
            for s in SIDES:
                with place((0.0, 0.706, 1.405 + s * 0.102), yaw(pi if s < 0 else 0.0)):
                    plate(O, 0.521, 0.605, 0.027, BRONZE, ALLOY, 0.114, 0.008)
                    plate((0.0, 0.0, 0.016), 0.489, 0.574, 0.018, INK, ENAMEL, 0.099, 0.006)
                    for y in (-0.169, 0.021, 0.179):
                        insert((0.0, y, 0.02574), 0.436, 0.109, 0.029, DARK, ENAMEL)
                    box((0.0, 0.417, 0.003), (0.336, 0.035, 0.039), AMBER, LIGHT, 0.007)
                    glow((0.0, 0.417, 0.044), Z, AMBER, 0.288, 0.74)
    for s in SIDES:
        with place((s * 0.86, DECK, -1.089)):
            turn(O, [(0.0, 0.111), (0.146, 0.139), (0.157, 0.148), (0.172, 0.119)], "9c5728", ENAMEL, 12)
            for j in range(16):
                a = 2.39 * j
                r = 0.177 + 0.062 * sin(1.69 * j)
                h = 0.274 + 0.237 * cos(0.74 * j) ** 2
                col = "a2b042" if j % 2 else "679141"
                with place(O, yaw(a)):

                    def leaf(u, v, r=r, h=h):
                        t = (1.0 - u) * u
                        return (v - 0.5) * t * 0.49, 0.166 + h * u - r * u**4, r * u * u - 0.012 * sin(v * pi)

                    skin(LEAF, col, 4, 2, leaf, (0.0, 0.3, -0.7))


def build():
    window()
    liner()
    seat()
    controls()
    for s in SIDES:
        diner(s)
