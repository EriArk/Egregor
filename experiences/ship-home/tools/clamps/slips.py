# SPDX-License-Identifier: GPL-3.0-or-later
"""Bed rails, approach lights and the bolted chairs supporting the three glands."""
from shop import *
from rams import barrel


def rails(family):
    accent, dark, lamp = FAMILY[family]
    # Three steel ties span the deck under the keel. One line of brass
    # indicates the axis of the upper collet. The joints remain visible
    # between the sleepers, all the way down to the actual yard deck.
    with level(CORE):
        for z in (-5.29, .70, 5.16):
            box((0, -4.32, z), (11.58, .394, .638), DARK, IRON, .069)
            bar((0, -4.097, z), (10.34, .069, .116), GILT, ALLOY)
        for s in SIDES:
            box((s*5.712, -4.336, -.32), (1.333, .368, 13.84), dark, ENAMEL, .083)
            bar((s*5.712, -4.162, -.32), (1.121, .094, 13.37), METAL)
            bar((s*5.175, -4.061, -.32), (.163, .26, 13.29), PAINT, HULL)
            bar((s*6.318, -4.102, -.32), (.238, .213, 13.42), COPPER, ALLOY)
            for k in (-1, 1):
                z = -.32+k*6.53
                with place((s*5.71, -4.097, z), yaw(0 if k > 0 else pi)):
                    bar((0, .169, 0), (1.214, .449, .412), INK)
                    bar((0, .419, 0), (1.269, .074, .493), accent, ENAMEL)
                    lens((0, .177, .238), .139, .059, lamp, LIGHT, 8)
            bar((s*4.973, -3.963, -.32), (.495, .073, 13.37), INK)
            with signal(CHASE):
                for j in range(14):
                    z = 5.964-j*.959
                    for face in SIDES:
                        stay((s*4.977, -3.896, z-.17),
                             (s*4.977+face*.183, -3.896, z+.093), .082, lamp, LIGHT)
    with level(MIDDLE):
        for s in SIDES:
            for i in range(16):
                z = 5.87 - .824*i
                bar((s*5.725, -4.096, z), (.78, .056, .722), STEEL if i%2 else DARK)
                bar((s*6.317, -3.988, z), (.264, .034, .107), EGG, ENAMEL)
            for z in (-5.29, .70, 5.16):
                for i in range(4):
                    x = s*(.551 + 1.159*i)
                    bar((x, -4.103, z), (.217, .096, .491), COPPER, ALLOY)
                    for face in SIDES:
                        bar((x, -4.02, z+face*.169), (.13, .097, .087), dark, ENAMEL)
    with level(NEAR):
        for s in SIDES:
            for j in range(7):
                z = 5.032-j*1.91
                for side in SIDES:
                    screw((s*5.692+side*.367, -4.063, z), Y, .041)
                bar((s*6.316, -3.97, z), (.13, .018, .159), METAL, ALLOY)
            for k in SIDES:
                with place((s*5.71, -3.933, -.32+k*6.53), yaw(0 if k > 0 else pi)):
                    for i in range(3):
                        for side in SIDES:
                            with place((side*(.279+.123*i), 0, .217), roll(.55)):
                                bar(O, (.072, .283, .024), EGG, ENAMEL)


def foundry():
    # The cast foot flares over the sleepers. A cut-away web braces the
    # gearbox, with the upper half behind the hinges at z < .50.
    with level(CORE):
        for s in SIDES:
            x = .337*s
            blade([(x, -3.919, .004, .135, 1.319), (x, -3.51, .012, .133, 1.224),
                   (x, -2.764, .121, .128, .821), (x, -1.261, .161, .103, .431),
                   (x, -.458, .163, .108, .276)], PAINT, HULL)
        stay((0, -3.942, 1.274), (0, -.854, .072), .293, INK, IRON, .29)
        box((0, -2.817, .227), (.936, 1.376, 1.309), BRONZE, ALLOY, .107)
        cyl((0, -3.855, -.816), (0, -1.357, -.816), .274, SOOT, RUBBER, 10)
        turn((0, -1.721, -.816), [(0, .306), (.637, .297), (.821, .222),
              (.893, .101)], PAINT, HULL, 10)
    with level(MIDDLE):
        gear((0, -2.811, .951), .556, .16, 12, GILT)
        gear((0, -2.91, -.468), .467, .14, 10, GILT)
        tube([(0, -.85, -.816), (0, -.682, -.801), (0, -.553, -.658),
              (0, -.543, -.164), (0, -.371, .024)], .081, COPPER, ALLOY, 8)
        for y in (-3.57, -2.454, -1.628, -1.245):
            trim((0, y, -.816), .329, .112, GILT)
        for s in SIDES:
            with place((s*.466, -2.536, .048), yaw(s*pi*.5)):
                lens(O, .314, .078, STEEL, ENAMEL)
                lens((0, 0, .077), .161, .043, "ffa845", LIGHT, 8)
                for j in range(4):
                    with place((0, -.401-j*.108, .026), roll(.18)):
                        bar(O, (.724, .049, .074), INK)
    with level(NEAR):
        for s in SIDES:
            for j in range(6):
                screw((s*.451, -1.992+j*.172, .209), (s, 0, 0), .06)


def prism():
    # Two branches of the local light pipe converge at the trunnion.
    with level(CORE):
        for s in SIDES:
            for t in SIDES:
                point = (s*.429, -3.918, .191+t*1.187)
                head = (s*.21, -.484, .201+t*.138)
                stay(point, head, .186, PAINT, HULL)
                stay(add(point, (0, 0, -.189*t)), head, .085, GILT, ALLOY)
            stay((s*.414, -3.297, -.875), (s*.414, -3.297, 1.247), .151, METAL)
        jewel((0, -2.387, .208), .52, 2.872, "72adff", 6, GLASS)
    with level(MIDDLE):
        for s in SIDES:
            for t in SIDES:
                top = (s*.394, -.763, .189+t*.208)
                p = (s*.461, -3.066, .197+t*.941)
                tube([p, (s*.544, -2.289, .196+t*.622), top], .046, EGG, LIGHT, 5)
                stay(p, (s*.364, -1.393, .207-t*.307), .063, GILT)
                jewel((s*.448, -3.527, .184+t*.911), .161, .568, EGG, 5, STRIPE)
            with place((s*.468, -2.582, .185), yaw(s*pi*.5)):
                lens(O, .193, .087, EGG, STRIPE, 6)
        for j in range(3):
            with place((0, -2.62+j*.283, .21), yaw(.17+j*.061)):
                hoop_band(0, .563, .064, .024, GILT, ALLOY, 8)
    with level(NEAR):
        for t in SIDES:
            for j in range(3):
                p = (0, -3.489+j*.171, .189+t*.88)
                cyl(add(p, (-.42, 0, 0)), add(p, (.42, 0, 0)), .028, COPPER, ALLOY, 7)


def hydrophone():
    # Twin accumulator bells feed a lock ram through a swan-neck pipe.
    with level(CORE):
        for j, (z, h) in enumerate(((-.541, -1.687), (.821, -2.067))):
            turn((0, 0, z), [(-3.919, .386), (-3.624, .459), (h-.443, .488),
                 (h-.251, .452), (h-.097, .344), (h, .168)], PAINT, HULL, 12)
            tube([(0, h-.069, z), (0, h+.136, z), (0, h+.307, z-.132*(-1)**(j+1)),
                  (0, -1.024, .23), (0, -.408, .172)], .116, GILT, ALLOY, 8)
            for y in [-3.556, h-.454]:
                trim((0, y, z), .526, .178, COPPER, ALLOY)
        cyl((0, -3.72, .148), (0, -.51, .148), .233, INK, IRON, 10)
    with level(MIDDLE):
        for s in SIDES:
            for z, h in [(-.541, -2.341), (.821, -2.698)]:
                with place((s*.436, h, z), yaw(s*pi*.5)):
                    lens(O, .248, .143, "61c5c8", GLASS, 12)
                    lens((0, 0, .126), .128, .05, EGG, LIGHT, 10)
                    for i in range(5):
                        with place(B=roll(tau*i/5)):
                            bar((0, .263, .118), (.049, .127, .065), BRONZE, ALLOY)
            stay((s*.421, -1.926, -.514), (s*.409, -2.338, .731), .109, STEEL)
    with level(NEAR):
        for j in range(3):
            trim((0, -3.264+j*.149, -.541), .487, .063, EGG, ENAMEL)
            trim((0, -3.239+j*.107, .821), .496, .059, "8acfc7", ENAMEL)


def chair(family):
    with level(CORE):
        box((0, -3.915, 0), (1.177, .412, 2.987), INK, IRON, .107)
        box((0, -.541, .192), (.979, .416, .593), DARK, IRON, .086)
        # The thrust load takes a short path back to this cheek. It is
        # forward of the swept volume of both leaves of the toggle.
        stay((0, -.46, .336), (0, -.206, .423), .386, COPPER, ALLOY, .14)
        for z in [-1.266, 1.267]:
            bar((0, -3.688, z), (1.14, .076, .206), GILT, ALLOY)
    with level(MIDDLE):
        for s in SIDES:
            for z in [-1.269, 1.249]:
                screw((s*.443, -3.643, z), Y, .087)
    {"prism": prism, "cinder": foundry, "sounding": hydrophone}[family]()


def bed(family):
    rails(family)
    for s in SIDES:
        with place((s*5.802, 0, 0)):
            chair(family)
        with place((s*3.60, 0, .70), roll(-s*pi*.5)):
            barrel(family, 2 if s == 1 else 0)
    with place((0, 2., 0)):
        barrel(family, 1)
