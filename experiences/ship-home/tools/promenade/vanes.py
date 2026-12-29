# SPDX-License-Identifier: GPL-3.0-or-later
"""A local trade cast in brass, balanced above the common pawl and flag."""
from math import pi

from kit import (ALLOY, CORE, ENAMEL, GOLD, LIGHT, MIDDLE, O, SIDES, Z, cyl, ell, f, level, place,
                 quad, roll, tube, turn)
from pottery import BRONZE, GUILD, HONEY, NIGHT, WHITE, arc, batten, cabochon, roundel, spar


def nursery():
    for s in SIDES:
        tube([(0, -.109, 0), (.014*s, .018, 0), (.121*s, .127, 0)], .018, GOLD, ALLOY, 6)
        with place((s*.117, .084, 0), roll(-s*.783)):
            ell(O, (.076, .157, .039), GOLD, ALLOY, 8, 4)
    cabochon((0, -.021, .032), .055, HONEY, LIGHT, 7)


def fishery():
    ell((.016, .038, 0), (.195, .119, .049), GOLD, ALLOY, 10, 5)
    for s in SIDES:
        with place((-.173, .035, 0), roll(s*.93)):
            ell((-.051, 0, 0), (.121, .05, .025), HONEY, ALLOY, 7, 4)
    cabochon((.118, .061, .047), .027, NIGHT, ENAMEL, 7)


def loom():
    for s in SIDES:
        tube([(-.246, 0, 0), (-.127, .091*s, 0), (.124, .091*s, 0),
              (.243, 0, 0)], .025, GOLD, ALLOY, 6)
    cyl((-.201, 0, 0), (.203, 0, 0), .022, BRONZE, ALLOY, 6)
    with f.hanging(GUILD):
        cyl((-.104, 0, 0), (.108, 0, 0), .064, WHITE, ENAMEL, 8)
    tube([(-.068, .033, .051), (-.114, .156, .037), (.047, .196, .028)],
         .014, HONEY, LIGHT, 5)


def mine():
    for s in SIDES:
        with place(B=roll(s*.772)):
            batten((0, .007, s*.018), (.041, .427, .044), GOLD, ALLOY)
            tube([(-.161, .106, s*.019), (-.086, .152, s*.019), (.076, .169, s*.019),
                  (.162, .132, s*.019)], [.011, .042, .039, .019], HONEY, ALLOY, 6)


def coolant():
    for j in range(6):
        with place(B=roll(j*pi/3)):
            cyl((0, .01, 0), (0, .223, 0), .021, GOLD, ALLOY, 6)
            for s in SIDES:
                cyl((0, .107, 0), (s*.067, .173, 0), .015, "90e9fa", LIGHT, 5)
    cabochon((0, 0, .022), .062, "86dbed", LIGHT, 6)


def exchange():
    batten((0, .136, 0), (.496, .034, .028), GOLD, ALLOY)
    for sign in SIDES:
        x = sign*.196
        for s in SIDES:
            spar((x, .141, 0), (x+s*.091, -.03, 0), .013, BRONZE, ALLOY)
        turn((x, -.074, 0), [(0, .04), (.051, .107), (.063, .105)], GOLD, ALLOY, 8)
    cabochon((0, .166, .017), .053, HONEY, LIGHT, 7)


def homes():
    for s in SIDES:
        with place(B=roll(s*.7)):
            cyl((0, -.192, 0), (0, .166, 0), .018, GOLD, ALLOY, 6)
            if s > 0:
                ell((0, .168, 0), (.071, .098, .038), HONEY, ALLOY, 8, 4)
            else:
                for i in range(-1, 2):
                    spar((0, .097, 0), (i*.057, .139, 0), .021, GOLD, ALLOY)
                    batten((i*.057, .198, 0), (.026, .126, .035), GOLD, ALLOY)


def glass():
    with place(B=roll(-.71)):
        cyl((0, -.238, 0), (0, .16, 0), .023, GOLD, ALLOY, 8)
        turn((0, .06, 0), [(0, .023), (.064, .051), (.118, .103), (.189, .092),
             (.243, .033)], "7cfce5", LIGHT, 9)
    tube(arc((0, 0, 0), .167, .167, 11, .947, 2*pi), .016, GOLD, ALLOY, 6)


def range_():
    for s in SIDES:
        tube([(.053*s, .081, 0), (.123*s, .168, 0), (.218*s, .122, 0),
              (.236*s, .051, 0), (.162*s, -.013, 0), (.147*s, .048, 0)],
             [.048, .045, .04, .036, .022, .013], GOLD, ALLOY, 7)
    turn(O, [(-.117, .04), (.041, .107), (.113, .098)], HONEY, ALLOY, 8)


def research():
    ell((0, .048, 0), (.122, .126, .122), HONEY, LIGHT, 9, 5)
    with place((0, .042, 0), roll(.437)):
        tube(arc(O, .277, .066, 21, 0., 2*pi), .022, GOLD, ALLOY, 5)
        cabochon((-.241, .017, .032), .044, BRONZE, n=7)


def council():
    roundel(O, .177, .023, GOLD, 14)
    for j in range(4):
        with place(B=roll(pi*.5*j)):
            quad((0, 0, 0), (-.046, .071, 0), (0, .244, 0), (.046, .071, 0), Z, HONEY, ALLOY)
    cabochon((0, 0, .021), .04, HONEY, LIGHT, 7)


def lodge():
    for s in SIDES:
        tube([(0, -.089, 0), (.07*s, .003, 0), (.207*s, .074, 0), (.258*s, .217, 0)],
             [.037, .039, .032, .009], HONEY, ALLOY, 6)
        for j in [0, 1]:
            tube([((.079+j*.077)*s, .057*j, 0), ((.068+j*.083)*s, .148+.033*j, 0)],
                 [.021, .009], GOLD, ALLOY, 6)


GLYPHS = {"range": range_, "mine": mine, "lodge": lodge, "glass": glass, "homes": homes,
          "exchange": exchange, "coolant": coolant, "research": research, "loom": loom,
          "council": council, "nursery": nursery, "fishery": fishery}


def vane(job):
    with level(CORE):
        cyl((0, -.065, 0), (0, .423, 0), .034, NIGHT, ALLOY, 7)
        turn(O, [(-.063, .156), (.064, .106), (.117, .053)], GOLD, ALLOY, 8)
        batten((0, .267, 0), (.954, .039, .046), BRONZE, ALLOY)
        for s in SIDES:
            spar((.471, .267, 0), (.306, .267+s*.097, 0), .036, GOLD, ALLOY)
            with f.hanging(GUILD):
                quad((-.396, .267, 0), (-.498, .267+.112*s, 0), (-.295, .267+.112*s, 0),
                     (-.201, .267, 0), Z, WHITE, ENAMEL)
        with place((0, .484, 0)):
            GLYPHS[job]()
    with level(MIDDLE):
        for y in (.121, .277, .359):
            cyl((0, y-.021, 0), (0, y+.017, 0), .067, GOLD, ALLOY, 7)
        cabochon((.356, .266, .031), .036, HONEY, LIGHT, 7)
