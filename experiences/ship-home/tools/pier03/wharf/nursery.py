# SPDX-License-Identifier: GPL-3.0-or-later
"""Hand-built island nursery. An arched canvas roof, woven valance, real braces
and turned supports, two embroidered wayfinders, and a soft-glass till."""

from math import cos, pi, radians, sin, tau

from forge import (
    ALLOY,
    CANVAS,
    CORD,
    ENAMEL,
    LIGHT,
    PLAIN,
    WOOD,
    O,
    X,
    Y,
    Z,
    beam,
    box,
    choose,
    cross,
    cyl,
    ell,
    hanging,
    hoop,
    madd,
    meshes,
    norm,
    pitch,
    place,
    rand,
    rounded,
    rr,
    scale,
    shade,
    sub,
    tube,
    turn,
    yaw,
)
from quay import (
    BRASS,
    BRONZE,
    BUD,
    DARK,
    GOLD,
    HEMP,
    JADE,
    LOG,
    PAINT,
    TABLETOP,
    cap,
    cuts,
    mark_leaf,
    rivet,
)

WINDOWS = 9
WIDTH = 5.938
PANEL = WIDTH / WINDOWS
ARCADE = 2.65
RIDGE_Z = -0.977
AWNING_SPAN = 1.737
ROOF_Y = 2.917
PINE = "317454"
LINEN = "f6d695"
PIPING = "eab177"
leaf_palette = ["f3c46e", "ffdc83", "ffe49e"]


def edge(y):
    return 1.0 - y * y


def sail_patch(f, w, h, c, normal_dir=1.0, u_range=(0.0, 1.0), v_range=(0.0, 1.0), lift=0.0, tint=None):
    """Tessellate a woven cloth parametric patch with optional light piping offset.
    Each point returns (position, wind influence)."""
    mesh = meshes[CANVAS]
    begin, vertex = len(mesh.idx), len(mesh.pos) // 3
    last = []
    for j in range(h + 1):
        row = []
        v = v_range[0] + (v_range[1] - v_range[0]) * j / h
        for i in range(w + 1):
            u = u_range[0] + (u_range[1] - u_range[0]) * i / w
            p, s = f(u, v)
            a = f(u + 0.001, v)[0]
            b = f(u, v + 0.001)[0]
            n = scale(norm(cross(sub(a, p), sub(b, p))), normal_dir)
            color = shade(c, tint(u, v)) if tint else c
            q = madd(p, n, lift)
            row.append(mesh.vertex(q, n, color, u * 0.73, v * 0.83, round(min(0.976, max(s, 0.0)) * 255)))
        if last:
            mesh.connect(last, row)
        last = row
    mesh.patches.append((begin, len(mesh.idx), vertex, w, h, lift))


def roof_point(panel, u, v):
    # Positive v travels from back to front. Reverse normal in sail_patch.
    t = 2.0 * v - 1.0
    x = PANEL * (panel + u) - WIDTH * 0.5
    z = RIDGE_Z + t * AWNING_SPAN
    height = ROOF_Y + 0.612 * (1.0 - t * t) * (0.96 + 0.04 * cos(t * 2.0))
    height += 0.012 * cos(3.0 * x) + 0.008 * sin(0.7 * x + 5.7 * v)
    height += 0.022 * cos(tau * u) + 0.006 * sin(u * tau * 3.0 + v * u * 4.0 + panel) * sin(u * pi)
    height += 0.0064 * cos(u * 14.0 + v * 6.0) * sin(9.0 * v + x * 2.0) * sin(u * pi)
    flutter = (0.18 + 0.13 * sin(pi * u)) * t * t * t * t
    return (x, height, z), flutter


def curtain_point(panel, u, v, side=1):
    # Edge attached to roof, cut in rounded pennants with little variations.
    stitch = sin(pi * u)
    x, y, z = roof_point(panel, u, 1.0 if side > 0 else 0.0)[0]
    height = 0.129 + 0.165 * pow(max(0.0, stitch), 0.264) + 0.018 * sin(0.67 * panel + 0.7 * u)
    gather = 0.026 * sin(5.0 * pi * u + 0.7 * panel + v) + 0.014 * sin(7.0 * u + panel * 0.24)
    x += 0.029 * v * v * (0.5 - u) + 0.011 * v * cos(u * 5.0 + panel)
    y -= v * height + 0.018 * pow(max(0.0, sin(3.0 * pi * u)), 1.3) * v
    z += side * (0.041 * sin(2.0 * v) + gather * v + 0.02 * v * v)
    return (x, y, z), 0.18 + 0.13 * stitch + 0.58 * v


def canvas_roof(stripe=PINE, canvas=LINEN):
    rand.seed(78265)
    for i in range(WINDOWS):
        col = shade(stripe if not i % 2 else canvas, rr(0.945, 1.05))
        edge_col = shade("77a77c" if i % 2 == 0 else "dfb371", rr(0.92, 1.04))
        seam_col = shade("d5c682" if i % 2 == 0 else "b79659", rr(0.90, 1.03))

        def surf(u, v, panel=i):
            return roof_point(panel, u, v)

        def band(u, v, panel=i):
            return 1.0 - 0.089 * abs(u * 2.0 - 1.0) ** 7 + 0.028 * sin(u * tau * 2.0 + v * 1.423 + panel)

        sail_patch(surf, 14, 24, col, -1.0, tint=band)
        # Visible piping and twin lines over each attachment seam.
        for a, b in [(0.0, 0.014), (0.983, 1.0)]:
            sail_patch(surf, 1, 24, edge_col, -1.0, (a, b), lift=0.003)
        for s in [-1, 1]:

            def flap(u, v, panel=i, side=s):
                return curtain_point(panel, u, v, side)

            sail_patch(flap, 20, 6, col, -s, tint=band)
            sail_patch(flap, 20, 1, edge_col, -s, v_range=(0.925, 1.0), lift=0.005)
            sail_patch(flap, 20, 1, edge_col, -s, v_range=(0.015, 0.061), lift=0.003)
            if s < 0:
                continue
            for k in range(13):
                sail_patch(
                    flap, 1, 1, seam_col, -s, (0.059 + k * 0.068, 0.093 + k * 0.068), (0.897, 0.925), 0.007
                )
            # Contrasting hand-mended patches on the lower edge of the old canvas.
            if i in [1, 5, 8]:
                loc = 0.3 if i == 1 else 0.729
                repair = "82a066" if i % 2 == 0 else "e2bf79"
                sail_patch(flap, 4, 3, repair, -s, (loc - 0.119, loc + 0.119), (0.16, 0.48), 0.012)
                for k in range(4):
                    u = loc - 0.105 + 0.059 * k
                    for v in (0.16, 0.46):
                        sail_patch(flap, 1, 1, seam_col, -s, (u, u + 0.008), (v - 0.063, v + 0.064), 0.016)
        for side in [-1.0, 1.0]:
            x, y, z = surf(0.0, 1.0 if side > 0 else 0.0)[0]
            with place((x, y - 0.003, z + 0.007 * side)):
                cyl((0, 0, -0.079 * side), (0, 0, 0.028 * side), 0.026, BRONZE, ALLOY, 9)
                rivet((0.0, 0.0, 0.029 * side), scale(Z, side), 0.023, GOLD)
    # Exposed bent brass rails and lashed apex struts under the canvas.
    for x in [-WIDTH * 0.5, WIDTH * 0.5, -1.12, 1.12]:
        wood = abs(x) < 1.6
        pts = []
        for j in range(19):
            t = j / 9.0 - 1.0
            y = ROOF_Y + 0.612 * edge(t) * (0.96 + 0.04 * cos(t * 2.0))
            pts.append((x, y - (0.075 if wood else 0.027), RIDGE_Z + t * AWNING_SPAN))
        tube(pts, 0.041 if wood else 0.029, LOG if wood else BRONZE, WOOD if wood else ALLOY, 8)
        if not wood:
            tube([madd(p, Y, -0.038) for p in pts], 0.011, GOLD, ALLOY, 6)
    beam((-2.982, 3.423, RIDGE_Z), (2.982, 3.423, RIDGE_Z), 0.091, 0.09, LOG)
    for s in (-1, 1):
        z = RIDGE_Z + (AWNING_SPAN - 0.118) * s
        beam((-2.971, ROOF_Y - 0.089, z), (2.971, ROOF_Y - 0.089, z), 0.119, 0.129, LOG)
        for x in [-2.977, 2.977]:
            with place((x, ROOF_Y - 0.084, z)):
                cyl((-0.067, 0.0, 0.0), (0.067, 0.0, 0.0), 0.088, BRONZE, ALLOY, 14)
                rivet((0.069 if x > 0 else -0.069, 0.0, 0.0), X, 0.049, GOLD)
    for sx in [-1, 1]:
        x = ARCADE * sx
        beam(
            (x, 2.786, RIDGE_Z - AWNING_SPAN + 0.04),
            (x, 2.786, RIDGE_Z + AWNING_SPAN - 0.04),
            0.143,
            0.145,
            LOG,
        )
        beam((x, 2.776, RIDGE_Z), (x, 3.415, RIDGE_Z), 0.11, 0.106, "985635")
        for sz in (-1, 1):
            beam((x, 2.816, RIDGE_Z + sz * 1.533), (x, 3.39, RIDGE_Z), 0.094, 0.11, "8b4b2b", r=0.015)
            pos = (x, 2.785, RIDGE_Z + sz * 1.55)
            box(pos, (0.163, 0.157, 0.092), BRONZE, ALLOY, 0.009)
            for sign in (-1, 1):
                rivet(madd(pos, X, sign * 0.082), scale(X, sign), 0.026, GOLD)
        for y in (3.17, 3.22):
            hoop((x, y, RIDGE_Z), 0.079, 0.009, BRASS, ALLOY, 12, 5)


def pillar(x, z, front):
    with place((x, 0, z)):
        turn(
            O,
            [
                (-0.012, 0.205),
                (0.008, 0.212),
                (0.044, 0.205),
                (0.055, 0.174),
                (0.067, 0.169),
                (0.121, 0.143),
                (0.273, 0.137),
                (0.302, 0.142),
            ],
            BRONZE,
            ALLOY,
            20,
        )
        hoop((0, 0.058, 0), 0.177, 0.011, "dfaa56", ALLOY, 16)
        for j in range(6):
            cap((0.181 * cos(tau * j / 6), 0.054, 0.181 * sin(tau * j / 6)), 0.016, GOLD)
        # Turned collars cover the junction between stone counter and shaft.
        collar = 0.868 if front else 0.881
        turn(
            O,
            [
                (collar - 0.012, 0.132),
                (collar + 0.013, 0.129),
                (collar + 0.033, 0.117),
                (collar + 0.052, 0.113),
            ],
            BRONZE,
            ALLOY,
            18,
        )
        hoop((0, collar + 0.05, 0), 0.109, 0.007, GOLD, ALLOY, 16, 5)

        turn(
            O,
            [
                (0.213, 0.117),
                (0.332, 0.106),
                (1.18, 0.101),
                (2.29, 0.093),
                (2.38, 0.106),
                (2.519, 0.128),
                (2.57, 0.123),
                (2.755, 0.106),
            ],
            "824a2a",
            WOOD,
            15,
        )
        for y, r in [(0.291, 0.147), (0.322, 0.116), (2.294, 0.104), (2.559, 0.126)]:
            hoop((0, y, 0), r, 0.013, BRASS, ALLOY, 14, 6)
        turn(O, [(2.453, 0.123), (2.467, 0.139), (2.541, 0.139), (2.554, 0.131)], JADE, ENAMEL, 16)
        for a in [0, pi / 2.0, pi, 1.5 * pi]:
            v = (cos(a), 0.0, sin(a))
            rivet(madd((0, 2.491, 0), v, 0.139), v, 0.016, GOLD)
        turn(
            O,
            [(0.322, 0.116), (0.353, 0.117), (0.366, 0.121), (0.713, 0.119), (0.745, 0.128), (0.808, 0.147)],
            JADE,
            ENAMEL,
            13,
        )
        # Brackets and diagonal knee struts.
        sign = -1 if x > 0 else 1
        sign_z = -1 if front else 1
        beam((0, 2.214, 0), (sign * 0.425, 2.704, 0), 0.088, 0.097, "8c502c")
        beam((0, 2.194, 0), (0, 2.792, sign_z * 0.534), 0.123, 0.108, "73452d")
        box((0, 2.677, 0), (0.231, 0.147, 0.231), "8a512e", r=0.016)
        box((0, 2.697, 0), (0.239, 0.022, 0.239), BRONZE, ALLOY, 0.006)
        rivet((0, 2.642, 0.117), Z, 0.024, GOLD)


def festival_light(anchor, short=False):
    with hanging(253 if anchor[0] > 0 else 254), place(anchor):
        # Punched hooks, two links, spun metal shade and amber pear-shaped globe.
        h = 0.131 if short else 0.31
        q = (0.0, -h, 0.0)
        cyl(O, q, 0.011, "815532", ALLOY, 8)
        with place(q, pitch(pi * 0.5)):
            hoop(O, 0.039, 0.009, BRASS, ALLOY, 12, 6)
        with place((0.0, -h - 0.041, 0.0)):
            turn(O, [(-0.365, 0.069), (-0.332, 0.129), (-0.309, 0.132), (-0.295, 0.119)], "ae7034", ALLOY, 15)
            turn(
                O,
                [(-0.299, 0.087, 0.78), (-0.245, 0.111), (-0.115, 0.112), (-0.073, 0.095, 0.85)],
                "ffb546",
                LIGHT,
                12,
            )
            for i in range(5):
                a = tau * (i + 0.42) / 5
                xx = 0.121 * cos(a)
                zz = 0.121 * sin(a)
                tube(
                    [
                        (xx * 0.82, -0.329, zz * 0.82),
                        (xx, -0.27, zz),
                        (xx * 1.06, -0.196, zz * 1.06),
                        (xx, -0.071, zz),
                    ],
                    0.011,
                    BRONZE,
                    ALLOY,
                    6,
                )
            turn(
                O,
                [(-0.092, 0.159), (-0.053, 0.153), (-0.026, 0.068), (0.003, 0.055), (0.016, 0.024)],
                "bc783b",
                ALLOY,
                16,
            )
            hoop((0.0, -0.069, 0.0), 0.151, 0.009, GOLD, ALLOY, 15)
            turn(
                O,
                [(-0.432, 0.016), (-0.413, 0.035), (-0.391, 0.033), (-0.364, 0.014), (-0.351, 0.038)],
                BRASS,
                ALLOY,
                10,
            )


def banner(p, angle, wide=0.54):
    """Soft ochre appliqué and braided border on a curved teal cotton banner."""
    with place(p, yaw(angle)):
        beam((-wide * 0.58, 0.024, 0), (wide * 0.58, 0.024, 0), 0.048, 0.05, "864227", r=0.009)
        for s in (-1, 1):
            ell((wide * 0.59 * s, 0.024, 0), (0.042, 0.042, 0.042), BRASS, ALLOY, 8, 5)
            for q in (0.29, 0.4):
                box((s * wide * q, 0.006, 0.024), (0.03, 0.089, 0.017), HEMP, CORD, 0.006)
            cyl((s * wide * 0.43, 0, 0), (s * wide * 0.36, 0.224, 0), 0.0087, HEMP, CORD, 6)

        def cloth(u, v):
            t = (u - 0.5) * wide
            y = -v * (0.973 - 0.158 * abs(2 * u - 1) ** 1.91)
            z = 0.0273 * sin(v * pi) + 0.026 * sin(1.3 * v * pi + u * 5.1) * v
            return (t, y, z), 0.0

        sail_patch(cloth, 14, 9, "2e6c54", -1.0)
        for a in (0.015, 0.95):
            sail_patch(cloth, 1, 8, "ce8f4e", -1.0, (a, a + 0.035), lift=0.005)
        for v in (0.044, 0.892, 0.932):
            sail_patch(cloth, 14, 1, "d89e55", -1.0, v_range=(v, v + 0.014), lift=0.006)
        # The woven sprig is tied to the seam and lies along the cloth.
        for k, (h, w, t) in enumerate([(0.205, 0.101, 0.93), (0.18, 0.083, 0.74), (0.149, 0.069, 0.665)]):
            for sign in [-1, 1]:
                y = -0.611 + k * 0.138
                mark_leaf((sign * 0.009, y, 0.048), h, w, t * sign, leaf_palette[k], CANVAS)
        mark_leaf((0.0, -0.216, 0.038), 0.122, 0.069, 0.023, BUD, CANVAS)
        tube(
            [
                (0.0, -0.729, 0.045),
                (0.009, -0.579, 0.045),
                (-0.006, -0.421, 0.045),
                (0.0, -0.252, 0.045),
                (0.0, -0.165, 0.044),
            ],
            0.012,
            GOLD,
            CANVAS,
            6,
        )
        for sign in [-1, 1]:
            tube(
                [(0.0, -0.732, 0.035), (0.066 * sign, -0.7, 0.035), (0.128 * sign, -0.739, 0.035)],
                0.009,
                "edba65",
                CANVAS,
                5,
            )
            rivet((0.056 * sign, -0.782, 0.039), Z, 0.013, GOLD)
        turn(
            (0, -0.952, 0.0),
            [(-0.117, 0.022), (-0.095, 0.023), (-0.081, 0.029), (-0.04, 0.013), (0.004, 0.018)],
            "db9a5a",
            CANVAS,
            8,
        )


def structure():
    for s in (-1, 1):
        x = ARCADE * s
        pillar(x, -0.079, True)
        pillar(x, -2.071, False)
    for z in [-0.079, -2.071]:
        beam((-2.73, 2.666, z), (2.73, 2.666, z), 0.13, 0.159, "7c4629")
        box((0.0, 2.702, z + 0.078), (5.429, 0.033, 0.016), "a87132", ALLOY, 0.004)
    # Brackets continue across the front of the stand.
    # A rolled storm blind and tab closures, stored above the opening.
    cyl((-2.548, 2.553, 0.043), (2.548, 2.553, 0.043), 0.096, "365d46", CANVAS, 16)
    for x in (-1.898, -0.779, 0.779, 1.898):
        cyl((x - 0.036, 2.553, 0.043), (x + 0.036, 2.553, 0.043), 0.109, HEMP, CORD, 12)
        rivet((x, 2.553, 0.151), Z, 0.019, BRASS)
    for s in [-1, 1]:
        x = ARCADE * s
        beam((x, 2.734, 0.12), (x, 2.734, 0.705), 0.115, 0.117, "835035")
        beam((x, 2.38, 0.0), (x, 2.736, 0.489), 0.094, 0.085, "81512c")
        with (
            hanging(251 if s > 0 else 252),
            place((s * 2.449, 2.628, 0.556), (X, scale(Y, 0.749 if s > 0 else 0.868), Z)),
        ):
            banner(O, 0.37 if s > 0 else 0.02, 0.56)
    festival_light((1.886, 2.717, 0.581), True)
    festival_light((-1.859, 2.728, 0.451))
    festival_light((-2.65, 2.699, -1.379))
    festival_light((2.65, 2.691, -1.458))
    # Side rail and low rear shelf for watering cans and seed trays.
    for x in (-2.65, 2.65):
        z = -1.255
        if x < 0:
            box((x - 0.038, 0.355, z), (0.106, 0.63, 1.53), "7a4128", r=0.031)
            for y in (0.141, 0.586):
                box((x, 0.159 + y, z), (0.091, 0.121, 1.73), JADE, ENAMEL, 0.013)
            rounded((x + 0.133, 0.805, z), (0.558, 0.103, 1.821), TABLETOP, WOOD, 0.046, 0.016, 3)
    for j in range(2):
        y = 0.16 + j * 0.384
        box((0, y, -2.085), (5.34, 0.332, 0.129), "884831", r=0.013)
    box((0, 0.735, -2.087), (5.39, 0.091, 0.136), JADE, ENAMEL, 0.009)
    rounded((0, 0.818, -2.071), (5.35, 0.113, 0.482), "d49a65", WOOD, 0.068, 0.023, 4)
    for i in range(12):
        x = 4.89 * (i / 11.0 - 0.5)
        box((x, 0.379, -2.154), (0.061, 0.582, 0.073), LOG, r=0.009)
        rivet((x, 0.617, -2.191), scale(Z, -1), 0.012, BRASS)


def counter():
    # A recessed plinth carries the cabinet's weight below the enamel kick rail.
    rounded((0, 0.038, -0.368), (5.29, 0.093, 0.646), "533821", WOOD, 0.047, 0.011, 3)
    # Hand-fitted timber cabinet, subtle rivet lines and a rolled stone top.
    box((0.0, 0.415, -0.37), (5.238, 0.75, 0.546), "653820", r=0.033)
    for a, b in cuts(-2.565, 2.565, 23, 0.09):
        box(
            ((a + b) / 2, 0.416, -0.063),
            (b - a - 0.009, 0.632, 0.071),
            shade("a46037", rr(0.78, 1.08)),
            r=0.014,
        )
    for y in (0.107, 0.724):
        rounded((0, y, -0.363), (5.437, 0.106, 0.773), PAINT, ENAMEL, 0.076, 0.021, 3)
        box((0, y + 0.051, 0.017), (5.33, 0.016, 0.019), BRASS, ALLOY, 0.005)
    for j in range(5):
        x = 1.238 * (j - 2)
        box((x, 0.405, 0.004), (0.096, 0.605, 0.084), "805032", r=0.013)
        for y in (0.161, 0.628):
            box((x, y, 0.034), (0.122, 0.082, 0.045), BRONZE, ALLOY, 0.006)
            rivet((x, y, 0.058), Z, 0.017, GOLD)
    for i in [-1, 1]:
        for x in (0.619, 1.857):
            with place((i * x, 0.425, 0.011), pitch(pi * 0.5)):
                rounded(O, (0.94, 0.03, 0.423), "754733", WOOD, 0.068, 0.012, 3)
                rounded((0, 0.019, 0), (0.879, 0.017, 0.369), "b17344", WOOD, 0.057, 0.005, 3)
                for s in [-1, 1]:
                    cap((0.386 * s, 0.029, 0.0), 0.017, BRASS)
        for y in [0.131, 0.581]:
            rounded((i * 2.619, y, -0.344), (0.137, 0.082, 0.667), BRONZE, ALLOY, 0.045, 0.018, 3)
            rivet((i * 2.689, y, -0.357), scale(X, i), 0.025, GOLD)
    rounded((0, 0.8, -0.285), (5.636, 0.124, 0.806), "d3ad7b", WOOD, 0.072, 0.024, 5)
    rounded((0, 0.821, -0.288), (5.686, 0.081, 0.821), TABLETOP, WOOD, 0.096, 0.027, 5)
    rounded((0, 0.759, -0.299), (5.59, 0.034, 0.801), BRASS, ALLOY, 0.036, 0.01, 3)
    for s in (-1, 1):
        x = s * 1.84
        box((x, 0.814, 0.123), (0.044, 0.088, 0.016), BRASS, ALLOY, 0.005)
        rivet((x, 0.824, 0.131), Z, 0.009, GOLD)

    def bib(u, v):
        x = (u - 0.5) * 0.824
        y = 0.852 - 0.516 * v + 0.014 * sin(tau * 6 * u) * v * v
        z = 0.157 + 0.022 * sin(7.0 * u + 13.0 * v) * v + 0.016 * sin(27 * u) * v
        return (x, y, z), 0.0

    sail_patch(bib, 24, 9, "eed3a3", -1.0)
    for u in (0.019, 0.959):
        sail_patch(bib, 1, 10, "bb894d", -1.0, (u, u + 0.022), lift=0.003)
    sail_patch(bib, 24, 1, "c69658", -1.0, v_range=(0.93, 0.958), lift=0.008)
    for a in (-1, 0, 1):
        mark_leaf((a * 0.093, 0.468, 0.188), 0.285 - 0.104 * abs(a), 0.108, -a * 0.83, "527749", CANVAS)
    for x in (-0.34, 0.34):
        box((x, 0.837, 0.128), (0.049, 0.108, 0.086), HEMP, CORD, 0.009)
        rivet((x, 0.809, 0.172), Z, 0.015, BRASS)
    for y in (0.753, 0.734):
        box((0, y, -0.659), (5.24, 0.041, 0.088), "845235", r=0.009)


def till(p):
    # Small physical stock meter, with little tubes under the brass hood.
    with place(p, yaw(0.26)):
        rounded((0, 0.036, 0.0), (0.485, 0.064, 0.308), DARK, PLAIN, 0.034, 0.013, 4)
        rounded((0, 0.089, 0.0), (0.518, 0.081, 0.339), JADE, ENAMEL, 0.039, 0.019, 4)
        rounded((0, 0.111, 0.0), (0.527, 0.023, 0.341), BRASS, ALLOY, 0.03, 0.008, 4)
        with place((0, 0.239, 0.047), pitch(pi * 0.5 - 0.104)):
            rounded(O, (0.479, 0.214, 0.297), LOG, WOOD, 0.05, 0.021, 4)
            rounded((0, 0.101, 0), (0.428, 0.043, 0.237), BRONZE, ALLOY, 0.042, 0.016, 4)
            rounded((0, 0.126, 0), (0.393, 0.024, 0.207), "132f2d", ENAMEL, 0.034, 0.01, 4)
            for i in range(4):
                x = (i - 1.5) * 0.086
                rounded((x, 0.141, 0.0), (0.059, 0.009, 0.145), "2e5a59", PLAIN, 0.015, 0.003, 3)
                w = choose([2, 3, 4])
                for j in range(w):
                    rounded(
                        (x, 0.148, 0.047 - 0.032 * j), (0.039, 0.008, 0.021), "74f1d9", LIGHT, 0.007, 0.002, 2
                    )
            for x in [-0.223, 0.223]:
                for z in [-0.091, 0.091]:
                    cap((x, 0.101, z), 0.009, BRASS)
        box((0.083, 0.406, 0.079), (0.239, 0.031, 0.136), "d5a674", ENAMEL, 0.014)
        box((0.082, 0.431, 0.076), (0.143, 0.021, 0.075), "c89144", ALLOY, 0.008)
        cyl((-0.173, 0.349, 0.079), (-0.173, 0.421, 0.079), 0.031, BRASS, ALLOY)
        ell((-0.173, 0.426, 0.079), (0.038, 0.022, 0.038), "f59544", LIGHT, 10, 5)


def florist_riser():
    """The shopkeeper's timber dais and a short flight at either end."""
    for i in range(7):
        x = .22 + 1.46 * ((i + .5) / 7)
        box((x, .267, -1.249), (.203, .046, 1.072), shade("ba744b", rr(.85, 1.12)), r=.008)
        for z in (-1.677, -.82):
            cap((x, .2903, z), .011, BRASS, 6)
    for z in (-1.677, -.82):
        box((.95, .122, z), (1.428, .248, .095), LOG, r=.011)
    for side in (-1, 1):
        start = .95 + side * .73
        box((start - side * .034, .121, -1.249), (.065, .244, 1.026), "854c35", r=.008)
        for j in range(3):
            x = start + side * (.106 + .212 * j)
            height = .29 * (3 - j) / 4
            box((x, height - .019, -1.249), (.209, .038, 1.065), "ba784e", r=.008)
            box((x + side * .081, height - .07, -1.249), (.032, .075, 1.018), LOG, r=.006)
            for z in (-1.677, -.82):
                cap((x, height + .0003, z), .011, BRASS, 6)
        for z in (-1.677, -.82):
            beam((start - side * .037, .212, z), (start + side * .596, -.024, z), .062, .071, LOG, WOOD, .007)


def kiosk():
    rand.seed(428)
    with place((-8.85, 0.0, -14.55), yaw(radians(14))):
        structure()
        counter()
        canvas_roof()
        with place((2.223, 0.854, -0.258), (scale(X, 0.92), scale(Y, 0.88), Z)):
            till(O)
        florist_riser()
