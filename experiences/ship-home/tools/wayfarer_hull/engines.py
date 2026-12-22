# SPDX-License-Identifier: GPL-3.0-or-later
"""Paired ducted drives. Datum for the moving plumes is on the central lens."""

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
    NACELLE,
    PEARL,
    SIDES,
    STEEL,
    TEAL,
    bezier,
    collider,
    four,
    glow,
    plate,
    skin,
    studs,
)
from forge import (
    ALLOY,
    ENAMEL,
    LIGHT,
    O,
    Y,
    Z,
    beam,
    box,
    cyl,
    ell,
    hoop,
    pitch,
    place,
    roll,
    rounded,
    tube,
    turn,
    yaw,
)

POD_X, POD_Y = 3.79, 1.42
FORWARD, EXHAUST = 3.395, 6.99


def cowl(k):
    # With this transform each profile starts at the bow and ends at the nozzle.
    with place(O, pitch(pi * 0.5)):
        for col, mat, profile in [
            (STEEL, ALLOY, [(3.413, 0.590), (3.38, 0.604), (3.38, 0.620), (3.395, 0.654), (3.413, 0.658)]),
            (TEAL, NACELLE, [(3.413, 0.658), (3.452, 0.682), (3.632, 0.731), (3.676, 0.737)]),
            (
                IVORY,
                NACELLE,
                [
                    (3.676, 0.737),
                    (3.692, 0.743),
                    (4.042, 0.806),
                    (4.11, 0.812),
                    (4.128, 0.804),
                    (4.158, 0.810),
                    (4.418, 0.835),
                    (4.462, 0.836),
                    (4.471, 0.828),
                ],
            ),
            (
                TEAL,
                NACELLE,
                [
                    (4.471, 0.828),
                    (4.480, 0.838),
                    (4.836, 0.85),
                    (5.123, 0.854),
                    (5.597, 0.846),
                    (5.957, 0.825),
                    (6.08, 0.802),
                    (6.092, 0.795),
                ],
            ),
            (JADE, NACELLE, [(6.092, 0.795), (6.105, 0.801), (6.257, 0.795), (6.285, 0.781)]),
            (STEEL, ALLOY, [(6.285, 0.781), (6.285, 0.794), (6.306, 0.793), (6.435, 0.771), (6.477, 0.748)]),
            (IVORY, NACELLE, [(6.477, 0.748), (6.491, 0.775), (6.562, 0.777), (6.631, 0.753), (6.648, 0.74)]),
            (TEAL, NACELLE, [(6.648, 0.74), (6.654, 0.744), (6.985, 0.73), (7.051, 0.707)]),
            (BRIGHT, ALLOY, [(7.051, 0.707), (7.062, 0.714), (7.081, 0.7), (7.085, 0.661), (7.061, 0.641)]),
        ]:
            turn(O, profile, col, mat, 44, caps=False)
        for z, r in [(3.668, 0.733), (4.128, 0.805), (4.465, 0.83), (6.096, 0.797), (6.646, 0.741)]:
            hoop((0, z, 0), r, 0.009, INK, ALLOY, 40, 5)
        # Narrow longitudinal joints only on the cover panels.
        for i in range(6):
            with place(O, yaw(i * tau / 6 + 0.45)):
                tube(
                    [
                        (0.0, z, r)
                        for z, r in [
                            (4.476, 0.837),
                            (4.963, 0.854),
                            (5.27, 0.852),
                            (5.596, 0.846),
                            (5.956, 0.825),
                            (6.08, 0.803),
                        ]
                    ],
                    0.005,
                    DARK,
                    ALLOY,
                    4,
                )
                for z, r in [(4.56, 0.846), (6.023, 0.82)]:
                    studs([(0.0, z, r)], 0.024, n=6)
    # A single outboard ram-air intake. The wing enters a separate shoe on
    # the inner face, so that the ducts and the structural joint never cross.
    with place((k * 0.793, -0.061, 5.203), yaw(k * pi * 0.5)):
        plate((0.0, 0.0, -0.028), 1.263, 0.609, 0.151, JADE, ENAMEL, 0.173, 0.037, 6)
        plate((0.0, 0.0, 0.036), 1.193, 0.537, 0.082, STEEL, ALLOY, 0.135, 0.028, 5)
        plate((0.0, 0.0, 0.064), 1.159, 0.503, 0.045, INK, ALLOY, 0.123, 0.02, 5)
        for i in range(-2, 3):
            with place((0.189 * i, 0.0, 0.088), yaw(k * 0.544)):

                def vane(u, v):
                    return (
                        0.082 * (u - 0.5) + 0.043 * (v - 0.5),
                        0.452 * (v - 0.5),
                        0.021 + 0.019 * sin(v * pi) - 0.037 * u,
                    )

                skin(ENAMEL, TEAL, 2, 4, vane, Z)
                tube([vane(0.17, j * 0.25) for j in range(5)], 0.012, STEEL, ALLOY, 5)
        four(0.526, 0.198, 0.08, r=0.016, n=6)
    with place((-k * 0.826, -0.01, 5.314), yaw(-k * pi * 0.5)):
        plate((0.0, 0.0, -0.062), 1.526, 0.429, 0.177, STEEL, ALLOY, 0.137, 0.036, 5)
        plate((0.0, 0.0, 0.008), 1.492, 0.387, 0.095, JADE, ENAMEL, 0.111, 0.02, 5)
        for side in SIDES:
            cyl((side * 0.661, -0.133, 0.054), (side * 0.661, 0.123, 0.054), 0.037, BRONZE, ALLOY, 8)
            plate((side * 0.571, 0.014, 0.065), 0.087, 0.321, 0.027, STEEL, ALLOY, 0.029, 0.01)
    with place((0, 0.797, 5.228)):
        rounded((0.0, -0.005, 0.0), (0.817, 0.097, 1.928), DARK, ALLOY, 0.157, 0.024, 5)
        rounded((0.0, 0.033, 0.0), (0.813, 0.075, 1.921), IVORY, ENAMEL, 0.153, 0.025, 5)
        rounded((0.0, 0.075, -0.15), (0.428, 0.064, 1.157), PEARL, ENAMEL, 0.109, 0.023, 5)
        with place((0.0, 0.071, 0.0), pitch(-pi * 0.5)):
            four(0.309, 0.722, 0.0, r=0.022, metal=STEEL, n=7)
            for s in SIDES:
                box((s * 0.207, -0.469, 0.011), (0.091, 0.157, 0.036), STEEL, ALLOY, 0.006)
                box((s * 0.207, -0.468, 0.029), (0.06, 0.136, 0.022), CARMINE, ENAMEL, 0.006)
                studs([(s * 0.207, -0.491, 0.04)], r=0.015, metal=BRIGHT, n=6)
            for i in range(3):
                plate((0.0, -0.609 - 0.077 * i, 0.0), 0.313, 0.044, 0.016, DARK, ENAMEL, 0.018, 0.006, 2)
    for side in SIDES:
        # Silver catches over the two detachable service bands.
        for angle in (0.85, 1.99):
            with place(O, roll(side * angle)), place((0, 0.797, 4.102), pitch(-pi * 0.5)):
                plate((0.0, 0.0, 0.008), 0.127, 0.227, 0.041, LINER, ALLOY, 0.036, 0.009, 3)
                studs([(0.0, s * 0.068, 0.028) for s in SIDES], 0.018, STEEL, n=6)


def turbine(rear):
    # Each spoke is a twisted vane. Keep the centre of the exhaust clear.
    z = 7.079 if rear else FORWARD
    reach = 0.637 if rear else 0.586
    orientation = 0 if rear else pi
    with place((0.0, 0.0, z), yaw(orientation)):
        with place(O, pitch(pi * 0.5)):
            turn(
                O,
                [
                    (-0.018, reach + 0.004),
                    (-0.055, reach),
                    (-0.21, reach),
                    (-0.34, reach * 0.94),
                    (-0.409, reach * 0.67),
                    (-0.43, 0.001),
                ],
                "343943",
                ALLOY,
                44,
                caps=False,
            )
            hoop((0.0, -0.026, 0.0), reach - 0.004, 0.014, DARK, ALLOY, 36, 5)
            hoop((0.0, -0.274, 0.0), reach * 0.956, 0.021, STEEL, ALLOY, 32, 5)
            hoop((0.0, -0.165, 0.0), 0.259, 0.018, STEEL, ALLOY, 32, 6)
            turn(
                O,
                [(-0.42, 0.23), (-0.28, 0.298), (-0.186, 0.275), (-0.137, 0.228), (-0.130, 0.208)],
                DARK,
                ALLOY,
                25,
                caps=False,
            )
            hoop((0, -0.126, 0), 0.218, 0.026, STEEL, ALLOY, 28, 7)
            turn(
                O,
                [
                    (-0.130, 0.208),
                    (-0.114, 0.2),
                    (-0.097, 0.184),
                    (-0.091, 0.153),
                    (-0.083, 0.12),
                    (-0.076, 0.001),
                ],
                "43567e" if rear else "3c4349",
                ALLOY,
                24,
                caps=False,
            )
            if rear:
                glow((0.0, -0.066, 0.0), Y, ICE, 0.622)
                hoop((0.0, -0.085, 0), 0.125, 0.009, ICE, LIGHT, 24, 5)
                turn(
                    O,
                    [(-0.081, 0.119, 0.46), (-0.075, 0.092, 0.71), (-0.069, 0.052), (-0.067, 0.0)],
                    ICE,
                    LIGHT,
                    24,
                    caps=False,
                )
            else:
                hoop((0.0, -0.104, 0.0), 0.156, 0.014, BRONZE, ALLOY, 24, 6)
                turn(
                    O,
                    [
                        (-0.132, 0.141),
                        (-0.082, 0.131),
                        (-0.046, 0.114),
                        (-0.024, 0.076),
                        (-0.018, 0.044),
                        (-0.016, 0.0),
                    ],
                    "515256",
                    ALLOY,
                    26,
                    caps=False,
                )
        for i in range(12):
            with place(B=roll(i * tau / 12)):

                def vane(u, v):
                    x = 0.218 + (reach - 0.192) * u
                    return (
                        x,
                        (v - 0.5) * (0.134 + 0.118 * u) + 0.061 * u,
                        -0.292 + v * (0.137 + 0.107 * u) - 0.039 * u * u,
                    )

                skin(ALLOY, "51585e", 3, 2, vane, (0, -1, 0.89))
                beam(vane(0.0, 1.0), vane(1.0, 1.0), 0.024, 0.032, STEEL, ALLOY, 0.005)
                if i % 2 == 0:
                    ell((reach - 0.022, 0.153, -0.124), (0.012, 0.015, 0.017), BRONZE, ALLOY, 6, 3)


def wing():
    # Widen at the roots, thinner and slightly higher at the thrust axes.
    def point(k, u, v):
        x = (u * 2.0 - 1.0) * 3.16
        w = (abs(x) / 3.16) ** 2
        z = 4.64 + w * 0.685 + (v - 0.5) * (0.90 + w * 0.375)
        y = 1.144 + 0.29 * w + 0.048 * sin(v * pi) + k * (0.079 + 0.029 * w)
        return x, y, z

    with collider():
        for k in SIDES:
            skin(ENAMEL, IVORY, 36, 4, lambda u, v, k=k: point(k, u, v), (0, k, 0))
        for v in [0.0, 1.0]:
            skin(ALLOY, BRIGHT, 36, 1, lambda u, w, v=v: point(w * 2.0 - 1.0, u, v), (0, 0, 2 * v - 1))
    for v in [0.0, 1.0]:
        for k in SIDES:
            tube([point(k, i / 36, v) for i in range(37)], 0.018, STEEL, ALLOY, 5)
        with place((0, 1.145, point(0, 0.5, v)[2]), yaw(0 if v else pi)):
            plate(O, 0.463, 0.141, 0.080, DARK, ALLOY, 0.053, 0.009)
            glow((0.0, 0.0, 0.055), Z, AMBER, 0.341)
            plate((0, 0, 0.038), 0.338, 0.087, 0.013, AMBER, LIGHT, 0.037, 0.005)
            for s in SIDES:
                box((s * 0.062, 0, 0.047), (0.012, 0.104, 0.021), STEEL, ALLOY, 0.003)
    for i in [4, 9, 14, 22, 27, 32]:
        tube([point(1, i / 36, j / 6) for j in range(7)], 0.006, STEEL, ALLOY, 5)
    for s in SIDES:
        with place((s * 1.56, 1.28, 4.79), roll(0.084 * s)):
            cyl(O, (0.0, 0.048, 0.0), 0.059, STEEL, ALLOY, 12)
            ell((0.0, 0.045, 0.0), (0.041, 0.033, 0.041), AMBER, LIGHT, 10, 4)


def support(k):
    # A swept, wing-shaped pylon. The broad central enamel insert follows
    # its curvature, and the two lips meet the wing on either side.
    def centre(t):
        return bezier(
            (k * 2.19, 0.292, 3.55),
            (k * 2.342, 0.619, 4.022),
            (k * 2.727, 1.071, 4.615),
            (k * 3.243, 1.436, 5.23),
            t,
        )

    def foil(u, v):
        chord = 0.579 - 0.174 * sin(v * pi)
        width = 0.241 - 0.061 * sin(v * pi)
        x, y, z = centre(v)
        lip = chord * sin(u)
        return x + k * width * cos(u), y - 0.139 * lip * (1.0 - v) - 0.073 * sin(u) * sin(v * pi), z + lip

    for a, b, col, m in [
        (-0.91, 0.91, TEAL, ENAMEL),
        (0.91, pi - 0.91, IVORY, ENAMEL),
        (pi - 0.91, pi + 0.91, TEAL, ENAMEL),
        (pi + 0.91, tau - 0.91, PEARL, ENAMEL),
    ]:

        def panel(u, v, a=a, b=b):
            return foil(a + (b - a) * u, v)

        def n(v, a=a, b=b):
            return (k * cos((a + b) * 0.5), -0.39 * sin((a + b) * 0.5), sin((a + b) * 0.5))

        with collider():
            skin(m, col, 6, 10, panel, n)
        tube([foil(a, j / 12) for j in range(13)], 0.016, STEEL, ALLOY, 6)
    with place((k * 2.19, 0.226, 3.548), pitch(0.139)), place(O, roll(-0.079 * k)):
        rounded(O, (0.756, 0.123, 1.507), STEEL, ALLOY, 0.286, 0.044, 6)
        rounded((0, 0.058, 0.0), (0.684, 0.089, 1.401), JADE, ENAMEL, 0.267, 0.033, 6)
        with place((0.0, 0.105, 0.0), pitch(-pi * 0.5)):
            four(0.251, 0.437, 0.0, r=0.022, metal=BRONZE, n=7)
            for sign in SIDES:
                studs([(0.0, sign * 0.644, 0.0)], r=0.024, metal=STEEL, n=6)


def build():
    wing()
    for k in SIDES:
        support(k)
        with place((k * POD_X, POD_Y, 0.0)):
            cowl(k)
            turbine(False)
            turbine(True)
