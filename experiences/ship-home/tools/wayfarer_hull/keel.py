# SPDX-License-Identifier: GPL-3.0-or-later
"""The fittings seen by someone approaching on foot."""

from math import cos, floor, pi, sin, tau

from common import (
    AMBER,
    BRIGHT,
    BRONZE,
    CARMINE,
    DARK,
    INK,
    IVORY,
    JADE,
    LINER,
    MINT,
    SIDES,
    STEEL,
    TEAL,
    VENTRAL,
    four,
    glow,
    grid,
    plate,
    studs,
)
from forge import (
    ALLOY,
    ENAMEL,
    LIGHT,
    O,
    Z,
    beam,
    box,
    cross,
    cyl,
    hoop,
    meshes,
    norm,
    place,
    sub,
    tube,
    turn,
    yaw,
)
from foundry import LIT


class Hull:
    """Sample the actual triangles, including the deep cheeks of the aft well."""

    def __init__(self):
        source = meshes[VENTRAL]
        bins = {}
        self.bins = bins
        for i in range(0, len(source.idx), 3):
            a, b, c = [tuple(source.pos[k * 3 : k * 3 + 3]) for k in source.idx[i : i + 3]]
            u, v = sub(b, a), sub(c, a)
            d = u[0] * v[2] - v[0] * u[2]
            if abs(d) < 0.00000001:
                continue
            left, right = sorted((a[0], b[0], c[0]))[::2]
            front, back = sorted((a[2], b[2], c[2]))[::2]
            for x in range(floor(left * 3), floor(right * 3) + 1):
                for z in range(floor(front * 3), floor(back * 3) + 1):
                    bins.setdefault((x, z), []).append((a, u, v, d))

    def height(self, x, z):
        heights = []
        for a, u, v, d in self.bins.get((floor(x * 3), floor(z * 3)), []):
            i = ((x - a[0]) * v[2] - (z - a[2]) * v[0]) / d
            j = ((z - a[2]) * u[0] - (x - a[0]) * u[2]) / d
            if min(i, j, 1.0 - i - j) >= -0.00001:
                heights.append(a[1] + i * u[1] + j * v[1])
        if not heights:
            raise ValueError(f"Fitting outside the skin at {x}, {z}")
        return min(heights)

    def mount(self, x, z, up=(0, 0, -1), drop=0.0):
        d = 0.061
        h = self.height
        n = norm((h(x + d, z) - h(x - d, z), -2 * d, h(x, z + d) - h(x, z - d)))
        side = norm(cross(up, n))
        return place((x, h(x, z) - drop, z), (side, cross(n, side), n))

    def collar(self, x, z):
        """Roll the elliptical mounting flange precisely into the curved shell."""
        profiles = [
            (0.304, 0.071, 0.0, STEEL, ALLOY),
            (0.366, 0.052, 0.0, BRIGHT, ALLOY),
            (0.392, 0.082, 0.03, INK, ALLOY),
            (0.391, 0.086, 0.07, LINER, ALLOY),
            (0.422, 0.097, 0.12, IVORY, ENAMEL),
            (0.487, 0.128, 0.21, IVORY, ENAMEL),
            (0.567, 0.092, 0.49, IVORY, ENAMEL),
            (0.573, 0.0, 0.76, STEEL, ALLOY),
            (0.587, -0.036, 1.0, JADE, ENAMEL),
            (0.612, -0.044, 1.0, STEEL, ALLOY),
            (0.631, -0.029, 1.0, BRIGHT, ALLOY),
            (0.641, -0.011, 1.0, STEEL, ALLOY),
            (0.641, 0.017, 1.0, DARK, ALLOY),
        ]

        def offset(r, a):
            return x + r * cos(a), z + r * sin(a)

        def point(row, a):
            r, base, t, *_ = profiles[row]
            X, Z = offset(r, a)
            top = self.height(X, Z)
            return X, (1.0 - t) * -1.49 + t * top + base, Z

        count = 40
        for i, (_, _, _, colour, mat) in enumerate(profiles[:-1]):

            def sample(u, v, i=i, colour=colour):
                a = u * tau
                j = i + int(v)
                p = point(j, a)
                slope = sub(point(min(len(profiles) - 1, j + 1), a), point(max(0, j - 1), a))
                n = norm(cross(slope, sub(point(j, a + 0.001), point(j, a - 0.001))))
                return p, n, colour, p[0], p[2]

            grid(mat, count, 1, sample)
        for i in range(10):
            a = (i + 0.5) * tau / 10
            x1, z1 = offset(0.608, a)
            with self.mount(x1, z1, drop=0.044):
                studs([O], 0.016, STEEL, 6)
        for k in range(4):
            a = k * pi * 0.5
            line = [point(i, a) for i in range(3, 8)]
            tube(line, 0.006, STEEL, ALLOY, 5)

    def emitter(self, x, z):
        self.collar(x, z)
        with place((x, -1.49, z)):
            turn(
                O,
                [(0.006, 0.281), (0.004, 0.336), (0.012, 0.373), (0.042, 0.38), (0.056, 0.367), (0.061, 0.317)],
                STEEL,
                ALLOY,
                36,
                caps=False,
            )
            turn(O, [(-0.031, 0.218), (-0.012, 0.318), (0.014, 0.331), (0.024, 0.292)], JADE, ENAMEL, 32)
            hoop((0.0, 0.006, 0.0), 0.352, 0.014, MINT, LIGHT, 32, 5)
            hoop((0.0, -0.018, 0.0), 0.256, 0.018, BRIGHT, ALLOY, 32, 6)
            turn(O, [(-0.046, 0.086), (-0.028, 0.226), (-0.016, 0.238)], "294550", ALLOY, 28)
            turn(O, [(-0.058, 0.063), (-0.048, 0.096), (-0.044, 0.151)], MINT, LIGHT, 28)
            for i in range(12):
                with place(O, yaw(i * tau / 12)):
                    box((0.0, -0.039, 0.191), (0.025, 0.012, 0.063), TEAL, ENAMEL, 0.003)
            glow((0.0, -0.061, 0.0), (0.0, -1.0, 0.0), MINT, 0.646)

    def vents(self, x, z, light):
        with self.mount(x, z, (x, 0, z - 0.26)):
            plate((0.0, 0.0, -0.041), 0.85, 0.474, 0.112, LINER, ENAMEL, 0.087, 0.016, 4)
            plate((0.0, 0.0, 0.018), 0.794, 0.419, 0.049, STEEL, ALLOY, 0.081, 0.011, 4)
            plate((0.0, 0.0, 0.036), 0.71, 0.342, 0.029, INK, ALLOY, 0.063, 0.008, 4)
            four(0.355, 0.164, 0.042, r=0.014, metal=BRIGHT, n=6)
            if light:
                glow((0.0, 0.0, 0.076), Z, AMBER, 0.522, 0.86)
                for i in range(-2, 3):
                    plate((i * 0.121, 0.0, 0.053), 0.066, 0.262, 0.017, AMBER, LIGHT, 0.022, 0.006, 2)
                for k in SIDES:
                    box((0.0, k * 0.059, 0.064), (0.577, 0.009, 0.007), "bd703a", LIT)
            else:
                for i in range(-2, 3):
                    with place((0.127 * i, 0.0, 0.058), yaw(0.407)):
                        box(O, (0.026, 0.286, 0.073), STEEL, ALLOY, 0.009)
                for s in SIDES:
                    box((0, s * 0.126, 0.068), (0.642, 0.022, 0.025), BRONZE, ALLOY, 0.006)

    def panel(self, x, z):
        with self.mount(x, z, (x, 0, z - 0.26)):
            plate((0.0, 0.0, -0.016), 0.867, 0.706, 0.075, STEEL, ALLOY, 0.128, 0.012, 5)
            plate((0.0, 0.0, 0.012), 0.799, 0.628, 0.056, JADE, ENAMEL, 0.104, 0.008, 5)
            plate((0.0, 0.0, 0.041), 0.762, 0.589, 0.029, IVORY, ENAMEL, 0.09, 0.009, 5)
            four(0.321, 0.247, 0.056, r=0.019, metal=STEEL, n=6)
            with place((0.0, 0.146, 0.061)):
                plate(O, 0.31, 0.131, 0.022, DARK, ENAMEL, 0.029, 0.007, 3)
                for k in SIDES:
                    box((k * 0.069, 0.0, 0.015), (0.122, 0.086, 0.019), CARMINE, ENAMEL, 0.007)
                    studs([(k * 0.043, 0.0, 0.027)], 0.014, metal=BRIGHT, n=6)
            for i in range(3):
                box((0, -0.07 - 0.061 * i, 0.055), (0.443, 0.023, 0.038), LINER, ALLOY, 0.005)
            for k in SIDES:
                with place((k * 0.406, 0.0, 0.04)):
                    cyl((0.0, -0.106, 0.0), (0.0, 0.106, 0.0), 0.031, STEEL, ALLOY, 8)
                    for i in SIDES:
                        box((0, i * 0.082, 0.014), (0.088, 0.047, 0.039), BRONZE, ALLOY, 0.006)

    def plate_lamp(self, x, z):
        with self.mount(x, z):
            plate((0.0, 0.0, -0.02), 0.61, 0.304, 0.066, STEEL, ALLOY, 0.077, 0.009, 4)
            plate((0.0, 0.0, 0.012), 0.557, 0.256, 0.035, JADE, ENAMEL, 0.071, 0.009, 4)
            plate((0.0, 0.0, 0.033), 0.473, 0.177, 0.022, INK, ALLOY, 0.039, 0.005)
            for j in range(-3, 4):
                box((0.059 * j, 0.0, 0.046), (0.034, 0.119, 0.014), AMBER, LIGHT, 0.006)
            glow((0.0, 0.0, 0.068), Z, AMBER, 0.414, 0.87)


def build():
    hull = Hull()
    for s in SIDES:
        for z in (-3.72, 4.24):
            hull.emitter(s * 3.92, z)
        for x, z in ((2.19, -4.76), (5.23, -1.55), (5.238, 2.01), (2.75, 4.954)):
            hull.vents(s * x, z, True)
        for x, z in ((2.687, -3.011), (4.343, 0.203), (3.76, 2.317)):
            hull.vents(s * x, z, False)
        for x, z in ((1.142, -3.393), (2.896, 1.54)):
            hull.panel(s * x, z)
        hull.plate_lamp(s * 0.981, 4.646)
        with hull.mount(s * 0.937, 3.66):
            plate((0.0, 0.0, 0.002), 0.376, 0.665, 0.037, STEEL, ALLOY, 0.084, 0.007, 4)
            plate((0.0, 0.0, 0.019), 0.337, 0.618, 0.027, LINER, ENAMEL, 0.065, 0.008, 4)
            four(0.124, 0.246, 0.033, r=0.019, metal=STEEL, n=6)
            for k in (-1, 0, 1):
                with place((0.0, 0.113 * k, 0.0355)):
                    for i in SIDES:
                        beam((0.0, -0.038, 0.0), (0.112 * i, 0.031, 0.0), 0.041, 0.009, JADE, ENAMEL, 0.002)
