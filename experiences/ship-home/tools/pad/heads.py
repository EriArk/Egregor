# SPDX-License-Identifier: GPL-3.0-or-later
"""Two interchangeable field heads per habitat and the freight relay pair.

The head origin is 1.2 m above the landing. Slots follow FrontierLog.SAMPLES.
"""
from math import cos, sin
from kit import (ALLOY, BRASS, COPPER, ENAMEL, INK, IRON, IVORY, SIDES, WHITE,
                 X, Y, Z, O, beam, box, cyl, ell, face, hoop, mix, pitch, place,
                 roll, tau, tube, turn, yaw)
from machinery import CASE, TRIM, GLASS, LENS, RUBBER, SIGNAL, band


def spindle():
    band(-.119, .093, .23, COPPER)
    band(.084, .139, .043, IVORY, ENAMEL)
    band(.123, .111, .036, INK, ENAMEL)


def lens(p, r, tilt=-.53):
    """Brass optical cell, dark isolation ring and opal reticle."""
    with place(p, pitch(tilt)):
        face((0, 0, -.106), Z, r, INK, ALLOY, 16, .147)
        face((0, 0, .034), Z, r*1.035, BRASS, ALLOY, 16, .044)
        face((0, 0, .075), Z, r*.92, RUBBER, ENAMEL, 16, .011)
        ell((0, 0, .086), (r*.80, r*.8, .047), "165875", GLASS, 16, 6)
        with place((0, 0, .102), pitch(tau*.25)):
            hoop(O, r*.676, .011, WHITE, SIGNAL, 16, 4)
        ell((0, 0, .128), (r*.36, r*.36, .025), WHITE, LENS, 12, 5)


def cell(y, h, r, colour):
    turn((0, y, 0), [(0, .75*r), (.034, r), (h-.035, r), (h, .77*r)],
         colour, GLASS, 12)
    for rise in (.004, h-.031):
        band(y+rise, r*1.042, .029, BRASS)
    band(y+h*.34, r*1.016, .042, WHITE, SIGNAL)
    ell((0, y+h, 0), (.75*r, .79*r, .75*r), WHITE, LENS, 12, 6)


def corer(soil):
    # Peat retains a split sleeve and exposed helical feed. The orchard
    # gets a wide hand wheel and a sealable ceramic sample pot.
    spindle()
    if soil:
        turn(O, [(.13, .142), (.244, .217), (.332, .213), (.368, .134)],
             IVORY, ENAMEL, 12)
        band(.259, .221, .042, WHITE, CASE)
        band(.37, .082, .17, BRASS)
        hoop((0, .538, 0), .273, .039, WHITE, CASE, 20, 6)
        for i in range(3):
            with place(O, yaw(i*tau/3)):
                cyl((0, .501, 0), (.271, .538, 0), .023, BRASS, ALLOY, 6)
        cell(.485, .145, .093, "235869")
    else:
        band(.157, .111, .333, IRON)
        tube([(.164*cos(t*.51), .16+.0079*t, .164*sin(t*.51))
              for t in range(39)], .027, BRASS, ALLOY, 5)
        for s in SIDES:
            beam((s*.124, .131, -.089), (s*.198, .491, -.07), .074, .092, WHITE, CASE)
        band(.457, .225, .075, IVORY, ENAMEL)
        cell(.529, .138, .114, "254650")


def spring():
    spindle()
    # A flow gauge on a copper loop, with mass balance float in the well.
    for s in SIDES:
        tube([(0, .162, -.006), (s*.164, .162, -.006), (s*.269, .251, -.006),
              (s*.269, .452, -.006), (s*.186, .536, -.006), (0, .536, -.006)],
             .036, COPPER, ALLOY, 7)
        box((s*.266, .348, -.006), (.097, .148, .097), IVORY, ENAMEL, .016)
    band(.203, .113, .346, WHITE, CASE)
    lens((0, .397, .046), .183, -.2)
    band(.549, .073, .071, BRASS)
    ell((0, .623, 0), (.089, .102, .089), WHITE, LENS, 10, 6)


def rake():
    spindle()
    # Five independently sleeved tines catch the reed heads.
    box((0, .206, 0), (.473, .169, .224), IVORY, ENAMEL, .039)
    box((0, .215, .112), (.337, .054, .017), WHITE, CASE, .007)
    for i in range(-2, 3):
        with place((i*.092, .256, 0), roll(-.089*i)):
            h = .484-.077*abs(i)
            band(.011, .033, h, BRASS, ALLOY, 8)
            band(.066, .042, h*.46, WHITE, TRIM, 8)
            band(h-.082, .043, .079, WHITE, LENS, 8)
            band(h-.005, .046, .029, COPPER, ALLOY, 8)


def current():
    spindle()
    # An open paddle meter with a luminous spindle and a white splash guard.
    for s in SIDES:
        beam((s*.096, .145, 0), (s*.132, .416, 0), .061, .061, IVORY, ENAMEL)
    with place((0, .416, 0), pitch(tau*.25)):
        hoop(O, .255, .029, BRASS, ALLOY, 22, 6)
        for i in range(6):
            with place(O, yaw(i*tau/6)):
                cyl(O, (.25, 0, 0), .017, COPPER, ALLOY, 5)
                with place((.191, 0, 0), yaw(.41)):
                    box(O, (.055, .173, .107), WHITE, CASE, .011)
                box((.262, 0, 0), (.035, .19, .069), WHITE, SIGNAL, .01)
        band(-.098, .079, .241, INK)
        band(.138, .061, .038, WHITE, LENS)


def prism(single):
    spindle()
    if single:
        band(.153, .078, .28, WHITE, CASE)
        lens((0, .42, .039), .252)
        for s in SIDES:
            face((s*.224, .425, .034), (s, 0, 0), .067, BRASS, ALLOY, 10, .078)
    else:
        # Triangulation head. The side windows flank a faceted tuning stone.
        box((0, .207, 0), (.504, .158, .22), INK, ENAMEL, .037)
        for s in SIDES:
            with place((.193*s, .332, .03), yaw(.208*s)):
                lens(O, .116)
        turn(O, [(.245, .044), (.323, .083), (.585, .083), (.721, .0)],
             WHITE, LENS, 6, False)
        for r in (.371, .513):
            band(r, .094, .027, BRASS, ALLOY, 6)


def vent():
    spindle()
    # Flared louvres and two heat shields on the basalt station.
    band(.14, .101, .41, IRON)
    for j in range(4):
        turn(O, [(.174+.073*j, .103), (.204+.073*j, .219-.011*j),
                 (.219+.073*j, .219-.011*j)], IVORY, ENAMEL, 14)
    for s in SIDES:
        beam((s*.226, .169, 0), (s*.219, .499, 0), .071, .139, WHITE, CASE)
        face((s*.227, .421, .067), Z, .019, BRASS, ALLOY, 8)
    cell(.457, .183, .143, "8c4528")
    hoop((0, .631, 0), .145, .017, BRASS, ALLOY, 14, 5)


def press():
    spindle()
    band(.14, .199, .089, WHITE, CASE)
    for s in SIDES:
        cyl((s*.209, .192, 0), (s*.209, .564, 0), .047, BRASS, ALLOY, 8)
        cyl((s*.209, .268, 0), (s*.209, .464, 0), .053, INK, ALLOY, 8)
    box((0, .577, 0), (.559, .128, .211), IVORY, ENAMEL, .031)
    turn(O, [(.221, .124), (.295, .091), (.357, .073)], "45536e", GLASS, 6)
    band(.342, .136, .036, BRASS)
    band(.376, .077, .138, WHITE, LENS)
    box((0, .568, .106), (.33, .037, .013), WHITE, SIGNAL, .004)
    band(.638, .071, .039, COPPER)


def vane():
    spindle()
    turn(O, [(.126, .117), (.257, .076), (.524, .042)], IVORY, ENAMEL, 10)
    for i in range(3):
        with place(O, yaw(i*tau/3)):
            cyl((0, .51, 0), (.244, .51, 0), .023, BRASS, ALLOY, 7)
            with place((.236, .51, 0), pitch(tau*.25)):
                turn(O, [(-.087, .025), (-.065, .063), (-.024, .092),
                         (0., .096)], WHITE, CASE, 10)
                band(0., .102, .021, BRASS, ALLOY, 10)
                band(.02, .081, .008, WHITE, SIGNAL, 10)
    cell(.512, .152, .083, "134554")


def probe():
    spindle()
    # Paired induction probes with a central transducer.
    for s in SIDES:
        with place((s*.121, .16, 0), roll(-.228*s)):
            band(-.055, .065, .426, IVORY, ENAMEL, 9)
            band(.35, .087, .058, WHITE, CASE, 9)
            band(.405, .067, .104, WHITE, LENS, 9)
            band(.50, .068, .052, COPPER, ALLOY, 9)
    cell(.153, .23, .1, "186d7c")


def roots():
    spindle()
    cell(.151, .356, .124, "287265")
    for i in range(4):
        with place(O, yaw(i*tau/4+tau/8)):
            tube([(.059, .139, 0), (.215, .216, 0), (.241, .414, 0),
                  (.168, .571, 0)], [.044, .05, .04, .027], BRASS, ALLOY, 8)
            cyl((.205, .214, 0), (.237, .413, 0), .058, WHITE, CASE, 8)
            ell((.165, .581, 0), (.045, .065, .045), WHITE, SIGNAL, 8, 5)


def seeds():
    spindle()
    band(.128, .116, .233, INK)
    for i in range(6):
        with place(O, yaw(tau*i/6)):
            with place((.117, .16, 0), roll(-.346)):
                band(0., .058, .229, WHITE, CASE, 8)
                band(.218, .069, .044, BRASS, ALLOY, 8)
                band(.26, .062, .075, IVORY, ENAMEL, 8)
                band(.332, .071, .017, COPPER, ALLOY, 8)
    cell(.31, .27, .121, "734530")


def canopy():
    spindle()
    # Stereo, upward-pointing optical mouths.
    band(.142, .069, .251, BRASS)
    box((0, .298, 0), (.341, .131, .165), IVORY, ENAMEL, .021)
    for s in SIDES:
        with place((s*.158, .375, .036), pitch(-1.06)):
            face((0, 0, -.244), Z, .112, WHITE, CASE, 12, .293)
            face((0, 0, -.212), Z, .121, COPPER, ALLOY, 12, .029)
            lens((0, 0, .066), .134, 0.)


def mast():
    """Fixed extension, including the braid from socket to slew bearing."""
    spindle()
    turn(O, [(.142, .13), (.195, .147), (.244, .094), (.556, .064)],
         IVORY, ENAMEL, 12)
    for j in range(3):
        band(.252+.071*j, .113-.008*j, .034, WHITE, CASE)
    for s in SIDES:
        tube([(s*.081, .119, 0), (s*.184, .177, 0), (s*.162, .436, 0),
              (s*.07, .558, 0)], .021, COPPER, ALLOY, 7)
    band(.47, .084, .073, WHITE, SIGNAL)
    band(.536, .134, .052, INK)
    band(.583, .118, .054, BRASS)


def dish():
    """West microwave horn. Tilted reflector, counterweight and focal feed."""
    band(-.037, .081, .189, IRON)
    for s in SIDES:
        # The axle sits 22 cm behind the dish, inside the stern bearing.
        beam((s*.057, .081, 0), (s*.168, .244, -.267), .066, .087, WHITE, CASE)
        face((s*.094, .244, -.267), (s, 0, 0), .067, BRASS, ALLOY, 10, .109)
        face((s*.201, .244, -.267), (s, 0, 0), .036, INK, ALLOY, 8, .009)
    with place((0, .338, -.068), pitch(1.132)):
        # One spun double wall with a rolled edge, its normal turns inward.
        turn(O, [(-.155, .121), (-.083, .205), (.04, .341), (.132, .481),
                 (.15, .479), (.062, .332), (-.061, .164), (-.066, .035)],
             IVORY, ENAMEL, 24, False)
        band(-.294, .126, .235, INK)
        band(-.276, .131, .036, BRASS)
        hoop((0, .133, 0), .477, .034, WHITE, CASE, 28, 6)
        hoop((0, .166, 0), .474, .016, WHITE, SIGNAL, 28, 5)
        hoop((0, .053, 0), .304, .014, BRASS, ALLOY, 22, 5)
        band(-.065, .142, .024, WHITE, TRIM, 16)
        for i in range(3):
            with place(O, yaw(tau*i/3)):
                cyl((.42, .12, 0), (.057, .353, 0), .013, BRASS, ALLOY, 6)
                tube([(.418, .104, 0), (.271, -.037, 0), (.114, -.178, 0)],
                     .023, COPPER, ALLOY, 5)
        band(-.062, .031, .403, BRASS, ALLOY, 8)
        band(.269, .076, .089, INK)
        ell((0, .383, 0), (.09, .099, .09), WHITE, LENS, 12, 6)


def orrery():
    """East phased loop with a suspended ceramic resonator and two horns."""
    band(-.034, .094, .203, IRON)
    band(.018, .137, .069, WHITE, CASE)
    with place((0, .367, 0)):
        with place(O, pitch(tau*.25)):
            hoop(O, .374, .04, BRASS, ALLOY, 24, 7)
            hoop(O, .324, .019, WHITE, SIGNAL, 24, 5)
        with place(O, roll(-.42)):
            hoop(O, .316, .034, IVORY, ENAMEL, 20, 6)
            hoop(O, .288, .016, WHITE, SIGNAL, 20, 5)
        band(-.373, .034, .719, COPPER, ALLOY, 8)
        turn(O, [(-.231, .048), (-.153, .115), (.03, .146), (.18, .08), (.241, 0.)],
             WHITE, LENS, 10, False)
        band(-.042, .153, .05, INK)
        band(.005, .149, .024, BRASS)
        for s in SIDES:
            box((s*.384, 0., 0), (.089, .189, .171), WHITE, CASE, .036)
            face((s*.384, 0., .075), Z, .046, BRASS, ALLOY, 10, .032)
            cyl((s*.389, .066, 0), (s*.446, .403, 0), .023, IRON, ALLOY, 7)
            ell((s*.446, .404, 0), (.045, .066, .045), WHITE, SIGNAL, 8, 5)


SURVEY = {
    "fen": (lambda: corer(False), spring),
    "reed": (rake, current),
    "orchard": (roots, lambda: corer(True)),
    "autumn": (seeds, canopy),
    "prism": (lambda: prism(True), lambda: prism(False)),
    "ember": (vent, press),
    "steppe": (vane, probe),
}
