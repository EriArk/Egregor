# SPDX-License-Identifier: GPL-3.0-or-later
"""Pressure door, aft well and the three sliding leaves of the boarding ramp."""

from math import atan2, pi, sqrt

from common import (
    AMBER,
    BRIGHT,
    BRONZE,
    CENTRE,
    DARK,
    HATCH_Z,
    INK,
    IVORY,
    JADE,
    LINER,
    PEARL,
    SIDES,
    SILL,
    STEEL,
    TEAL,
    TREAD,
    WHEEL,
    collider,
    glow,
    insert,
    plate,
    rim,
    skin,
    strip,
    studs,
    surround,
)
from forge import (
    ALLOY,
    ENAMEL,
    LIGHT,
    O,
    Y,
    Z,
    add,
    box,
    cyl,
    meshes,
    mix,
    norm,
    pitch,
    place,
    rounded,
    scale,
    smooth,
    sub,
    turn,
    yaw,
)
from foundry import LIT

RAMP_LENGTH = 2.39


def fascia():
    # Common radii with the cut-out on shell.aft. Interior clearway is 3.20 x 1.96.
    shell = [
        (0.0, 0.080, IVORY, ENAMEL),
        (0.020, 0.104, PEARL, ENAMEL),
        (0.070, 0.104, STEEL, ALLOY),
        (0.091, 0.085, INK, ALLOY),
        (0.102, 0.071, LINER, ALLOY),
        (0.117, 0.070, STEEL, ALLOY),
        (0.155, 0.052, DARK, ENAMEL),
        (0.165, 0.031, INK, ALLOY),
    ]
    with place((0, CENTRE, HATCH_Z)):
        with collider():
            surround(O, 1.97, 1.152, 0.38, shell)
            # The uprights close the exposed shoulders of the gasket.
            a = list(rim(1.805, 0.987, 0.215, 6))
            b = list(rim(1.60, 0.98, 0.233, 6))
            for i in range(len(a)):
                k = (i + 1) % len(a)
                n = norm((-a[i][2] - a[k][2], -a[i][3] - a[k][3], 0.41))
                strip(
                    ENAMEL,
                    DARK,
                    [(a[j][0], a[j][1], 0.031) for j in (i, k)],
                    [(b[j][0], b[j][1], -0.006) for j in (i, k)],
                    n,
                )
        for s in SIDES:
            with place((s * 1.714, 0.0, 0.021)):
                plate(O, 0.195, 0.731, 0.073, INK, ALLOY, 0.089, 0.025, 5)
                plate((0.0, 0.0, 0.048), 0.151, 0.669, 0.034, BRONZE, ALLOY, 0.068, 0.016, 4)
                glow((0.0, 0.0, 0.088), Z, AMBER, 0.551)
                plate((0.0, 0.0, 0.064), 0.094, 0.588, 0.024, AMBER, LIGHT, 0.044, 0.011, 5)
                studs([(0, y, -0.005) for y in (-0.739, -0.473, 0.473, 0.739)], r=0.022)
        for s in SIDES:
            studs(
                [(x, s * 1.105, 0.102) for x in [-1.57, -1.14, -0.68, -0.21, 0.21, 0.68, 1.14, 1.57]],
                r=0.017,
                metal=STEEL,
            )
        # Back of the retaining rail, leaving the shallow slot below the sill.
        with collider():
            surround(O, 1.60, 0.98, 0.233, [(0.0, -0.006, STEEL, ALLOY), (-0.018, -0.044, INK, ALLOY)])
        for x in (-1.17, 0.0, 1.17):
            box((x, -1.026, 0.049), (0.165, 0.076, 0.138), DARK, ALLOY, 0.013)
            plate((x, -1.058, 0.094), 0.196, 0.062, 0.025, INK, ALLOY, 0.016)
            cyl((x - 0.081, -1.058, 0.108), (x + 0.081, -1.058, 0.108), 0.026, BRIGHT, ALLOY, 10)
            for s in SIDES:
                cyl((x + s * 0.041, -1.058, 0.108), (x + s * 0.063, -1.058, 0.108), 0.031, BRONZE, ALLOY, 10)


def shutter_skin(side, x0, x1, y, h, r, z0, z1, colour, slot):
    """A row of tambour strips with rounded corners and a rolled front lip.

    Keep the broad faces split too. Each strip follows the side track in
    wayfarer_hull.gdshader. The painted wings are laid across the same pitch.
    """

    def height(x):
        edge = max(0.0, r - min(x - x0, x1 - x))
        return h - r + sqrt(max(0.0, r * r - edge * edge))

    bevel = min(0.014, (z1 - z0) * 0.39)
    stations = [
        (1.0, 0.0, z0, 0.67, -0.74),
        (1.0, 0.0, z1 - bevel, 0.98, 0.16),
        (1.0, 0.3 * bevel, z1 - 0.3 * bevel, 0.707, 0.707),
        (1.0, bevel, z1, 0.062, 0.999),
        (-1.0, bevel, z1, -0.062, 0.999),
        (-1.0, 0.3 * bevel, z1 - 0.3 * bevel, -0.707, 0.707),
        (-1.0, 0.0, z1 - bevel, -0.98, 0.16),
        (-1.0, 0.0, z0, -0.67, -0.74),
    ]
    xs = [x0] + [j * 0.052 for j in range(1, 34) if x0 < j * 0.052 < x1] + [x1]
    v = meshes[slot]
    prev = []
    for x in xs:
        row = []
        high = height(x)
        for sign, offset, z, dy, dz in stations:
            pt = (side * x, y + sign * (high - offset), z)
            row.append(v.vertex(pt, norm((0.0, dy, dz)), colour, pt[0], pt[1]))
        if prev:
            v.connect(prev + [prev[0]], row + [row[0]])
        prev = row
    for x, k in ((x0, -1), (x1, 1)):
        edge = height(x)
        strip(
            slot,
            colour,
            [(side * x, y + sign * edge, z0) for sign in SIDES],
            [(side * x, y + sign * (edge - bevel), z1) for sign in SIDES],
            (side * k, 0.0, 0.0),
        )


def door(s):
    # 52 mm hinge pitch. Clear of the deck, roof fittings and guided load.
    shutter_skin(s, 0.0001, 1.716, 0.0, 0.989, 0.054, -0.047, 0.027, INK, ALLOY)
    shutter_skin(s, 0.022, 1.694, 0.0, 0.973, 0.089, 0.018, 0.061, LINER, ALLOY)
    shutter_skin(s, 0.049, 1.659, 0.0, 0.934, 0.106, 0.058, 0.089, IVORY, ENAMEL)
    for i in range(15):
        with place((s * (0.051 + i * 0.109), 0.0, -0.052)):
            box(O, (0.034, 1.777, 0.036), STEEL, ALLOY, 0.008)

    # Teal swallowtail and the two red status bars are flush with the leaf.
    def tail(u, v):
        x = 0.131 + 1.481 * u
        y = -0.724 + 0.661 * smooth(0.0, 0.377, u) + 0.748 * smooth(0.59, 1.11, u)
        return s * x, y - v * (0.011 + 0.242 * smooth(0.0, 0.243, u)), 0.0914

    skin(ENAMEL, TEAL, 35, 1, tail, Z)
    for x in (0.139, 1.529):
        studs([(x * s, y, 0.089) for y in [-0.84, 0.84]], r=0.022, metal=STEEL, n=7)
    studs([(1.53 * s, y, 0.089) for y in [-0.36, 0.0, 0.36]], r=0.016, metal=STEEL, n=6)
    shutter_skin(s, 0.322, 0.772, -0.766, 0.072, 0.059, 0.081, 0.109, BRIGHT, ALLOY)
    shutter_skin(s, 0.353, 0.741, -0.766, 0.056, 0.047, 0.102, 0.118, INK, ALLOY)
    shutter_skin(s, 0.412, 0.683, -0.766, 0.021, 0.019, 0.117, 0.123, "ff4120", LIT)
    for y in (-0.68, 0.684):
        with place((s * 1.616, y, 0.06)):
            box(O, (0.064, 0.167, 0.074), STEEL, ALLOY, 0.014)
            cyl((0, -0.068, 0.044), (0, 0.068, 0.044), 0.026, BRONZE, ALLOY, 8)


def bulkhead():
    # Five sliding tracks in each wall. The 55 mm stations also identify
    # the moving plates to wayfarer_hull.gdshader, for just one draw.
    for side in SIDES:
        for i in range(5):
            with place((side * (i + 0.5) * 0.368, CENTRE, 2.095 + i * 0.055)):
                box(O, (0.367 if i == 0 else 0.390, 2.013, 0.031), INK, ALLOY, 0.004)
                plate((0.0, 0.0, 0.013), 0.361, 1.924, 0.016, STEEL, ALLOY, 0.059, 0.005)
                plate((0.0, 0.0, 0.020), 0.306, 1.871, 0.006, JADE, ENAMEL, 0.063, 0.002)
                for j in range(-3, 4):
                    insert((0.0, j * 0.21, 0.02371), 0.283, 0.152, 0.014, DARK, ALLOY)
                if not i or i == 4:
                    plate((0.0, 0.0, 0.024), 0.050, 0.393, 0.003, AMBER, LIGHT, 0.017, 0.001)
                elif i == 2:
                    for j in range(-2, 3):
                        box((0.0, 0.051 * j, 0.024), (0.109, 0.012, 0.003), STEEL, ALLOY, 0.001)


def feeder(back):
    """Dark return past the transfer door, wrapping the lift to port.

    Only the outside view can see this continuation of the liner. The
    moving room-scale equipment and its own floor use the cabin layer.
    """
    left, right = -3.24, 1.85
    front, roof = -1.28, -0.573
    zs = (front, back)
    strip(ALLOY, INK, [(left, roof, z) for z in zs], [(right, roof, z) for z in zs], (0, -1, 0))
    strip(ALLOY, INK, [(right, SILL, z) for z in zs], [(right, roof, z) for z in zs], (-1, 0, 0))
    strip(ALLOY, INK, [(left, -2.04, z) for z in zs], [(left, roof, z) for z in zs], (1, 0, 0))
    strip(TREAD, DARK, [(left, -2.04, z) for z in zs], [(-right, SILL, z) for z in zs], Y)
    strip(
        ENAMEL,
        DARK,
        [(x, SILL, front) for x in (-right, right)],
        [(x, roof, front) for x in (-right, right)],
        Z,
    )
    for z in zs:
        strip(
            ENAMEL,
            INK,
            [(left, -2.04, z), (-right, SILL, z)],
            [(left, roof, z), (-right, roof, z)],
            (0, 0, 1 if z == front else -1),
        )
    # Floor returns only around the passenger shaft. Leave the bore
    # clear all the way from the lift to its ceiling fitting.
    centre = add(WHEEL, (0.0, SILL, 0.0))
    corners = [(-right, SILL, front), (right, SILL, front), (right, SILL, back), (-right, SILL, back)]
    for i, c in enumerate(corners):
        for j in range(20):
            edge = [mix(corners[i - 1], c, k / 20.0) for k in (j, j + 1)]
            inner = [add(centre, scale(norm(sub(p, centre)), 0.836)) for p in edge]
            strip(TREAD, DARK, inner, edge, Y)
    with place(WHEEL):
        turn(
            O,
            [
                (SILL - 0.014, 0.849),
                (-2.51, 0.862),
                (-2.464, 0.849),
                (-0.721, 0.849),
                (-0.667, 0.867),
                (roof, 0.867),
            ],
            JADE,
            ENAMEL,
            40,
            False,
        )
        turn(O, [(SILL - 0.012, 0.883), (SILL + 0.044, 0.892), (SILL + 0.097, 0.85)], STEEL, ALLOY, 40, False)
        for j in range(-3, 4):
            with place(O, yaw(j * pi * 0.21)):
                box((0.0, -1.56, 0.846), (0.091, 1.47, 0.035), INK, ALLOY, 0.0)
                box((0.0, -1.56, 0.862), (0.028, 1.424, 0.016), STEEL, ALLOY, 0.0)
                box((0.0, -1.082, 0.871), (0.021, 0.227, 0.009), AMBER, LIT, 0.0)
        for y in [-2.289, -0.838]:
            turn(O, [(y - 0.034, 0.848), (y, 0.87), (y + 0.052, 0.848)], STEEL, ALLOY, 36, False)
    for x in [-1.677, -1.128, -0.58, -0.032]:
        box((x, -1.584, front + 0.017), (0.058, 2.0, 0.071), STEEL, ALLOY, 0.0)
        box((x, -0.821, front + 0.054), (0.026, 0.221, 0.017), AMBER, LIT, 0.0)
    for x, z in [(-1.077, 0.511), (-0.842, 1.542)]:
        box((x, roof - 0.015, z), (0.734, 0.045, 0.157), STEEL, ALLOY, 0.008)
        box((x, roof - 0.036, z), (0.553, 0.017, 0.098), AMBER, LIT, 0.004)


def tunnel():
    start = 2.066
    end = HATCH_Z - 0.055
    feeder(start)
    with collider():
        strip(
            TREAD,
            DARK,
            [(-1.85, SILL, z) for z in (start, end + 0.055)],
            [(1.85, SILL, z) for z in (start, end + 0.055)],
            Y,
            16,
        )
        strip(
            ENAMEL,
            DARK,
            [(-1.85, -0.573, z) for z in (start, end)],
            [(1.85, -0.573, z) for z in (start, end)],
            (0, -1, 0),
            16,
        )
        for s in SIDES:
            strip(
                ALLOY,
                INK,
                [(s * 1.85, SILL, z) for z in (start, end)],
                [(s * 1.85, -0.573, z) for z in (start, end)],
                (-s, 0, 0),
                8,
            )
    # Ribbed lock lining. Behind the last bow, the two doors park vertically.
    for z in (2.582, 3.071, 3.472):
        surround(
            (0.0, CENTRE, z),
            1.867,
            1.170,
            0.33,
            [
                (0.0, -0.12, JADE, ENAMEL),
                (0.129, -0.116, DARK, ALLOY),
                (0.172, -0.066, STEEL, ALLOY),
                (0.176, 0.05, INK, ALLOY),
                (0.139, 0.083, STEEL, ALLOY),
                (0.072, 0.111, DARK, ENAMEL),
            ],
            trim=1.046,
        )
        for s in SIDES:
            for y in (-0.36, 0.38):
                box((s * 1.688, CENTRE + y, z), (0.056, 0.142, 0.270), BRONZE, ALLOY, 0.014)
                box((s * 1.651, CENTRE + y, z), (0.026, 0.101, 0.199), DARK, ALLOY, 0.006)
    for s in SIDES:
        for y in (-0.36, 0.38):
            cyl((s * 1.677, CENTRE + y, 2.276), (s * 1.677, CENTRE + y, 3.593), 0.039, BRIGHT, ALLOY, 8)
        # The rollers deposit the leaf clear of the vehicle, behind
        # the shoulder moulding. The bright inboard rail stays visible.
        for k in SIDES:
            pt = (s * 1.703, CENTRE + k * 0.951, 4.477)
            box(pt, (0.211, 0.093, 1.784), DARK, ALLOY, 0.015)
            box(add(pt, (-s * 0.094, 0.0, 0.0)), (0.029, 0.056, 1.694), STEEL, ALLOY, 0.008)
            for j in (-1, 0, 1):
                if k > 0:
                    box(add(pt, (0.0, 0.049, 0.586 * j)), (0.151, 0.071, 0.083), INK, ALLOY, 0.011)
                with place(add(pt, (-s * 0.098, 0.0, 0.586 * j)), yaw(-s * pi * 0.5)):
                    studs([(0.0, 0.0, 0.011)], r=0.021, metal=BRONZE, n=6)
        # Recessed tracks for the magnetic saddle, 780 mm on centres.
        box((s * 0.39, SILL, 4.0), (0.156, 0.015, 3.48), INK, ALLOY, 0.004)
        for edge in SIDES:
            box((s * 0.39 + edge * 0.058, SILL + 0.009, 4.0), (0.024, 0.015, 3.47), STEEL, ALLOY, 0.003)
        box((s * 1.283, SILL, 4.0), (0.161, 0.018, 3.47), STEEL, ALLOY, 0.004)
        for i in range(8):
            box((s * 1.283, SILL + 0.011, 2.553 + i * 0.409), (0.068, 0.009, 0.269), AMBER, LIGHT, 0.003)
    for i in range(4):
        z = 2.762 + i * 0.795
        for x in (-1.049, 0, 1.049):
            glow((x, -0.652, z), (0, -1, 0.31), AMBER, 0.436)
            rounded((x, -0.592, z), (0.579, 0.042, 0.233), STEEL, ALLOY, 0.041, 0.008, 2)
            rounded((x, -0.615, z), (0.461, 0.016, 0.136), AMBER, LIGHT, 0.035, 0.006, 2)
    for i in range(5):
        box((0, -0.583, 2.426 + i * 0.797), (3.281, 0.031, 0.047), INK, ALLOY, 0.006)


def ramp(i):
    # The innermost tongue has a tapered nose to meet terrain without a step.
    half = 1.360 - i * 0.098
    L = RAMP_LENGTH
    main = L - (0.25 if i == 2 else 0.21)
    # A 32 mm sandwich tray leaves 15 mm for the raised tread and
    # indicators on the next tongue. The actuators nest outboard of it.
    box((0.0, -0.016, main * 0.5), (2 * half, 0.032, main), STEEL, ALLOY, 0.005)
    for j in range(3):
        z = main * (j + 0.5) / 3.0
        box((0.0, -0.005, z), (half * 2.0 - 0.51, 0.020, main / 3.0 - 0.063), "252c32", TREAD, 0.007)
    for s in SIDES:
        x = s * (half - 0.116)
        box((x, -0.009, main * 0.5), (0.203, 0.029, main - 0.012), LINER, ALLOY, 0.005)
        box((x, 0.004, main * 0.5), (0.132, 0.007, main - 0.051), INK, ALLOY, 0.002)
        box((x + s * 0.105, -0.009, main * 0.5), (0.047, 0.043, main), BRIGHT, ALLOY, 0.006)
        for j in range(3):
            z = main * (0.5 + j) / 3.0
            if i and j == 0:
                z += 0.1
            box((x, 0.009, z), (0.068, 0.007, 0.249), AMBER, LIGHT, 0.002)
            box((x, 0.008, z + 0.211), (0.080, 0.007, 0.057), STEEL, ALLOY, 0.002)
            box((x, 0.011, z + 0.211), (0.029, 0.003, 0.013), INK, ALLOY, 0.0)
        # Visible returns and nested actuators below the deck lip. The
        # carriers are 98 mm apart so adjacent barrels clear one another.
        rim = s * (half - 0.04)
        cyl((rim, -0.057, 0.034), (rim, -0.057, main - 0.032), 0.035, DARK, ALLOY, 8)
        cyl((rim, -0.057, 0.102), (rim, -0.057, main - 0.337), 0.041, BRIGHT, ALLOY, 8)
        with place((rim, -0.057, main - 0.034), pitch(pi * 0.5)):
            turn(
                O,
                [(-0.033, 0.036), (-0.019, 0.042), (0.005, 0.042), (0.009, 0.036), (0.009, 0.03)],
                STEEL,
                ALLOY,
                10,
                False,
            )
            turn(O, [(0.006, 0.032), (0.012, 0.026), (0.012, 0.018)], BRONZE, ALLOY, 10)
            turn(O, [(0.01, 0.016), (0.014, 0.012)], INK, ALLOY, 6)
        for z in [0.122, main - 0.401]:
            box((rim, -0.047, z), (0.095, 0.112, 0.077), STEEL, ALLOY, 0.009)
    # The shallow ribs run across the underside, outside the sliders.
    for t in [0.236, 0.468, 0.759]:
        z = main * t
        box((0.0, -0.031, z), (half * 2.0 - 0.185, 0.007, 0.054), LINER, ALLOY, 0.002)
    # Each toe is a shallow wedge descending to the nested leaf. A slightly
    # wider, polished cap over the leading edge sheds dirt when retracting.
    tip = 0.002 if i == 2 else -0.042
    start = (0.0, 0.005, main)
    end = (0.0, tip, L)
    slope = norm((0.0, L - start[2], start[1] - end[1]))
    strip(
        ALLOY,
        BRIGHT,
        [(x, start[1], start[2]) for x in (-half, half)],
        [(x, end[1], end[2]) for x in (-half, half)],
        slope,
    )
    strip(
        ALLOY,
        STEEL,
        [(x, -0.032, main) for x in (-half, half)],
        [(x, tip - 0.003, L) for x in (-half, half)],
        (0, -1, 0),
    )
    strip(ALLOY, DARK, [(x, tip - 0.003, L) for x in (-half, half)], [(x, tip, L) for x in (-half, half)], Z)
    strip(
        ALLOY,
        STEEL,
        [(x, -0.006, main - 0.002) for x in (-half, half)],
        [(x, 0.005, main) for x in (-half, half)],
        (0.0, 0.0, -1.0),
    )
    for s in SIDES:
        x = s * half
        strip(
            ALLOY,
            STEEL,
            [(x, y, main) for y in (-0.032, 0.005)],
            [(x, y, L) for y in (tip - 0.003, tip)],
            (s, 0, 0),
        )
        with place(
            (s * (half - 0.131), (0.005 + tip) * 0.5 + 0.003, (L + main) * 0.5),
            pitch(atan2(0.005 - tip, L - main)),
        ):
            box(O, (0.078, 0.013, 0.149), AMBER, LIGHT, 0.003)
    with place((0.0, (0.005 + tip) * 0.5 + 0.003, (L + main) * 0.5), pitch(atan2(0.005 - tip, L - main))):
        for j in range(-4, 5):
            box((j * 0.150, 0.0, 0.0), (0.086, 0.008, 0.027), DARK, ALLOY, 0.003)
