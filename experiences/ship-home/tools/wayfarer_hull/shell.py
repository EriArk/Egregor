# SPDX-License-Identifier: GPL-3.0-or-later
"""The exterior skin. Both apertures are genuine boundaries, never alpha cuts."""

from itertools import pairwise
from math import cos, pi, sin, sqrt, tau

import keel as keel_fittings
from common import (
    AMBER,
    BRIGHT,
    BRONZE,
    CARMINE,
    CENTRE,
    DARK,
    DORSAL,
    EQUATOR,
    HATCH_Z,
    INK,
    IVORY,
    JADE,
    LINER,
    MINT,
    PEARL,
    SIDES,
    STEEL,
    TEAL,
    VENTRAL,
    WHEEL,
    envelope,
    four,
    glow,
    grid,
    plate,
    scatter_cards,
    skin,
    source,
    strip,
    studs,
)
from forge import (
    ALLOY,
    ENAMEL,
    LIGHT,
    O,
    Y,
    Z,
    add,
    beam,
    box,
    cross,
    hoop,
    meshes,
    mix,
    norm,
    pitch,
    place,
    scale,
    smooth,
    sub,
    tube,
    turn,
    yaw,
)
from foundry import LIT

KEEL, EDGE = 2.45, 6.285
# The aft service tunnel replaces, rather than covers, a sector of the belly.
CORNER = tau * 18 / 128
CABIN_X, CABIN_Z, CABIN_AT = 3.15, 2.59, -1.54


def oval(r, a):
    return r * sin(a), 0.26 - r * cos(a) * EQUATOR


def radial(x, z):
    return sqrt(x * x + ((z - 0.26) / EQUATOR) ** 2)


def step(z):
    return 0.236 * smooth(4.1, 6.37, z)


def crown(x, z):
    s = radial(x, z) ** 2
    return 0.47 - 0.013 * s - 0.000146 * s * s + step(z)


def keel(x, z):
    r = radial(x, z)
    return -2.675 + 1.96 * smooth(2.34, 6.61, r) ** 0.89 + step(z)


def canopy(a):
    return CABIN_X * sin(a), CABIN_AT - CABIN_Z * cos(a)


def topside():
    def top(u, v):
        a = u * tau
        x0, z0 = canopy(a)
        x1, z1 = oval(EDGE, a)
        x = x0 + (x1 - x0) * v
        z = z0 + (z1 - z0) * v
        return x, crown(x, z), z

    skin(DORSAL, IVORY, 128, 15, top, Y, (32.0, 4.0))
    envelope(64, 7, top)


def keel_at(ang, r):
    x, z = oval(r, pi - ang)
    return x, keel(x, z), z


def aft():
    # Map the top, bottom and side arcs of the missing segment to the
    # rounded corners on the tunnel flange. The plate faces down and aft.
    a, b = 1.97, 1.152
    c = 0.38

    def bottom(u, v):
        q = u * 2.0 - 1.0
        p = keel_at(q * CORNER, KEEL)
        end = (q * (a - c), CENTRE - b, HATCH_Z + 0.08)
        return mix(p, end, v)

    def upper(u, v):
        q = u * 2.0 - 1.0
        p = keel_at(q * CORNER, EDGE)
        end = (q * (a - c), CENTRE + b, HATCH_Z + 0.08)
        return mix(p, end, v)

    def side(u, v, k):
        # The terminal shoulder folds behind the brow of the opening.
        g, f, r = 0.0, 0.0, 0.2
        if u < r:
            angle = (u / r - 1.0) * pi * 0.5
            g = a - c + c * cos(angle)
            f = c - b + c * sin(angle)
        elif u > 1.0 - r:
            angle = (u + r - 1.0) / r * pi * 0.5
            g = a - c + c * cos(angle)
            f = b - c + c * sin(angle)
        else:
            g, f = a, (b - c) * (u * 2.0 - 1.0) / (1.0 - 2.0 * r)
        p = keel_at(k * CORNER, KEEL + u * (EDGE - KEEL))
        end = (k * g, CENTRE + f, HATCH_Z + 0.08)
        m = mix(p, end, v)
        return m[0], m[1] - 0.215 * sin(v * pi) * sin(u * pi), m[2] + 0.18 * sin(v * pi) * sin(u * pi)

    skin(VENTRAL, "d7c7b5", 36, 10, bottom, (0, -1, 0), (3.5, 3.5), (4.0, 0.0))
    skin(VENTRAL, IVORY, 36, 10, upper, (0, -1, 0), (4.3, 0.9), (12.0, 0.0))
    envelope(18, 4, bottom)
    envelope(18, 4, upper)
    for s in SIDES:
        skin(
            VENTRAL,
            IVORY,
            30,
            10,
            lambda u, v, s=s: side(u, v, s),
            (s * 0.6, -1, 0.82),
            (3.8, 3.45),
            (8.0, 0.0),
        )
        envelope(15, 5, lambda u, v, s=s: side(u, v, s))


def underside():
    def inner(u, v):
        a = u * tau
        p = (0.56 + 0.827 * sin(a), -2.697, 1.14 + 0.827 * cos(a))
        return mix(p, keel_at(a, KEEL), v)

    def skin_beat(u, v):
        a = CORNER + u * (tau - 2.0 * CORNER)
        return keel_at(a, KEEL + v * (EDGE - KEEL))

    skin(VENTRAL, "d7c7b5", 128, 4, inner, (0, -1, 0))
    # Use the same 30 radial stations on both sides of each shoulder.
    skin(VENTRAL, IVORY, 92, 30, skin_beat, (0, -1, 0))
    envelope(64, 2, inner)
    envelope(46, 15, skin_beat)
    aft()

    # The visitor lift remains open. A high, non-colliding ceiling above
    # standing head height keeps a view up the bore clear of the hull skin.
    def bore(u, v):
        return 0.56 + 0.823 * sin(u * tau), -2.73 + v * 2.09, 1.14 + 0.823 * cos(u * tau)

    skin(ALLOY, INK, 64, 1, bore, lambda p: (0.56 - p[0], 0.0, 1.14 - p[2]))
    envelope(32, 1, bore)
    with place(WHEEL):
        turn(O, [(-0.676, 0.654), (-0.661, 0.824)], DARK, ALLOY, 32)
        hoop((0.0, -0.682, 0.0), 0.539, 0.015, LINER, ALLOY, 28, 5)
        turn(O, [(-0.716, 0.247), (-0.668, 0.412)], STEEL, ALLOY, 20)
        turn(O, [(-0.723, 0.162), (-0.708, 0.217)], AMBER, LIT, 20)


def railway():
    # Raised aft to clear the hatch. The same offsets are used by the
    # access lights and the spring hinges that interrupt the black band.
    profile = [
        (EDGE, None, LINER),
        (6.331, -0.238, BRIGHT),
        (6.364, -0.281, STEEL),
        (6.36, -0.32, INK),
        (6.331, -0.335, DARK),
        (6.378, -0.362, JADE),
        (6.391, -0.41, JADE),
        (6.391, -0.57, JADE),
        (6.367, -0.62, INK),
        (6.32, -0.64, STEEL),
        (6.353, -0.661, BRIGHT),
        (6.332, -0.716, LINER),
        (EDGE, None, LINER),
    ]

    def point(i, a):
        radius, y, _ = profile[i]
        x, z = oval(radius, a)
        return (x, (crown(x, z) if not i else keel(x, z)) if y is None else y + step(z), z)

    ribs = [0, 2, 6, 8, 11, 12]
    envelope(64, len(ribs) - 1, lambda u, v: point(ribs[round(v * (len(ribs) - 1))], tau * u))
    for i in range(len(profile) - 1):

        def sample(u, v, i=i):
            a = u * tau
            j = i + int(v)
            p = point(j, a)
            low = point(max(j - 1, 0), a)
            high = point(min(j + 1, len(profile) - 1), a)
            n = norm(cross(sub(point(j, a + 0.0001), point(j, a - 0.0001)), sub(high, low)))
            return p, n, profile[i][2], u * 40.0, v * 0.08

        grid(ENAMEL if 4 <= i <= 7 else ALLOY, 128, 1, sample)


def running_lamps():
    for i in range(26):
        # The launchers are flush with the rail on the two forward
        # quarters. Make their adjacent running lights slightly shorter.
        trim = 0.218 if i in (2, 23) else 0.0
        a = (i + 0.5 + (-0.151 if i == 2 else 0.151 if i == 23 else 0.0)) * tau / 26
        x, z = oval(6.389, a)
        b = (norm((-cos(a), 0, -sin(a) * EQUATOR)), Y, norm((sin(a), 0, -cos(a) / EQUATOR)))
        with place((x, -0.49 + step(z), z), b):
            plate((0, 0, -0.005), 0.83 - trim, 0.107, 0.044, INK, ALLOY, 0.050, 0.009, 3)
            for spot in (-0.225 + trim * 0.5, 0.0, 0.225 - trim * 0.5):
                glow((spot, 0.0, 0.024), Z, "29c9b3", 0.255, 0.57)
            plate((0, 0, 0.019), 0.730 - trim, 0.047, 0.008, MINT, LIGHT, 0.024, 0.003, 3)
        a = i * tau / 26
        x, z = oval(6.383, a)
        with place((x, -0.487 + step(z), z), yaw(pi - a)):
            box(O, (0.091, 0.277, 0.04), STEEL, ALLOY, 0.012)
            studs([(0.0, y, 0.020) for y in [-0.087, 0.087]], 0.014, n=6)


def tangent(a, r, top=True):
    x, z = oval(r, a)
    fn = crown if top else keel
    p = (x, fn(x, z), z)
    n = norm((fn(x - 0.0005, z) - fn(x + 0.0005, z), 0.001, fn(x, z - 0.0005) - fn(x, z + 0.0005)))
    if not top:
        n = scale(n, -1.0)
    y = norm(cross(n, (-cos(a), 0, -sin(a) * EQUATOR)))
    return place(p, (cross(y, n), y, n))


def hatch(w, h):
    plate((0, 0, -0.004), w + 0.047, h + 0.045, 0.040, INK, ALLOY, 0.083, 0.005)
    plate((0, 0, 0.019), w + 0.018, h + 0.02, 0.029, BRIGHT, ALLOY, 0.075, 0.007)
    plate((0, 0, 0.033), w - 0.015, h - 0.016, 0.026, IVORY, ENAMEL, 0.058, 0.006)
    four(w * 0.5 - 0.067, h * 0.5 - 0.064, 0.046, r=0.021, metal=STEEL, n=7)
    tube(
        [
            (w * 0.14, 0, 0.04),
            (w * 0.14, 0, 0.081),
            (w * 0.12, 0, 0.092),
            (-w * 0.12, 0, 0.092),
            (-w * 0.14, 0, 0.081),
            (-w * 0.14, 0, 0.04),
        ],
        0.020,
        STEEL,
        ALLOY,
        7,
    )


def markings():
    # A folded bow pennant and the ship name, cut as actual inlays.
    with tangent(0.0, 4.895):
        contour = [(-0.305, 0.195), (0.0, -0.21), (0.305, 0.195), (0.03, 0.133)]
        for i, (x, y) in enumerate(contour):
            px, py = contour[i - 1]
            strip(
                ALLOY,
                STEEL,
                [(px, py, -0.015), (x, y, -0.015)],
                [(px, py, 0.004), (x, y, 0.004)],
                norm((y - py, px - x, 0.0)),
            )
        for k, colour in [(-1, TEAL), (1, CARMINE)]:
            v = meshes[ENAMEL]
            indices = [
                v.vertex((x, y, 0.004), Z, colour, x, y)
                for x, y in [(k * 0.305, 0.195), (0.0, -0.21), (0.0, 0.012)]
            ]
            v.tri(*indices)
        v = meshes[ALLOY]
        indices = [
            v.vertex((x, y, 0.004), Z, BRIGHT, x, y) for x, y in [(-0.305, 0.195), (0.0, 0.012), (0.03, 0.133)]
        ]
        v.tri(*indices)
    # Original single-stroke, chamfered shipbuilder's lettering.
    glyphs = {
        "W": [((0, 1), (0.145, 0), (0.42, 0.6), (0.69, 0), (0.84, 1))],
        "A": [((0, 0), (0.295, 1), (0.59, 0)), ((0.09, 0.32), (0.50, 0.32))],
        "Y": [((0, 1), (0.295, 0.52), (0.59, 1)), ((0.295, 0.52), (0.295, 0))],
        "F": [((0.55, 1), (0, 1), (0, 0)), ((0, 0.53), (0.44, 0.53))],
        "R": [
            ((0, 0), (0, 1), (0.385, 1), (0.546, 0.856), (0.546, 0.66), (0.38, 0.51), (0, 0.51)),
            ((0.25, 0.51), (0.588, 0)),
        ],
        "E": [((0.54, 1), (0, 1), (0, 0), (0.54, 0)), ((0, 0.53), (0.45, 0.53))],
    }
    with tangent(0.0, 5.855):
        plate((0.0, 0.0, -0.032), 1.98, 0.455, 0.085, STEEL, ALLOY, 0.09, 0.017, 6)
        plate((0.0, 0.0, 0.015), 1.95, 0.431, 0.037, PEARL, ENAMEL, 0.08, 0.014, 6)
        four(0.906, 0.148, 0.035, r=0.020, metal=STEEL)
        start = -0.795
        for name in "WAYFARER":
            width = 0
            for line in glyphs[name]:
                width = max(width, max(x for x, y in line))
                p = [(start + 0.246 * (x + y * 0.108), (y - 0.5) * 0.225, 0.035) for x, y in line]
                for a, b in pairwise(p):
                    d = scale(norm(sub(b, a)), 0.008)
                    beam(sub(a, d), add(b, d), 0.032, 0.007, JADE, ENAMEL, 0.001)
            start += (width + 0.228) * 0.246


# The two deck beacons directly above the projector sockets also answer
# optical calls. The same mounting datum drives the response flare.
BEACONS = (1, 12)


def beacon_mount(i):
    return tangent((i + 0.5) * tau / 14, 6.168)


def reply():
    points = []
    for i in BEACONS:
        with beacon_mount(i):
            points.append(source((0.0, 0.0, 0.131), Z, "65fff2", 0.896))
    scatter_cards(points)


def projector_ports():
    """Oblique annular pressings conform to the curved rail.

    Each moving projector travels parallel to Z, not perpendicular to
    that rail. Viewed from the muzzle its bore must remain circular.
    """
    for side in SIDES:
        stations = [
            (0.178, -0.025, DARK),
            (0.177, 0.012, STEEL),
            (0.166, 0.027, BRIGHT),
            (0.148, 0.027, INK),
            (0.144, 0.021, BRONZE),
            (0.132, 0.026, DARK),
            (0.128, 0.024, INK),
            (0.128, 0.008, INK),
            (0.101, 0.007, DARK),
            (0.096, 0.010, INK),
            (0.001, 0.007, INK),
        ]
        for (r, d, col), (r1, d1, _) in pairwise(stations):

            def face(u, v, r=r, d=d, r1=r1, d1=d1, side=side):
                a = u * tau
                radius = r + (r1 - r) * v
                x = 3.85 + radius * cos(a)
                y = -0.38 + radius * sin(a)
                z = 0.26 - EQUATOR * sqrt(6.391**2 - x * x)
                return side * x, y, z - d - (d1 - d) * v

            skin(ALLOY, col, 28, 1, face, (0.67 * side, 0.0, -1.0))


def emitter():
    """MultiMesh in ship_exterior.gd rotates the local Y axis onto Z."""
    for ink, mat, profile in [
        (MINT, LIGHT, [(-1.096, 0.0), (-1.091, 0.044), (-1.088, 0.054)]),
        (DARK, ALLOY, [(-1.088, 0.054), (-1.09, 0.066), (-1.094, 0.069)]),
        (BRIGHT, ALLOY, [(-1.094, 0.069), (-1.100, 0.073), (-1.100, 0.101), (-1.095, 0.112), (-1.087, 0.119)]),
        (INK, ALLOY, [(-1.087, 0.119), (-1.055, 0.119), (-1.048, 0.112)]),
        (TEAL, ENAMEL, [(-1.048, 0.112), (-1.034, 0.121), (-0.871, 0.121), (-0.847, 0.107)]),
        (BRONZE, ALLOY, [(-0.847, 0.107), (-0.839, 0.115), (-0.827, 0.115), (-0.815, 0.097)]),
        (STEEL, ALLOY, [(-0.815, 0.097), (-0.371, 0.091), (-0.363, 0.092)]),
        (DARK, ALLOY, [(-0.363, 0.092), (0.113, 0.092), (0.134, 0.108)]),
        (TEAL, ENAMEL, [(0.134, 0.108), (0.151, 0.117), (0.327, 0.117), (0.354, 0.123), (1.10, 0.123)]),
    ]:
        turn(O, profile, ink, mat, 24, caps=False)
    for i in range(6):
        with place(O, yaw(i * tau / 6)):
            plate((0.0, -0.947, 0.121), 0.043, 0.103, 0.008, STEEL, ALLOY, 0.009, 0.003, 2)
            plate((0.0, -0.947, 0.126), 0.023, 0.089, 0.006, MINT, LIT, 0.007, 0.002, 2)
            box((0.0, -0.125, 0.093), (0.037, 0.415, 0.014), BRONZE, ALLOY, 0.005)
    for y in (-0.727, -0.681, -0.635, -0.589, -0.543):
        hoop((0.0, y, 0.0), 0.093, 0.009, DARK, ALLOY, 20, 5)
    for y in (-0.494, -0.41, 0.117):
        hoop((0.0, y, 0.0), 0.095, 0.014, BRIGHT, ALLOY, 20, 5)


def deck_details():
    markings()
    for i in range(14):
        with beacon_mount(i), place(O, pitch(pi * 0.5)):
            turn(O, [(-0.024, 0.077), (0.01, 0.078), (0.027, 0.061), (0.03, 0.045)], STEEL, ALLOY, 12)
            glow((0.0, 0.082, 0.0), Y, AMBER, 0.374)
            turn(O, [(0.029, 0.046), (0.061, 0.044), (0.073, 0.033), (0.08, 0.012)], AMBER, LIGHT, 12)
        if not i:
            continue
        with tangent(i * tau / 14, 5.61):
            box((0, 0, 0.007), (0.113, 0.204, 0.020), DARK, ALLOY, 0.006)
            for s in SIDES:
                box((s * 0.031, 0, 0.023), (0.05, 0.18, 0.02), CARMINE, ENAMEL, 0.005)
            studs([(0.0, s * 0.059, 0.034) for s in SIDES], r=0.013, n=6)
    for s in SIDES:
        for a, r in [(0.595, 5.53), (2.485, 5.655), (1.73, 4.07), (0.94, 4.41)]:
            with tangent(a * s, r):
                hatch(0.664, 0.397)
        with tangent(1.074 * s, 5.64):
            plate((0.0, 0.0, -0.009), 1.005, 0.506, 0.065, LINER, ENAMEL, 0.106, 0.016)
            for side in SIDES:
                with place((side * 0.224, 0.0, 0.026)):
                    plate(O, 0.421, 0.359, 0.053, INK, ALLOY, 0.077, 0.012, 4)
                    plate((0, 0, 0.025), 0.352, 0.281, 0.046, BRONZE, ALLOY, 0.056, 0.012)
                    glow((0, 0, 0.077), Z, AMBER, 0.382, 0.82)
                    plate((0, 0, 0.05), 0.307, 0.229, 0.013, "ffbc72", LIGHT, 0.044, 0.006)
                    for k in range(-3, 4):
                        box((0.0, k * 0.028, 0.058), (0.302, 0.008, 0.004), "ac713f", LIT, 0.0)
        for a, r in [(1.682, 5.61), (2.271, 4.82)]:
            with tangent(s * a, r):
                plate(O, 0.763, 0.555, 0.059, STEEL, ALLOY, 0.064, 0.013)
                plate((0.0, 0.0, 0.026), 0.696, 0.497, 0.02, INK, ALLOY, 0.051, 0.005)
                for n in range(-2, 3):
                    with place((0.0, n * 0.091, 0.044), pitch(0.37)):
                        box(O, (0.631, 0.026, 0.069), LINER, ALLOY, 0.012)
    with tangent(pi, 5.52):
        hatch(1.018, 0.537)


def lift_aperture():
    for i in range(8):
        a = (i + 0.5) * tau / 8
        with place(WHEEL, yaw(a)):
            glow((0.0, -2.754, 1.038), (0.0, -1.0, 0.0), AMBER, 0.305, 0.81)
            box((0, -2.718, 1.038), (0.395, 0.022, 0.063), AMBER, LIGHT, 0.009)
            box((0.339, -2.708, 1.071), (0.111, 0.046, 0.243), STEEL, ALLOY, 0.011)
    with place(WHEEL):
        for r, y, w, col in [
            (0.829, -2.701, 0.037, STEEL),
            (0.927, -2.715, 0.047, BRONZE),
            (1.044, -2.689, 0.033, DARK),
            (1.131, -2.673, 0.029, STEEL),
        ]:
            hoop((0.0, y, 0.0), r, w, col, ALLOY, 64, 7)
        for i in range(12):
            with place(O, yaw(i * tau / 12)):
                box((0.0, -2.046, 0.808), (0.064, 1.225, 0.031), DARK, ALLOY, 0.009)
                box((0.0, -2.29, 0.79), (0.026, 0.316, 0.018), AMBER, LIT, 0.006)


def build():
    topside()
    railway()
    underside()
    running_lamps()
    projector_ports()
    deck_details()
    keel_fittings.build()
    lift_aperture()
