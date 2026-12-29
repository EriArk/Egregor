# SPDX-License-Identifier: GPL-3.0-or-later
"""Work-specific power take-offs. The three repeaters face the gallery
even with the inboard pads hidden by the moored ferry. +Z towards watch.
"""
from shop import *


def slip():
    # A stranded hawser between cheek wheels.
    with level(CORE), place((0, .841, .027), roll(pi*.5)):
        trim(O, .396, 1.769, BRONZE, ALLOY, 12, True)
        for s in SIDES:
            trim((0, s*.819, 0), .516, .171, PAINT, HULL, 12, True)
            trim((0, s*.931, 0), .391, .079, GILT, ALLOY, 12, True)
    with level(MIDDLE):
        tube([(.696-i*.014, .841+.404*sin(i*.58), .027+.404*cos(i*.58)) for i in range(101)],
             .036, EGG, RUBBER, 5)
        for s in SIDES:
            bar((s*.866, .417, .027), (.174, .401, .291), DARK)


def blower():
    with level(CORE), place((0, .861, .043), pitch(pi*.5)):
        trim(O, .604, .49, DARK, IRON, 14, True)
        hoop_band(.292, .626, .086, .094, COPPER, ALLOY, 16)
        trim((0, .298, 0), .168, .23, GILT, ALLOY, 9, True)
    with level(MIDDLE), place((0, .861, .372)):
        for i in range(8):
            with place(B=roll(i*pi*.25)):
                blade([(.0, .131, 0, .041, .048), (.057, .308, -.052, .081, .036),
                       (.21, .469, -.035, .083, .03)], EGG, ENAMEL)
        lens((0, 0, .076), .092, .057, "ff9042")
        for s in SIDES:
            tube([(s*.876, -.551, -.232), (s*.886, -.204, -.232), (s*.787, .042, -.232),
                  (s*.548, .168, -.232)], .102, COPPER, ALLOY, 7)


def derricks():
    with level(CORE):
        for s in SIDES:
            p = (s*.661, 1.183, -.044)
            q = (s*.142, .38, -.043)
            stay(q, p, .184, PAINT, HULL, .364)
            stay((s*.902, .203, -.068), p, .135, GILT)
            for c, r in ((p, .241), (q, .113)):
                cyl(add(c, (0, 0, -.156)), add(c, (0, 0, .278)), r, BRONZE, ALLOY, 10)
                lens(add(c, (0, 0, .28)), r*.63, .079, STEEL, ENAMEL, 8)
    with level(MIDDLE):
        for z in (-.159, .092, .171):
            tube([(-.867, .641, z), (-.867, 1.18, z), (-.721, 1.376, z),
                  (.721, 1.376, z), (.867, 1.18, z), (.867, .641, z)],
                 .036, EGG, RUBBER, 5)


def return_line():
    with level(CORE):
        for j in range(3):
            x = (j-1)*.605
            h = 1.327 if j == 1 else 1.073
            tube([(x-.178, .231, .005), (x-.178, h-.071, .005), (x-.12, h+.067, .005),
                  (x+.11, h+.067, .005), (x+.166, h-.08, .005), (x+.166, .208, .005)],
                 .091, COPPER, ALLOY, 8)
            trim((x-.178, .602, 0), .133, .367, PAINT, HULL, 8)
    with level(MIDDLE):
        for x in (-.603, .0, .603):
            cyl((x-.178, .617, 0), (x-.178, .617, .322), .062, GILT, ALLOY, 8)
            lens((x-.178, .617, .299), .149, .111, EGG, ENAMEL)
            with place((x-.178, .617, .419), roll(x)):
                bar((0, .041, 0), (.029, .137, .027), INK)


def transit():
    with level(CORE):
        bar((0, .768, 0), (.166, 1.174, .179), STEEL)
        with place((0, .842, .02), pitch(pi*.5)):
            hoop_band(0., .641, .078, .074, GILT, ALLOY, 16)
            hoop_band(0., .417, .046, .056, PAINT, HULL, 12)
        for p, r in [((0, .843, .1), .211), ((-.34, 1.343, .076), .117),
                     ((.373, .799, .071), .096)]:
            ell(p, (r, r, r), "ffd08f" if r>.2 else "8df6fa", GLASS, 8, 5)
    with level(MIDDLE):
        with place((0, .846, .116), roll(-.314)):
            with place(B=pitch(pi*.5)):
                hoop_band(0., .846, .019, .014, EGG, LIGHT, 18)
            stay((-.846, 0, 0), (.846, 0, 0), .043, STEEL)
            for s in SIDES:
                jewel((.846*s, 0, 0), .094, .292, EGG, 4, STRIPE)


def heliograph():
    with level(CORE):
        for j in range(-1, 2):
            with place((j*.621, .851, 0), yaw(j*.377)):
                with place(B=pitch(-.286)):
                    box(O, (.558, .946, .217), GILT, ALLOY, .043)
                    bar((0, 0, .127), (.506, .89, .067), "70c7e6", GLASS)
            stay((j*.621, .243, -.145), (j*.621, 1.292, -.145), .077, STEEL)
    with level(MIDDLE):
        for j in range(-1, 2):
            with place((j*.621, .851, 0), yaw(j*.377)):
                with place(B=pitch(-.286)):
                    for k in range(4):
                        bar((0, -.347+.224*k, .166), (.536, .047, .029), EGG, LIGHT)


def harmonic():
    with level(CORE):
        for i in range(7):
            x = (i-3)*.278
            h = 1.137-.179*abs(i-3)
            trim((x, .413, 0), .119, .366, GILT, ALLOY, 7, True)
            jewel((x, .421+.5*h, 0), .155, h, "98e6ff" if i%2 else "c98aff", 5, GLASS)
    with level(MIDDLE):
        for i in range(7):
            x = (i-3)*.278
            stay((x, .416, .156), (x, .74, .221), .047, STEEL)
            lens((x, .741, .214), .075, .067, EGG, LIGHT, 6)


def duplex():
    with level(CORE):
        for s in SIDES:
            x = s*.514
            bar((x, .576, 0), (.127, .627, .196), DARK)
            with place((x, .912, .129), yaw(-.26*s)):
                with place(B=pitch(pi*.5)):
                    hoop_band(0., .441, .081, .104, GILT, ALLOY, 12)
                jewel(O, .28, .687, "b599ff", 6, GLASS)
    with level(MIDDLE):
        for s in SIDES:
            with place((s*.514, .912, .129), roll(s*.57)):
                ring(.364, [(-.022, .022), (.022, .022), (.022, -.022), (-.022, -.022)],
                     EGG, LIGHT, 14)
                stay((0, -.436, 0), (0, .436, 0), .043, STEEL)


def dewar():
    with level(CORE):
        for s in SIDES:
            x = .426*s
            turn((x, 0, 0), [(.254, .26), (.372, .362), (1.03, .362), (1.25, .221),
                 (1.316, .146), (1.434, .14)], PAINT, HULL, 12)
            trim((x, 1.337, 0), .187, .098, COPPER)
    with level(MIDDLE):
        for s in SIDES:
            for y in [.423, .97]:
                trim((s*.426, y, 0), .374, .073, GILT)
            bar((s*.426, .74, .361), (.169, .352, .051), EGG, STRIPE)


def nautilus():
    with level(CORE):
        bar((0, .812, 0), (.307, 1.027, .208), DARK)
        for s in SIDES:
            path = [(.471*s + s*(.422-.009*j)*cos(j*.284), .851+(.422-.009*j)*sin(j*.284),
                     .037+.003*j) for j in range(36)]
            tube(path, .084, "65cfc9", ENAMEL, 7)
            ell(path[-1], (.139, .139, .139), GILT, ALLOY, 7, 4)
    with level(MIDDLE):
        for j in range(3):
            bar((0, .612+.227*j, -.122), (1.793, .066, .128), COPPER, ALLOY)


def manifold():
    with level(CORE):
        for y in (.465, 1.243):
            cyl((-.941, y, -.038), (.941, y, -.038), .168, COPPER, ALLOY, 10)
        for j in range(4):
            x = (j-1.5)*.474
            cyl((x, .483, -.021), (x, 1.213, -.021), .143, PAINT, HULL, 8)
            lens((x, .818, .117), .179, .203, "7fc6de", GLASS, 8)
    with level(MIDDLE):
        for i in range(4):
            for y in [.557, 1.107]:
                trim(((i-1.5)*.474, y, -.021), .186, .096, GILT, ALLOY, 8)


def collector():
    with level(CORE):
        for j in range(3):
            x = (j-1)*.642
            turn((x, 0, 0), [(.201, .156), (.537, .091), (.741, .203), (.997, .283),
                 (1.087, .292), (1.097, .243), (.891, .203), (.626, .052)], PAINT, HULL, 10)
            trim((x, 1.034, 0), .298, .071, GILT)
    with level(MIDDLE):
        for x in (-.642, 0, .642):
            jewel((x, 1.127, 0), .121, .53, "95efff", 6, GLASS)
            trim((x, .495, 0), .131, .092, COPPER)


TAKE_OFFS = {
    "cinder": (slip, blower, derricks, return_line),
    "prism": (transit, heliograph, harmonic, duplex),
    "sounding": (dewar, nautilus, manifold, collector),
}


def repeater(family, work):
    light, shade_, lamp = FAMILY[family]
    with level(CORE):
        bar((0, .151, 0), (2.459, .239, 1.078), INK)
        bar((0, .254, 0), (2.332, .081, 1.141), PAINT, HULL)
        for s in SIDES:
            stay((s*1.018, .169, -.296), (s*1.089, 1.93, .037), .143, COPPER)
            stay((s*1.057, .272, .443), (s*1.08, 1.426, -.071), .094, METAL)
        box((0, 1.896, .101), (2.377, .662, .355), shade_, ENAMEL, .079)
        for j in range(3):
            x = (j-1)*.741
            with signal(PRESSURE+j):
                bar((x, 2.225, .271), (.598, .068, .061), EGG, LIGHT)
            with signal(PORT+j):
                if j == 0:
                    lens((x, 1.903, .28), .223, .128, LIGHTS[j])
                elif j == 1:
                    with place((x, 1.901, .31), roll(pi*.25)):
                        bar(O, (.413, .413, .067), GILT, ALLOY)
                        bar((0, 0, .071), (.331, .331, .094), LIGHTS[j], LIGHT)
                else:
                    for s in SIDES:
                        bar((x+s*.124, 1.905, .343), (.164, .407, .176), LIGHTS[j], LIGHT)
    with level(MIDDLE):
        for s in SIDES:
            bar((0, 1.903+s*.312, .253), (2.323, .039, .118), GILT, ALLOY)
            bar((s*.384, 1.907, .297), (.039, .555, .054), GILT, ALLOY)
            bar((s*1.092, 1.894, .171), (.081, .613, .232), EGG, STRIPE)
        bar((0, 2.232, -.036), (2.413, .072, .573), PAINT, HULL)
    with level(NEAR):
        for x in (-1.061, 1.061):
            for j in range(4):
                screw((x, 1.642+j*.149, .291), Z, .024)
            screw((x, .288, .447), Y, .049)
        for j in range(8):
            bar(((j-3.5)*.189, .154, .557), (.106, .057, .063), light, ENAMEL)
    work()
