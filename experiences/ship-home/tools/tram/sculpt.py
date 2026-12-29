# SPDX-License-Identifier: GPL-3.0-or-later
"""Original observation tram. Y up, -Z forward, all dimensions in metres.

Uses the Pier 03 forge via the Frontier ground-crew kit. Rebuild from the
game directory with GODOT=... bash tools/tram/rebuild.sh /new/scratch/dir.
Each assembly is one surface. The moving parts share the same coil axle.
"""
from math import cos, pi, sin, tau
from pathlib import Path
import sys

import numpy as np

from bake import bake, samples
from kit import (
    X, Z, O, ALLOY, CANVAS, ENAMEL, LIGHT, WOOD, GLOW, LENS,
    BRASS, COPPER, MILK, MINT, CEDAR, SIDES, TEAK,
    beam, box, cross, cyl, dot, ell, hoop, lantern, madd, meshes,
    mix, norm, pitch, place, roll, rounded, scale, sub, trunk, tube, turn, yaw,
)

# A lapis underframe, malachite stove enamel and a warm bone lining.
NIGHT = "122139"
GASKET = "172733"
PETROL = "104754"
JADE = "168481"
CREAM = "ffe5bb"
HONEY = "ffad34"
BRIGHT = "ffd685"
OXIDE = "824e33"
BLACK = "0e1824"
BAYS = (-2.4, -.8, .8)
POSTS = (-3.2, -1.6, 0, 1.6, 3.2)


def skin(mat, colour, fn, outward, width, height):
    """Parametric shell with shared normals, oriented by its own section."""
    part = meshes[mat]
    last = []
    for j in range(height + 1):
        row = []
        v = j / height
        for i in range(width + 1):
            u = i / width
            p = fn(u, v)
            a = sub(fn(u + .0001, v), fn(u - .0001, v))
            b = sub(fn(u, v + .0001), fn(u, v - .0001))
            n = norm(cross(a, b))
            if dot(n, outward(p)) < 0:
                n = scale(n, -1)
            row.append(part.vertex(p, n, colour, u, v))
        if last:
            part.connect(last, row)
        last = row


def line(a, b, w, tint=BRASS, mat=ALLOY):
    beam(a, b, w, w, tint, mat, min(.012, w * .22))


def ring(p, r, w, tint=BRASS, mat=ALLOY, sides=24):
    with place(p, pitch(pi / 2)):
        hoop(O, r, w, tint, mat, sides, 6)


def rosette(p, r, back=False):
    """A three-leaf emblem, cut from the same brass as the bow headlamp."""
    with place(p, yaw(0 if back else pi)):
        cyl((0, 0, -.04), (0, 0, .014), r, PETROL, ENAMEL, 24)
        ring((0, 0, .016), r, r * .076, BRIGHT)
        for s in (-1, 0, 1):
            with place((0, -r * .51, .017), roll(-s * .69)):
                ell((0, r * .68, 0), (r * .17, r * (.52 if s == 0 else .39), .022),
                    BRIGHT, ALLOY, 8, 4)


def chair(p, angle, dye):
    """Pose datum corresponds to Lantern's seat cushion (not the feet)."""
    with place(p, yaw(angle)):
        rounded((0, -.145, -.016), (.62, .21, .53), CEDAR, WOOD, .084, .025, 2)
        rounded(O, (.614, .089, .49), dye, CANVAS, .086, .033, 3)
        with place((0, .202, -.209), pitch(-.135)):
            box(O, (.651, .57, .071), OXIDE, WOOD, .044)
            box((0, 0, .075), (.59, .513, .101), dye, CANVAS, .044)
            box((0, .254, .056), (.594, .062, .11), CREAM, CANVAS, .02)
        for s in SIDES:
            x = s * .311
            tube([(x, -.12, .179), (x, .091, .179), (x, .133, .136), (x, .139, -.209)],
                 .017, BRASS, ALLOY, 6)
            box((x, .145, -.013), (.07, .041, .34), TEAK, WOOD)


def saloon():
    # Clerestory, ribbed arched roof and raised sliding hatch.
    rounded((0, 1.11, 0), (3.08, .19, 6.72), PETROL, ENAMEL, .286, .074)
    rounded((0, 1.191, 0), (3.02, .074, 6.68), BRASS, ALLOY, .222, .023)
    rounded((0, 1.257, 0), (2.94, .121, 6.54), CREAM, ENAMEL, .25, .052)
    rounded((0, 1.345, 0), (1.56, .216, 6.02), PETROL, ENAMEL, .31, .024)
    rounded((0, 1.504, 0), (1.83, .167, 6.23), JADE, ENAMEL, .39, .08)
    for i in range(6):
        z = -2.46 + .96 * i
        rounded((0, 1.594, z), (1.34, .045, .895), "297979", ENAMEL, .135, .02, 3)
        for s in SIDES:
            box((s * .773, 1.365, z), (.022, .078, .81), MILK, LIGHT, .012)
    # Twin copper spines and the comb of the ventilation cowling.
    for s in SIDES:
        tube([(s * .502, 1.541, -2.97), (s * .55, 1.643, -2.688),
              (s * .55, 1.643, 2.697), (s * .512, 1.534, 2.94)],
             .033, BRASS, ALLOY, 6)
    rounded((0, 1.63, .111), (.655, .123, 1.618), PETROL, ENAMEL, .176, .044)
    for i in range(8):
        box((0, 1.698, -.525 + .183 * i), (.445, .051, .077), BRASS, ALLOY, .017)
    for z in POSTS:
        for s in SIDES:
            tube([(s * .73, 1.37, z * .85), (s * .817, 1.33, z * .876),
                  (s * 1.23, 1.328, z), (s * 1.467, 1.26, z)],
                 .026, BRASS, ALLOY, 6)
    for s in SIDES:
        x = s * 1.083
        tube([(x, 1.318, -2.96), (x, 1.423, -2.733), (x, 1.423, 2.656),
              (x, 1.316, 2.9)], .032, BRASS, ALLOY, 7)
        for z in [-1.6, 0, 1.6]:
            line((x, 1.315, z), (x, 1.425, z), .046, OXIDE)

    # Recess the floor; the bench and hips sit below the window ledge.
    box((0, -.65, 0), (2.89, .23, 6.5), NIGHT, ENAMEL)
    for i in range(12):
        box(((i - 5.5) * .218, -.524, 0), (.216, .05, 6.46), TEAK, WOOD, .004)
    for i, z in enumerate(BAYS):
        for s in SIDES:
            # The swivel seats look a little forward of the side windows.
            chair((s * .87, -.199, z), s * (1.82, 2.0, 1.82)[i], "af4531" if s == 1 else "257478")
            box((s * 1.31, .958, z), (.067, .054, 1.403), MILK, LIGHT)
            box((s * 1.375, -.04, z), (.194, .072, 1.544), TEAK, WOOD)
        with place((0, .782, z)):
            cyl((0, .175, 0), (0, .281, 0), .025, BRASS, ALLOY, 6)
            lantern(O, .77)
    # Travel cases stowed on the last pair of seats, under a leather strap.
    trunk((.87, -.15, .828), .51, .32, .39, "d16635")
    trunk((-.86, -.15, .821), .49, .373, .36, "237b80")
    # Panel lights above the rear vestibule. One boarding door per side.
    box((0, .218, 3.19), (2.87, 1.73, .11), TEAK, WOOD)
    for s in SIDES:
        x = s * 1.483
        for i in SIDES:
            z = 2.4 + .313 * i
            box((x, .17, z), (.13, 1.76, .606), JADE, ENAMEL, .028)
            with place((x + s * .074, .564, z), roll(-s * pi / 2)):
                rounded(O, (.736, .059, .444), BRASS, ALLOY, .136, .018, 3)
                rounded((0, .028, 0), (.66, .046, .377), NIGHT, ENAMEL, .117, .016, 3)
                rounded((0, .047, 0), (.605, .023, .334), PETROL, ENAMEL, .107, .01, 3)
            for y in [-.37, -.26, -.15]:
                box((x + s * .076, y, z), (.032, .033, .41), BRASS, ALLOY, .011)
            box((x + s * .1, .075, z - i * .235), (.059, .276, .046), BRIGHT, ALLOY)
        box((x, -.704, 2.4), (.476, .103, 1.437), GASKET, ENAMEL)
        box((s * 1.719, -.694, 2.4), (.031, .047, 1.369), HONEY, LIGHT)
        for z in [1.709, 3.087]:
            line((x, -.681, z), (x, 1.079, z), .166, CREAM, ENAMEL)
            tube([(x + s * .046, -.38, z), (x + s * .164, -.266, z),
                  (x + s * .164, .654, z), (x + s * .043, .786, z)], .033, BRASS, ALLOY, 6)


def pane(side, z, v):
    # The upper third rolls inward to meet the eave. The stops are also
    # sampled on this exact profile so that the glass stays in its rabbet.
    return (side * (1.504 + .043 * sin(pi * v) - .136 * v ** 5), -.031 + v * 1.124, z)


def frames():
    for s in SIDES:
        for z in POSTS[:4]:
            path = [pane(s, z, i / 9) for i in range(10)]
            tube(path, .083, PETROL, ENAMEL, 8)
            tube([madd(p, X, .058 * s) for p in path], .043, BRASS, ALLOY, 6)
            for y in [-.008, .917]:
                box((s * 1.509, y, z), (.174, .121, .209), BRASS, ALLOY)
        for z in BAYS:
            # Arched spandrels with double-stop brass glazing bars.
            for i in SIDES:
                arc = [pane(s, z + i * (.496 + .296 * cos(t * pi / 16)),
                            .665 + .291 * sin(t * pi / 16)) for t in range(9)]
                tube(arc, .029, BRASS, ALLOY, 6)
            line((s * 1.423, 1.02, z - .56), (s * 1.423, 1.02, z + .56), .047)
            for x in (s * 1.25, s * .09):
                box((x, .998, z), (.172, .053, 1.49), CEDAR, WOOD)
        # Fluted belt, fine pinstriping and a pressed wing badge.
        box((s * 1.333, -.382, -.824), (.356, .687, 4.957), JADE, ENAMEL, .057)
        for y, w, c in [(-.668, .074, BRASS), (-.582, .028, BRIGHT),
                        (-.158, .021, BRASS), (-.096, .059, BRIGHT), (-.039, .051, TEAK)]:
            box((s * 1.539, y, -.82), (.107, w, 4.93), c, ALLOY if c != TEAK else WOOD, .009)
        for z in (-3.13, -1.596, 0, 1.521):
            box((s * 1.515, -.367, z), (.034, .394, .031), PETROL, ENAMEL, .01)
            for y in [-.512, -.231]:
                ell((s * 1.536, y, z), (.016, .021, .021), BRASS, ALLOY, 6, 3)
        with place((s * 1.542, -.379, -.8), yaw(s * pi / 2)):
            for side in SIDES:
                for j in range(3):
                    y = .085 - .076 * j
                    a = (side * .174, y - .014, 0)
                    b = (side * (1.378 - .346 * j), y + .056, 0)
                    tube([a, mix(a, b, .3), b], [.027, .024, .004], BRIGHT, ALLOY, 5)
            rosette((0, 0, .017), .169, True)
        for z in [-2.85, 1.205]:
            for j in range(4):
                box((s * 1.52, -.373, z + j * .077), (.045, .212, .041), PETROL, ENAMEL, .01)
    # A dark recessed keel and two polished runners.
    rounded((0, -.867, 0), (2.984, .357, 6.693), PETROL, ENAMEL, .294, .081)
    rounded((0, -1.088, 0), (2.72, .183, 6.565), CREAM, ENAMEL, .317, .077)
    rounded((0, -1.213, 0), (2.27, .206, 6.264), NIGHT, ENAMEL, .385, .084)
    for s in SIDES:
        line((s * 1.497, -.892, -3.11), (s * 1.497, -.892, 3.11), .053, MINT, LIGHT)
        for z in [-2.21, 2.21]:
            with place((s * 1.17, -1.235, z)):
                turn(O, [(-.276, .206), (-.202, .285), (-.084, .324), (.141, .292)],
                     GASKET, ENAMEL, 12)
                hoop((0, -.146, 0), .306, .032, BRASS, ALLOY, 14)
                hoop((0, -.211, 0), .278, .016, MINT, LIGHT, 14)


def cab(u, v):
    a = tau * u
    return ((1.563 + .032 * sin(pi * v) - .226 * v ** 2) * sin(a),
            -.021 + 1.162 * v, -4.946 - (1.459 - .283 * v ** 2) * cos(a))


def bow():
    # Independent driver's bubble and a flexible, ribbed pressure coupling.
    # Partition with a porthole and low vent. The saloon ends here.
    box((0, .173, -3.243), (2.74, 1.749, .099), CEDAR, WOOD, .042)
    box((0, .236, -3.19), (1.373, 1.568, .09), PETROL, ENAMEL, .043)
    ring((0, .473, -3.13), .294, .038, BRASS)
    cyl((0, .473, -3.137), (0, .473, -3.115), .244, GASKET, ENAMEL, 18)
    for j in range(4):
        box((0, -.036 - .08 * j, -3.13), (.768, .042, .053), BRASS, ALLOY, .011)
    for side in SIDES:
        for i in range(3):
            box((side * (1.023 + i * .139), .161, -3.177), (.073, 1.663, .084), TEAK, WOOD, .014)
    for i in range(4):
        z = -3.258 - i * .122
        with place((0, .018, z), pitch(pi * .5)):
            rounded(O, (2.414 + .114 * (i % 2), .163, 2.11), GASKET if i % 2 else PETROL,
                    ENAMEL, .486, .043, 3)
    for s in SIDES:
        tube([(s * .913, -.271, -3.66), (s * 1.413, -.469, -3.49),
              (s * 1.437, -.414, -3.33), (s * 1.33, -.243, -3.17)], .067, BRASS, ALLOY)
    p = (0, 0, -4.946)
    for c, mat, stations in [
        (NIGHT, ENAMEL, [(-1.423, .687), (-1.38, 1.055), (-1.119, 1.494), (-.97, 1.522)]),
        (CREAM, ENAMEL, [(-1.123, 1.492), (-1.073, 1.568), (-.886, 1.689), (-.54, 1.786)]),
        (JADE, ENAMEL, [(-.589, 1.786), (-.465, 1.808), (-.297, 1.767), (-.076, 1.618), (.005, 1.56)]),
        (CREAM, ENAMEL, [(1.033, 1.424), (1.135, 1.566), (1.245, 1.57), (1.38, 1.294),
                          (1.48, .962), (1.533, .442)]),
        (PETROL, ENAMEL, [(1.391, 1.269), (1.523, 1.01), (1.583, .612)]),
    ]:
        turn(p, stations, c, mat, 40, c != JADE, (1., .934))
    # A hollow tub with an inset wood lining, beneath the console.
    turn(p, [(-.548, 1.54), (-.523, 1.576)], CEDAR, WOOD, 24, True, (1., .94))
    turn(p, [(.005, 1.553), (-.034, 1.513), (-.446, 1.518), (-.54, 1.526)],
         OXIDE, WOOD, 28, False, (.997, .93))
    for y, r, w, c in [(-1.115, 1.5, .047, BRASS), (-.706, 1.755, .026, COPPER),
                       (-.586, 1.782, .054, BRASS), (-.461, 1.808, .021, BRIGHT),
                       (-.127, 1.655, .036, BRIGHT), (-.018, 1.585, .055, BRASS),
                       (1.067, 1.477, .059, PETROL), (1.16, 1.564, .042, BRASS),
                       (1.4, 1.25, .022, BRASS)]:
        tube([(r * cos(i * tau / 40), y, p[2] + r * .934 * sin(i * tau / 40)) for i in range(41)],
             w, c, ALLOY if c != PETROL else ENAMEL, 7, closed=True)
    chair((0, -.067, -5.238), pi, "9c512e")
    with place((0, .109, -5.779), pitch(.18)):
        rounded((0, -.367, 0), (1.044, .543, .317), GASKET, ENAMEL, .107, .027)
        rounded(O, (1.212, .243, .428), CEDAR, WOOD, .159, .043)
        for i in range(8):
            box(((i - 3.5) * .109, .12, .011), (.078, .013, .103),
                MINT if i % 3 else HONEY, LIGHT, .005)
    for s in SIDES:
        with place((s * .167, .182, -5.523), pitch(.45)):
            cyl(O, (0, .148, 0), .024, GASKET, ALLOY, 8)
            cyl((0, .116, 0), (0, .163, 0), .037, BRASS, ALLOY, 8)
        with place((s * 1.179, -.054, -4.96)):
            rounded(O, (.407, .194, 1.16), CEDAR, WOOD, .143, .056)
            for j in range(4):
                box((0, .107, j * .186 - .379), (.266, .024, .094),
                    PETROL if j % 2 else MINT, ENAMEL if j % 2 else LIGHT, .006)
        with place((s * .847, .008, -5.393), yaw(s * -.811)):
            box(O, (.359, .284, .196), PETROL, ENAMEL, .051)
            box((0, .011, -.093), (.289, .174, .054), BRASS, ALLOY, .026)
            box((0, .011, -.123), (.231, .12, .017), NIGHT, ENAMEL, .006)
            for j in range(3):
                box((.059 * (j - 1), 0, -.135), (.036, .051 + j * .015, .014), MINT, LIGHT, .004)
        for a in [.631, 1.611, 2.302, 2.725]:
            tube([cab(s * a / tau, j / 9) for j in range(10)], .044, BRASS, ALLOY, 6)
        # Cream fenders with tapered speed lines hugging the bow.
        with place((s * 1.4, -.706, -5.479), yaw(s * -.33)):
            ell(O, (.34, .325, .896), CREAM, ENAMEL, 16, 7)
            for j in range(3):
                y = -.114 * j
                tube([(s * .306, y, -.26), (s * .355, y, .057),
                      (s * .212, y, .674 - j * .097)], [.047, .044, .014], BRASS, ALLOY, 6)
        for k in range(3):
            r = 1.805 - .036 * k
            tube([(s * r * sin(a), -.51 + k * .084, -4.946 - r * .935 * cos(a))
                  for a in [.12, .237, .361, .47, .63, .781, .907]],
                 [.024, .026, .028, .029, .027, .024, .006], BRIGHT, ALLOY, 6)
        with place((s * 1.035, -.774, -6.271), yaw(-s * .637)):
            cyl((0, 0, .057), (0, 0, -.091), .193, NIGHT, ENAMEL, 16)
            ring((0, 0, -.091), .159, .034)
            ell((0, 0, -.102), (.128, .128, .061), MILK, LIGHT, 12, 6)
    # Headlamp surrounded by a fluted brass barrel, on the centreline.
    with place((0, -.516, -6.623), pitch(-pi / 2)):
        turn(O, [(-.173, .348), (-.023, .386), (.058, .37), (.117, .334)],
             PETROL, ENAMEL, 26)
        for y, r, c in [(.047, .374, BRASS), (.125, .331, BRIGHT), (.15, .238, OXIDE)]:
            hoop((0, y, 0), r, .029, c, ALLOY, 24)
        ell((0, .121, 0), (.269, .106, .269), MILK, LIGHT, 24, 7)
    # A brow lamp in a pressed housing over the upper visor.
    with place((0, 1.382, -6.168), pitch(.106)):
        box(O, (.98, .322, .383), PETROL, ENAMEL, .12)
        box((0, .022, -.168), (.853, .214, .096), BRASS, ALLOY, .067)
        box((0, .022, -.211), (.746, .142, .063), HONEY, LIGHT, .042)
        for x in [-.24, 0, .24]:
            box((x, .022, -.246), (.037, .152, .018), OXIDE, ALLOY, .004)
    turn(p, [(1.56, .466), (1.641, .422), (1.697, .307)], BRASS, ALLOY, 18)
    ell((0, 1.675, -4.946), (.257, .132, .257), MINT, LIGHT, 16, 6)


def drive():
    # Stepped service hood and the central fin. A pair of rotating inductors
    # ride on bearings outboard of the shell instead of clipping its sides.
    rounded((0, -.135, 4.385), (2.81, 1.653, 2.507), PETROL, ENAMEL, .558, .273)
    rounded((0, .776, 4.066), (2.971, .509, 1.934), JADE, ENAMEL, .458, .221)
    rounded((0, 1.037, 4.055), (2.963, .196, 1.928), BRASS, ALLOY, .526, .077)
    rounded((0, 1.184, 3.982), (2.775, .235, 1.807), CREAM, ENAMEL, .49, .1)
    for i in range(5):
        with place((0, 1.307, 3.489 + i * .257), pitch(.256)):
            box(O, (1.399 - .068 * i, .112, .189), PETROL, ENAMEL, .042)
            box((0, 0, .092), (1.264 - .068 * i, .047, .022), BRASS, ALLOY, .006)
    # Tall arch, slotted tail, route lamps and wing badge facing the wake.
    for i in range(7):
        box((0, .632 - i * .111, 5.54), (1.678, .055, .245), NIGHT, ENAMEL, .022)
        box((0, .629 - i * .111, 5.67), (1.59, .032, .028), BRASS, ALLOY, .008)
    ring((0, .241, 5.684), .432, .062, PETROL, ENAMEL)
    rosette((0, .241, 5.71), .338, True)
    box((0, -.625, 5.64), (1.911, .146, .261), CREAM, ENAMEL, .043)
    for s in SIDES:
        for i in range(3):
            ell((s * (.432 + i * .192), -.62, 5.789), (.068, .049, .032),
                "ff4a22" if i else MILK, LIGHT, 8, 4)
        beam((s * .736, -.633, 3.823), (s * 2.573, -.211, 4.53), .713, .437, CREAM, ENAMEL, .09)
        tube([(s * .718, 1.257, 3.716), (s * 1.408, 1.173, 3.916),
              (s * 2.253, .793, 4.163), (s * 2.565, .096, 4.766)], .091, BRASS, ALLOY)
        with place((s * 2.565, -.191, 4.242), pitch(pi / 2)):
            # Recessed intake and annular side light.
            turn(O, [(-1.001, .369), (-.894, .472), (-.596, .589),
                     (-.392, .629), (.319, .62), (.578, .504)], CREAM, ENAMEL, 20)
            turn(O, [(-1.024, .355), (-.99, .391)], NIGHT, ENAMEL, 16)
            hoop((0, -1.021, 0), .354, .036, BRASS, ALLOY, 18)
            hoop((0, -1.029, 0), .218, .018, MINT, LIGHT, 18)
            for j in range(7):
                with place(O, yaw(j * tau / 7)):
                    box((0, -1.046, .105), (.024, .056, .191), COPPER, ALLOY, .009)
            ell((0, -1.063, 0), (.091, .086, .091), BRASS, ALLOY, 10, 4)
            turn(O, [(.3, .617), (.41, .666), (.556, .649), (.68, .585),
                     (1.298, .511), (1.741, .624), (1.849, .553)], PETROL, ENAMEL, 24)
            for y, r, w, c in [(-.57, .593, .031, BRASS), (-.409, .625, .022, JADE),
                               (.314, .637, .051, BRASS), (.546, .649, .033, COPPER),
                               (.661, .588, .047, BRIGHT), (1.361, .541, .043, BRASS),
                               (1.697, .612, .056, BRIGHT), (1.796, .612, .031, COPPER)]:
                hoop((0, y, 0), r, w, c, ALLOY, 24)
            for k in range(10):
                with place(O, yaw(tau * k / 10)):
                    box((0, -.046, .629), (.117, .486, .021), PETROL, ENAMEL, .006)
            for k in range(4):
                hoop((0, .793 + .131 * k, 0), .594 - .022 * k, .024, MINT, LIGHT, 24)
            turn(O, [(1.844, .561), (1.9, .543), (1.981, .483)], BLACK, ENAMEL, 22)
            hoop((0, 1.978, 0), .481, .038, MINT, LIGHT, 24)
            hoop((0, 1.982, 0), .351, .051, OXIDE, ALLOY, 24)
            ell((0, 1.99, 0), (.277, .097, .277), MINT, LIGHT, 16, 6)


def coil():
    # Free annular bearing at z=5.289. Each vane has a swept enamel shoe,
    # a mirror brass lip and a single sealed, luminous slot.
    ring(O, .731, .066, COPPER, ALLOY, 32)
    ring((0, 0, -.053), .773, .025, MINT, LIGHT, 32)
    ring((0, 0, .055), .778, .019, BRIGHT, ALLOY, 32)
    for k in range(5):
        with place(O, roll(tau * k / 5)):
            def swept(u, v):
                angle = -.303 + u * .687 + v * .303
                radius = .757 + v * .323
                return (radius * cos(angle), radius * sin(angle), -.195 + .341 * u + .052 * v)
            skin(ENAMEL, JADE, swept, lambda p: Z, 7, 2)
            skin(ENAMEL, PETROL, lambda u, v: madd(swept(u, v), Z, -.027), lambda p: scale(Z, -1), 7, 2)
            for v in [0, 1]:
                tube([swept(j / 9, v) for j in range(10)], .039, BRASS, ALLOY, 5)
            for u in [0, 1]:
                tube([swept(u, j / 3) for j in range(4)], .037, BRIGHT, ALLOY, 5)
            tube([madd(swept(j / 9, .714), Z, .017) for j in range(1, 9)], .031, MINT, GLOW, 5)


def mast():
    # A floating marker, viewed against a star field on both sides.
    turn(O, [(-6.39, .069), (-4.76, .263), (-2.09, .318), (-1.53, .684),
             (-1.28, .389)], PETROL, ENAMEL, 10)
    turn(O, [(-1.53, .464), (-1.32, .683), (-1.246, .648),
             (-1.123, .358)], BRASS, ALLOY, 10)
    for s in SIDES:
        with place(O, roll(s * pi * .094)):
            tube([(0, -4.118, 0), (0, -1.512, 0), (0, -1.004, 0)],
                 [.044, .139, .088], BRASS, ALLOY, 6)
    ring(O, 1.243, .123, BRASS, ALLOY)
    ring(O, 1.017, .057, MINT, LENS)
    ell(O, (.389, .821, .389), MILK, LIGHT, 10, 6)
    for k in range(3):
        y = -2.319 - k * .364
        hoop((0, y, 0), .38, .063, HONEY, LIGHT, 12)
    turn(O, [(1.057, .105), (1.374, .277), (3.61, .083)], BRASS, ALLOY, 8)
    ell((0, 2.011, 0), (.221, .53, .221), MINT, LIGHT, 9, 4)


def glass():
    skin(ENAMEL, PETROL, cab, lambda p: (p[0], 0, p[2] + 4.946), 40, 9)
    for s in SIDES:
        for z in BAYS:
            skin(ENAMEL, PETROL, lambda u, v: pane(s, z - .8 + 1.6 * u, v),
                 lambda p: scale(X, s), 2, 10)


def body():
    saloon()
    frames()
    bow()
    drive()


def check_coils(fixed, moving):
    """Test the entire rotation and axial stroke, including the moving vane tips."""
    vertices, triangles = moving
    low = 5.258 + vertices[:, 2].min()
    high = 5.336 + vertices[:, 2].max()
    inner = min(np.linalg.norm(q[:, :2], axis=1).min() for q in samples(vertices, triangles, .005))
    outer = np.linalg.norm(vertices[:, :2], axis=1).max()
    vertices, triangles = fixed
    z = vertices[triangles, 2]
    guard = triangles[(z.max(axis=1) >= low - .005) & (z.min(axis=1) <= high + .005)]
    margin = np.inf
    for q in samples(vertices, guard, .006):
        q = q[(q[:, 2] >= low - .005) & (q[:, 2] <= high + .005)]
        if len(q):
            r = np.hypot(np.abs(q[:, 0]) - 2.565, q[:, 1] + .191)
            margin = min(margin, np.maximum(inner - r, r - outer).min())
    if not np.isfinite(margin) or margin < .018:
        raise ValueError("Check both coil clearances and supports")
    print(f"Coil sweep radial margin: {1000 * margin:.1f} mm")


if __name__ == "__main__":
    output = Path(sys.argv[1])
    hull = bake(output, "tram_body", body)
    bake(output, "tram_glass", glass)
    rotor = bake(output, "tram_coil", coil)
    bake(output, "tram_mast", mast)
    check_coils(hull, rotor)
