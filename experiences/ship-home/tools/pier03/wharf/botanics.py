# SPDX-License-Identifier: GPL-3.0-or-later
"""Baked nursery stock. Each bloom is a nested helix of formed petals, each
leaf a ribbed blade rooted at a node. Wind weights increase toward the tips."""

from math import cos, pi, radians, sin, tau

from forge import (
    ALLOY,
    CANVAS,
    CORD,
    ENAMEL,
    LEAF,
    PLAIN,
    POT,
    WOOD,
    O,
    X,
    Y,
    Z,
    add,
    basis,
    batch,
    box,
    choose,
    cross,
    cyl,
    ell,
    hanging,
    hoop,
    madd,
    meshes,
    mix,
    norm,
    pitch,
    place,
    rand,
    roll,
    rounded,
    rr,
    scale,
    shade,
    tube,
    turn,
    yaw,
)
from quay import (
    BRASS,
    BRONZE,
    DARK,
    GOLD,
    JADE,
    LOG,
    cap,
    cuts,
    mark_leaf,
    packing_crate,
    rivet,
)

OLIVE = ["758d2e", "839429", "9faa36", "aeb03a", "bbbf43"]
LIQUORICE = ["397635", "418538", "578f3d", "799e35", "8da538"]
MALLOW = ["4a8157", "42733d", "60954d", "7ba951", "819848"]
CITRUS = ["5f8730", "789327", "8e9932", "a9b127", "ced041"]
APPLE = ["375e2a", "498136", "719831", "8ba735", "a6be31"]
OCHRE = ["e99514", "ffb82a", "ffc14c", "ffd76a"]
PETAL = ["fed7b6", "fee5c7", "ffedcc", "fff4d3"]
CORAL = ["db5728", "ee713c", "fb9572", "ffb663"]
CLAY = ["b06539", "ad5736", "c8673f", "b96246", "d47d4d", "b87043"]


def blade(at, direction, outward, rise, droop, w, c, twist=0.0, lean=0.0, wind=0.58, bud=False):
    """Long-axis curve, folded rib and a tip curl. Width coordinate is the seam."""
    m = meshes[LEAF]
    side = norm((cos(direction), 0.0, -sin(direction)))
    way = norm((sin(direction), 0.0, cos(direction)))
    cols = (-1.0, 0.0, 1.0) if outward < 0.054 and not bud else (-1.0, -0.32, 0.0, 0.32, 1.0)
    rows = 5 if bud else (8 if w > 0.042 else 6)
    fall = sin(direction * 1.073)
    prev = []
    for i in range(rows + 1):
        q = i / rows
        v = madd(
            madd(madd(at, way, outward * q), side, lean * q * q), Y, rise * sin(q * pi * 0.50) - droop * q * q
        )
        tangent = norm(
            add(
                add(scale(way, outward), scale(side, 2.0 * lean * q)),
                scale(Y, rise * pi * 0.5 * cos(q * pi * 0.5) - 2.0 * droop * q),
            )
        )
        right = norm(madd(side, Y, twist * (q - 0.16)))
        n = norm(cross(tangent, right))
        width = max(0.004, sin(pi * (q ** (1.3 if bud else 0.98))) ** (0.51 if bud else 0.73)) * w
        if not bud:
            width *= 1.0 + 0.047 * sin(9.0 * q + direction)
        row = []
        for s in cols:
            vtx = madd(v, right, s * width)
            vtx = madd(vtx, n, -abs(s) * width * (0.25 if not bud else -0.23))
            if abs(s) > 0.8:
                vtx = madd(vtx, n, width * 0.082 * fall * sin(q * 8.0))
            normal = norm(madd(n, right, (0.43 if not bud else -0.24) * s))
            tint = 0.84 + 0.29 * q
            if s == 0.0:
                tint += 0.055
            if bud:
                tint = 0.75 + 0.366 * q
            color = shade(c, tint)
            row.append(
                m.vertex(vtx, normal, color, q, (2.0 if bud else 0.0) + 0.5 * s + 0.5, round(248 * wind * q))
            )
        if prev:
            m.connect(prev, row)
        prev = row


def blossom(p, r, palette=PETAL, direction=0.0, lean=0.7, double=False):
    with place(p, yaw(direction)), place(O, pitch(lean)):
        M = 6 if not double else 8
        for j in range(M):
            a = tau * (j + rr(-0.05, 0.05)) / M
            blade(
                O,
                a,
                rr(0.82, 1.0) * r,
                0.59 * r,
                0.35 * r,
                0.393 * r,
                choose(palette),
                rr(-0.25, 0.25),
                0.128 * r,
                0.0,
                True,
            )
        if double:
            for j in range(5):
                a = 1.57 + tau * j / 5
                blade(
                    (0.0, r * 0.132, 0.0),
                    a,
                    r * 0.644,
                    0.679 * r,
                    0.31 * r,
                    0.33 * r,
                    choose(palette),
                    rr(-0.17, 0.22),
                    0.083 * r,
                    0.0,
                    True,
                )
        ell(
            (0.0, 0.321 * r, 0.0),
            (0.316 * r, 0.229 * r, 0.316 * r),
            choose(["ffbc2a", "d59320", "ffa322"]),
            PLAIN,
            8,
            4,
            0.1,
        )


def herb(soil, r, species=0, full=False):
    palette = [LIQUORICE, MALLOW, CITRUS, OLIVE, APPLE][species]
    with place(soil, yaw(rr(-pi, pi))):
        h = r * rr(1.05, 1.46)
        stem = [
            O,
            (r * 0.084, h * 0.35, r * 0.06),
            (-0.096 * r, h * 0.716, 0.072 * r),
            (r * 0.04, h, 0.072 * r),
        ]
        tube(stem, [r * 0.061, r * 0.05, r * 0.039, r * 0.031], "5a702d", PLAIN, 6)
        # Lower crown, a larger pair of fresh leaves, then upright new growth.
        for j in range(12 if full else 8):
            k = j / (12 if full else 8)
            at = stem[0 if j < 2 else (1 if k < 0.55 else 2)]
            a = 2.4 * j + rr(-0.27, 0.31)
            span = r * (1.29 - k * 0.39) * rr(0.75, 1.18)
            lift = r * (0.8 + k * 0.46) * rr(0.81, 1.38)
            fall = r * rr(0.49, 0.96) * (1.08 - 0.66 * k)
            w = span * rr(0.237, 0.37)
            if species == 3:
                lift *= 1.21
                w *= 0.47
            elif species == 2:
                lift *= 0.74
                w *= 1.04
            elif species == 4:
                lift *= 0.9
                w *= 0.86
            blade(
                at,
                a,
                span,
                lift,
                fall,
                w,
                shade(choose(palette), rr(0.89, 1.15)),
                rr(-0.78, 0.86),
                rr(-0.24, 0.24) * span,
                rr(0.31, 0.61),
            )
        for j in range(3):
            blade(
                stem[-1],
                2.09 * j,
                r * rr(0.234, 0.538),
                r * rr(0.378, 0.831),
                r * rr(0.136, 0.332),
                r * 0.153,
                choose(palette[2:]),
                rr(-0.67, 0.62),
                0.008,
                0.36,
            )
        if species in (1, 2, 3):
            for j in range(4 if full else 2):
                a = tau * j / (4 if full else 2) + rr(-0.4, 0.4)
                d = r * rr(0.412, 1.18)
                e = (cos(a) * d, h + r * rr(0.68, 1.352), sin(a) * d)
                k = madd(mix(e, stem[1], 0.52), Y, r * 0.16)
                joint = (k[0] + r * 0.16 * cos(a), k[1], k[2] + r * 0.086 * sin(a))
                tube(
                    [stem[1], joint, madd(mix(joint, e, 0.55), Y, 0.012), e],
                    [r * 0.043, r * 0.032, r * 0.025, r * 0.016],
                    "6f8931",
                    PLAIN,
                    6,
                )
                blade(
                    joint,
                    a - pi * 0.38,
                    r * 0.56,
                    r * 0.46,
                    r * 0.13,
                    r * 0.207,
                    choose(palette),
                    rr(-0.23, 0.3),
                    0.006,
                    0.27,
                )
                palette_flowers = PETAL if species == 1 else OCHRE if species == 2 else CORAL
                blossom(
                    e,
                    r * rr(0.302, 0.405),
                    palette_flowers,
                    pi * 0.5 - a,
                    rr(0.47, 1.32),
                    species == 2 and full,
                )
        elif species == 4:
            for j in range(3 if full else 2):
                a = j * 2.399
                e = madd(stem[2], (cos(a), rand.random() * 0.57, sin(a)), r * 0.652)
                tube([stem[2], madd(e, Y, r * 0.268), e], r * 0.029, "664225", PLAIN, 5)
                ell(
                    e,
                    (r * 0.26, r * 0.245, r * 0.26),
                    choose(["d2421d", "d17816", "bb4222"]),
                    ENAMEL,
                    9,
                    5,
                    0.24,
                )


def little_pot(p, r, species, full=False, enamel=False, label=False):
    # A good pot has a tapered foot, a lip, real soil and space for roots.
    with place(p, yaw(rr(-0.5, 0.5))):
        h = r * rr(1.14, 1.577)
        c = choose([JADE, "567e60", "728b63", "608d6e"] if enamel else CLAY)
        profile = [
            (-0.012, 0.61, 0.62),
            (0.018, 0.687, 0.78),
            (0.082, 0.703, 0.88),
            (0.123, 0.691, 0.83),
            (0.181, 0.718, 0.9),
            (0.647, 0.886),
            (0.696, 0.889, 0.84),
            (0.72, 0.897, 0.84),
            (0.735, 1.017, 1.04),
            (0.792, 1.039, 1.08),
            (0.894, 1.029, 1.09),
            (0.956, 0.991, 1.16),
            (0.99, 0.91, 1.23),
            (0.969, 0.829, 0.99),
            (0.865, 0.794, 0.8),
            (0.836, 0.092, 0.61),
        ]
        turn(
            O,
            [(q[0] * h, q[1] * r, *q[2:]) for q in profile],
            c,
            ENAMEL if enamel else POT,
            21 if full else 15,
            True,
        )
        turn(
            O,
            [(0.858 * h, 0.802 * r), (0.902 * h, 0.781 * r), (0.942 * h, 0.557 * r), (0.961 * h, 0.31 * r)],
            "503421",
            PLAIN,
            12,
            True,
        )
        if enamel or full:
            hoop(
                (0.0, 0.724 * h, 0.0),
                0.961 * r,
                r * 0.036,
                "e9b35c" if enamel else "eb9a67",
                ALLOY if enamel else PLAIN,
                15,
                5,
            )
            hoop((0.0, 0.18 * h, 0.0), 0.722 * r, 0.029 * r, "e7aa67", PLAIN, 14, 5)
        if label:
            with place((0.69 * r, h, 0.51 * r), roll(-0.204)):
                box((0, 0.59 * r, 0), (0.069 * r, 1.4 * r, 0.054 * r), "cc9550", WOOD, 0.0)
                box((0, 1.06 * r, 0.044 * r), (0.648 * r, 0.419 * r, 0.051 * r), "e6be7b", CANVAS, 0.003)
                mark_leaf((0, 0.943 * r, 0.091 * r), 0.233 * r, 0.127 * r, -0.41, "457447", CANVAS)
        herb((0.0, 0.918 * h, 0.0), r, species, full)


def trailing_vine(origin, drift, drop, r, light=False):
    c = APPLE if light else LIQUORICE
    pts = []
    phase = rr(-pi, pi)
    for j in range(11):
        q = j / 10.0
        pt = (
            drift * q + sin(9 * q + phase) * r * 0.62,
            drop * (0.11 * sin(pi * q) - q * q),
            sin(q * pi * 0.46) * r * 2.9 + q * 0.018,
        )
        pts.append(add(origin, pt))
    tube(pts, [r * (0.143 - 0.076 * j / 10) for j in range(11)], "678341", PLAIN, 5)
    for i, p in enumerate(pts):
        a = rr(0.56, 1.96) * (-1 if i % 2 == 0 else 1)
        blade(
            p,
            a,
            rr(0.86, 1.98) * r,
            rr(0.53, 1.37) * r,
            rr(0.8, 1.41) * r,
            r * rr(0.47, 0.63),
            choose(c),
            rr(0.82, 1.53),
            0.017,
            0.348,
        )
        if i % 3 == 1:
            blade(p, -a * 0.64, r, 0.67 * r, r, 0.56 * r, choose(c), -0.36, 0.0, 0.27)


def suspended(x, z, base, r):
    with hanging(250), place((x, base, z)):
        # Wire basket and flange under a braided hanging hook.
        turn(O, [(0.0, r * 0.323), (0.035, r * 0.776), (0.11, r * 0.982), (0.135, r)], "ac6b36", ALLOY, 14)
        hoop((0, 0.091, 0), r * 0.945, 0.012, GOLD, ALLOY, 16, 6)
        for j in range(3):
            a = 2.094 * j + 0.53
            a0 = (cos(a) * r, 0.097, sin(a) * r)
            a1 = (0.0, 2.673 - base, 0.0)
            tube([a0, mix(a0, a1, 0.78), a1], 0.006, "80562d", CORD, 6)
            ell(a0, (0.022, 0.022, 0.022), BRASS, ALLOY, 7, 4)
        herb((0, 0.12, 0), r * 0.84, 1)
        for i in range(3):
            with place((0.0, 0.107, 0.0), yaw(i * 2.09)):
                trailing_vine((0, 0.0, 0.104), 0.11, rr(0.22, 0.41), 0.052, True)


def planter_assembly():
    # A secondary produce stand beside the tree. Lashings end in recessed eyes
    # on the timber frame, never on the foliage or the porcelain rim.
    W = 2.343
    D = 1.211
    with place((-8.553, 0.0, -10.956), yaw(0.071)):
        for x in [W / 2 - 0.093, -W / 2 + 0.093]:
            for z in [D / 2 - 0.083, -D / 2 + 0.083]:
                box((x, 0.459, z), (0.137, 0.916, 0.147), "72422b", r=0.018)
                box((x, 0.079, z), (0.169, 0.113, 0.166), BRONZE, ALLOY, 0.016)
                box((x, 0.812, z), (0.166, 0.089, 0.172), BRASS, ALLOY, 0.013)
        rounded((0, 0.888, 0), (W + 0.069, 0.132, D + 0.067), "397567", ENAMEL, 0.074, 0.024, 3)
        rounded((0, 0.951, 0), (W + 0.082, 0.038, D + 0.083), "609568", ENAMEL, 0.052, 0.014, 3)
        rounded((0, 0.137, 0), (W, 0.122, D), JADE, ENAMEL, 0.039, 0.015, 3)
        box((0, 0.51, 0), (W - 0.17, 0.615, D - 0.138), "5a3527", r=0.021)
        for a, b in cuts(-W / 2 + 0.181, W / 2 - 0.181, 11):
            for z in [-D / 2 + 0.029, D / 2 - 0.029]:
                wood = shade("985328", rr(0.83, 1.21))
                x = (a + b) * 0.5
                box((x, 0.523, z), (b - a - 0.005, 0.656, 0.057), wood, r=0.009)
                rivet((x, 0.903, z + 0.617 - 0.548), Z, 0.014, BRASS)
                if z > 0:
                    rivet((x, 0.241, 0.608), Z, 0.012, BRONZE)
        for a, b in cuts(-D / 2 + 0.104, D / 2 - 0.104, 6):
            for s in [-1, 1]:
                x = s * (W / 2 - 0.039)
                z = (a + b) / 2
                box((x, 0.478, z), (0.069, 0.703, b - a - 0.004), shade("9b603a", rr(0.844, 1.16)), r=0.011)
                rivet((x + s * 0.072, 0.889, z), scale(X, s), 0.016, GOLD)
        # Pots lifted in back, trailing vines over the side of the workbench.
        box((0, 1.061, -0.294), (2.196, 0.19, 0.473), LOG, r=0.022)
        box((0, 1.147, -0.294), (2.251, 0.056, 0.506), "aa6b3e", r=0.017)
        for i in range(5):
            x = -0.868 + i * 0.432 + rr(-0.014, 0.023)
            little_pot((x, 1.176, -0.304), rr(0.156, 0.194), [1, 0, 2, 3, 1][i], True, i == 2, i == 3)
        for i in range(6):
            x = -0.956 + i * 0.382 + rr(-0.012, 0.014)
            little_pot(
                (x, 0.972, 0.152 + rr(-0.019, 0.042)),
                rr(0.128, 0.163),
                [4, 1, 3, 2, 0, 4][i],
                True,
                i == 0,
                i == 4,
            )
        for i in range(5):
            x = -0.794 + 0.377 * i
            little_pot((x, 0.972, 0.451 + rr(-0.043, 0.007)), rr(0.079, 0.102), [1, 0, 0, 4, 2][i])
        trailing_vine((-0.745, 0.991, 0.476), 0.096, 0.463, 0.077)
        trailing_vine((-0.408, 0.991, 0.463), 0.111, 0.26, 0.068, True)
        with place((0.994, 0.966, 0.276), yaw(1.4)):
            trailing_vine(O, 0.147, 0.487, 0.087)
        # Anchor plates on the right stile near the front of the planter.
        for y in [0.379, 0.731]:
            p = (W / 2 - 0.013, y, 0.104)
            box(p, (0.076, 0.181, 0.171), BRONZE, ALLOY, 0.016)
            for s in [-1, 1]:
                rivet(add(p, (0.039, 0.063 * s, 0.0)), X, 0.011, GOLD)
            with place(p, basis(X)):
                turn(O, [(0.027, 0.081), (0.036, 0.084), (0.064, 0.055), (0.091, 0.051)], BRONZE, ALLOY, 11)
                hoop((0, 0.09, 0), 0.048, 0.008, GOLD, ALLOY, 11, 5)
    # Visitor can still walk along the full aisle between stand and nursery.
    packing_crate((-7.392, 0.0, -10.236), 0.522, 0.496, 0.41, 0.184, 1)
    packing_crate((-9.966, 0.0, -11.063), 0.49, 0.733, 0.532, -0.076, 2)
    packing_crate((-9.941, 0.74, -11.059), 0.484, 0.363, 0.535, 0.118, 0, False)
    little_pot((-9.926, 1.01, -11.047), 0.184, 2, True)


def watering_can(p):
    with place(p, yaw(0.29)):
        turn(
            O,
            [
                (0.0, 0.12, 0.68),
                (0.031, 0.153, 0.73),
                (0.193, 0.156),
                (0.221, 0.164),
                (0.254, 0.103),
                (0.291, 0.096),
                (0.292, 0.076),
                (0.263, 0.071, 0.54),
            ],
            "497564",
            ENAMEL,
            18,
        )
        hoop((0, 0.281, 0), 0.098, 0.011, "d39244", ALLOY, 18)
        hoop((0, 0.042, 0), 0.154, 0.009, "986335", ALLOY, 18)
        # Flared spout and shower rose.
        tip = (-0.406, 0.321, 0.029)
        tube(
            [(-0.077, 0.062, 0.0), (-0.158, 0.067, 0.01), (-0.254, 0.151, 0.019), tip],
            [0.064, 0.061, 0.046, 0.022],
            "487762",
            ENAMEL,
            9,
        )
        with place(tip, basis((-0.7, 0.85, 0.0))):
            turn(O, [(0.0, 0.024), (0.061, 0.061), (0.066, 0.071), (0.079, 0.067)], BRASS, ALLOY, 11)
            for i in range(6):
                cap((cos(i * tau / 6) * 0.043, 0.082, sin(i * tau / 6) * 0.043), 0.008, DARK, 6)
        tube(
            [
                (0.112, 0.211, 0),
                (0.238, 0.256, 0),
                (0.272, 0.222, 0),
                (0.271, 0.121, 0),
                (0.214, 0.068, 0),
                (0.131, 0.083, 0),
            ],
            0.017,
            BRASS,
            ALLOY,
            8,
        )
        tube(
            [
                (0.0, 0.181, 0.138),
                (0.0, 0.376, 0.147),
                (0.0, 0.424, 0.119),
                (0.0, 0.434, 0.0),
                (0.0, 0.424, -0.11),
                (0.0, 0.376, -0.15),
                (0.0, 0.187, -0.138),
            ],
            0.015,
            "a86534",
            ALLOY,
            8,
        )
        cyl((0.0, 0.426, -0.093), (0.0, 0.426, 0.096), 0.024, "663721", WOOD, 9)


def displays(cart):
    rand.seed(1382)
    with batch(cart):
        planter_assembly()
    with place((-8.85, 0.0, -14.55), yaw(radians(14))):
        # A varied display, with an empty reach between 0.59 and 1.84 metres
        # for the vendor's two hands and a parcel being handed over.
        for i in range(6):
            x = -2.277 + i * 0.527 + rr(-0.014, 0.014)
            little_pot(
                (x, 0.861, -0.196 + rr(-0.07, 0.05)),
                rr(0.151, 0.192),
                [0, 4, 1, 2, 1, 3][i],
                True,
                i == 0,
                i == 4,
            )
        for i in range(4):
            little_pot(
                (-2.23 + i * 0.484, 0.861, -0.53 + rr(-0.042, 0.007)),
                rr(0.101, 0.129),
                [3, 1, 0, 2][i],
                False,
                False,
                i == 2,
            )
        # The till has a small hardy companion, out of the serving area.
        little_pot((2.395, 0.861, -0.582), 0.094, 0)
        for i in range(4):
            little_pot((-2.159 + i * 0.483, 0.876, -2.082), rr(0.13, 0.193), [3, 4, 0, 1][i], i == 1, i == 3)
        for i in range(3):
            little_pot((-2.437, 0.857, -0.88 - i * 0.417), 0.161, [2, 4, 1][i])
        watering_can((2.187, 0.876, -2.046))
        suspended(-1.237, -2.068, 1.65, 0.178)
        # A few clean replacement pots at the prep shelf.
        for i in range(3):
            with place((1.579, 0.876 + i * 0.081, -2.087)):
                turn(
                    O,
                    [
                        (0, 0.097),
                        (0.122, 0.146),
                        (0.126, 0.155),
                        (0.174, 0.161),
                        (0.18, 0.132),
                        (0.152, 0.128),
                        (0.136, 0.081, 0.61),
                    ],
                    "b86542",
                    PLAIN,
                    13,
                )
        # Timber seed bins beside the arcaded end.
        packing_crate((-3.171, 0.0, -0.495), 0.768, 0.617, 0.628, 0.026, 1)
        packing_crate((-3.169, 0.615, -0.498), 0.617, 0.425, 0.491, -0.069, 0, False)
        little_pot((-3.159, 0.966, -0.489), 0.166, 2, True)
        trailing_vine((-3.049, 1.098, -0.317), 0.162, 0.383, 0.08)
        for x in (-3.02, -3.399):
            little_pot((x, 0.0, 0.18), 0.196, 3, True, True)
