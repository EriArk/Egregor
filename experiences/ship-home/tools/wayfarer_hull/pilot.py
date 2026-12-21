# SPDX-License-Identifier: GPL-3.0-or-later
"""Occupied helm seen through the outer windscreen.

One small pressure-suit silhouette, with a dark visor in place of a
portrait. No second avatar rig, player resources or collision body.
"""

from math import cos, pi, sin

from common import AMBER, BRIGHT, BRONZE, INK, IVORY, MINT, NACELLE, SIDES, STEEL, TEAL, skin
from forge import ALLOY, CANVAS, ENAMEL, O, basis, box, cyl, ell, hoop, pitch, place, roll, sub, tube, turn
from foundry import LIT

SUIT, RUBBER, CUFF = "285660", "18222a", "d6c6a4"
HELM = (0.0, 0.979, -2.855)


def helmet():
    # The lower edge of the visor rises around the cheek plates.
    def face(u, v):
        a = (u - 0.5) * 2.75
        f = 0.394 - (0.945 - 0.12 * cos(2.0 * a)) * v
        return (0.161 * cos(f) * sin(a), 0.164 * sin(f), -0.17 * cos(f) * cos(a))

    with place(HELM, pitch(-0.064)):
        turn(
            O,
            [
                (-0.145, 0.061),
                (-0.124, 0.099),
                (-0.071, 0.137),
                (0.006, 0.151),
                (0.073, 0.136),
                (0.119, 0.099),
                (0.146, 0.053),
                (0.154, 0.0),
            ],
            IVORY,
            ENAMEL,
            20,
            False,
            (1.0, 1.059),
        )
        turn(
            O,
            [(0.067, 0.136), (0.070, 0.139), (0.077, 0.135), (0.081, 0.128)],
            STEEL,
            ALLOY,
            20,
            False,
            (1.0, 1.059),
        )
        skin(NACELLE, "122536", 16, 6, face, lambda p: p)
        for edge in [0.0, 1.0]:
            tube([face(i / 16.0, edge) for i in range(17)], 0.009, RUBBER, ALLOY, 6)
            tube([face(edge, i / 6.0) for i in range(7)], 0.009, BRIGHT, ALLOY, 5)
        for side in SIDES:
            with place((side * 0.144, -0.012, -0.004), roll(-side * pi * 0.5)):
                turn(O, [(-0.034, 0.066), (0.009, 0.066), (0.022, 0.05)], RUBBER, ALLOY, 12)
                turn((0.0, 0.019, 0.0), [(0.0, 0.046), (0.012, 0.042), (0.017, 0.034)], STEEL, ALLOY, 12)
                ell((0.0, 0.034, 0.0), (0.012, 0.004, 0.012), MINT, LIT, 7, 3)
            # Curved chin straps tuck under the comms housings.
            tube(
                [
                    (side * x, y, z)
                    for x, y, z in [
                        (0.138, -0.018, -0.028),
                        (0.122, -0.077, -0.061),
                        (0.082, -0.103, -0.097),
                        (0.0, -0.111, -0.114),
                    ]
                ],
                0.015,
                TEAL,
                ENAMEL,
                6,
            )
        with place((0.0, -0.106, -0.119), pitch(-0.37)):
            box(O, (0.098, 0.047, 0.032), STEEL, ALLOY, 0.009)
            for i in (-1, 0, 1):
                box((i * 0.022, 0.0, -0.017), (0.011, 0.026, 0.006), INK, ALLOY, 0.0)


def jacket():
    # Outer overalls bulge slightly where the belt crosses the hips.
    with place((0.0, 0.486, -2.822), pitch(0.123)):
        turn(
            O,
            [
                (0.0, 0.117),
                (0.033, 0.147),
                (0.103, 0.13),
                (0.196, 0.152),
                (0.24, 0.153),
                (0.286, 0.128),
                (0.31, 0.072),
            ],
            SUIT,
            CANVAS,
            14,
            True,
            (1.0, 0.731),
        )
        turn(O, [(0.044, 0.151), (0.082, 0.143)], RUBBER, CANVAS, 14, False, (1.0, 0.735))
        for side in SIDES:
            shoulder = [
                (side * x, y, z)
                for x, y, z in [
                    (0.089, 0.308, 0.027),
                    (0.095, 0.313, -0.025),
                    (0.101, 0.279, -0.077),
                    (0.078, 0.198, -0.096),
                    (0.074, 0.107, -0.09),
                    (0.065, 0.064, -0.098),
                ]
            ]
            tube(shoulder, 0.017, RUBBER, CANVAS, 6)
            box((side * 0.078, 0.199, -0.11), (0.052, 0.042, 0.018), BRONZE, ALLOY, 0.005)
            box((side * 0.078, 0.199, -0.118), (0.031, 0.019, 0.008), RUBBER, ALLOY, 0.0)
        with place((0.0, 0.247, -0.105), pitch(0.186)):
            box(O, (0.108, 0.044, 0.022), STEEL, ALLOY, 0.005)
            for j in (-1.0, 0.0, 1.0):
                box((0.029 * j, 0.0, -0.012), (0.019, 0.009, 0.007), MINT if j else AMBER, LIT, 0.0)
    turn(
        (0.0, 0.778, -2.828),
        [(0.0, 0.095), (0.038, 0.089), (0.053, 0.098), (0.061, 0.112), (0.087, 0.093)],
        RUBBER,
        ALLOY,
        14,
    )
    hoop((0.0, 0.816, -2.828), 0.094, 0.012, CUFF, ALLOY, 14, 5)


def limbs(k):
    shoulder = (0.157 * k, 0.753, -2.806)
    elbow = (0.279 * k, 0.597, -2.804)
    wrist = (0.314 * k, 0.673, -2.998)
    hand = (0.326 * k, 0.707, -3.047)
    # Arms follow the seat's yokes. The elbows fit inside the bolsters.
    ell(shoulder, (0.077, 0.078, 0.075), SUIT, CANVAS, 10, 5)
    with place(shoulder, basis(sub(elbow, shoulder))):
        turn(O, [(0.0, 0.077), (0.067, 0.068), (0.161, 0.049), (0.201, 0.057)], SUIT, CANVAS, 10, False)
        turn(O, [(0.035, 0.077), (0.071, 0.069)], CUFF, ENAMEL, 10, False)
    ell(elbow, (0.055, 0.057, 0.055), RUBBER, CANVAS, 9, 4)
    with place(elbow, basis(sub(wrist, elbow))):
        turn(O, [(0.0, 0.052), (0.064, 0.061), (0.186, 0.046), (0.217, 0.042)], TEAL, CANVAS, 10, False)
        turn(O, [(0.141, 0.057), (0.178, 0.051)], CUFF, ENAMEL, 10)
        turn(O, [(0.181, 0.05), (0.225, 0.048)], STEEL, ALLOY, 10)
    cyl(wrist, hand, 0.036, RUBBER, CANVAS, 8)
    with place(hand, pitch(-0.286)):
        ell(O, (0.052, 0.048, 0.059), RUBBER, CANVAS, 9, 4)
        for i in (-1.5, -0.5, 0.5, 1.5):
            ell((k * 0.013, 0.017 * i, -0.045), (0.038, 0.012, 0.024), SUIT, CANVAS, 7, 3)
        ell((-k * 0.031, 0.041, 0.001), (0.021, 0.018, 0.032), TEAL, CANVAS, 8, 3)
    knee = (0.103 * k, 0.483, -3.064)
    cyl((k * 0.096, 0.511, -2.819), knee, 0.071, SUIT, CANVAS, 10)
    ell(knee, (0.069, 0.073, 0.071), RUBBER, CANVAS, 8, 4)
    cyl(knee, (k * 0.112, 0.247, -3.028), 0.056, SUIT, CANVAS, 8)
    ell((k * 0.112, 0.239, -3.061), (0.063, 0.052, 0.096), RUBBER, CANVAS, 8, 4)


def build():
    helmet()
    jacket()
    for side in SIDES:
        limbs(side)
