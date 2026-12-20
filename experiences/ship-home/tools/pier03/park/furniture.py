# SPDX-License-Identifier: GPL-3.0-or-later
"""Cast garden furniture and acorn luminaires, built in metres at grade."""
from math import cos, pi, sin, tau

from forge import (
    ALLOY, ENAMEL, LIGHT, WOOD, O, X, Y, Z, add, basis, beam, box, cyl, ell,
    hoop, mix, pitch, place, scale, shade, tube, turn, yaw,
)
from quay import BRASS, BRONZE, GOLD, IVORY, JADE, PAINT, cap, mark_leaf, rivet

INK = "23494a"
SAGE = "4f917a"
OAK = "89442c"
HONEY = "c78449"


def arc(center, rx, ry, start, end, count):
    """Elliptical section in the local XY plane."""
    return [
        add(center, (rx * cos(a), ry * sin(a), 0.0))
        for a in [start + (end - start) * i / count for i in range(count + 1)]
    ]


def crest(p, k, color=GOLD, material=ALLOY):
    """Three lobes of the pier's orchard emblem, modelled also on the iron brackets."""
    for i in (-1, 0, 1):
        mark_leaf(p, k * (.73 if i else 1.0), k * .26, i * .96, color, material)


def bench(detail):
    fine = detail == 2
    rim = .011 if fine else 0.0
    # Four comfortably rounded planks, with matching screw heads on both ends.
    if detail:
        for j, c in enumerate(("a65d39", "bf7746", "b87340", "cb824e")):
            z = .28 - .061 - j * .132
            box((0, .403, z), (1.66, .054, .122), c, WOOD, rim)
            if fine:
                for x in (-.678, .678):
                    cap((x, .4305, z), .011, BRASS, 6)
    else:
        box((0, .397, .02), (1.66, .066, .52), "ba7544", WOOD, 0)
    # The back leans outward. Its silhouette rises into an arched brass crest.
    with place((0, .413, -.207), pitch(-.137)):
        if detail:
            for y, width, c in ((.136, .119, "ad6037"), (.293, .144, HONEY)):
                box((0, y, 0), (1.63, width, .045), c, WOOD, rim)
                if fine:
                    for x in (-.723, .723):
                        rivet((x, y, .023), Z, .014, GOLD)
            box((0, .41, 0), (1.647, .061, .057), JADE, ENAMEL, rim)
            # A rising scroll between the end pieces, independent of the wood.
            for sign in (-1, 1):
                points = [
                    (sign * x, y, 0) for x, y in
                    [(0, .529), (.104, .512), (.18, .46), (.262, .427),
                     (.378, .412), (.499, .429), (.641, .496), (.737, .481)]
                ]
                tube(points, .017, BRASS, ALLOY, 6 if fine else 4)
            if fine:
                with place((0, .401, .001), basis(Z)):
                    turn(O, [(-.038, .092), (-.025, .102), (.025, .102), (.04, .092)], JADE, ENAMEL, 18)
                    hoop((0, .04, 0), .092, .008, GOLD, ALLOY, 18, 4)
                crest((0, .348, .044), .125)
                for side in (-1, 1):
                    with place((side * .433, .289, .027)):
                        for i in range(5):
                            mark_leaf((side * i * .053, 0, 0), .068, .021, -side * 1.08, BRASS)
                    with place((side * .723, .468, 0)):
                        turn(O, [(-.034, .041), (.033, .038), (.055, .018)], GOLD, ALLOY, 8)
        else:
            box((0, .252, 0), (1.63, .377, .055), HONEY, WOOD, 0)
        for side in (-1, 1):
            box((side * .723, .197, -.021), (.057, .541, .066), INK, ENAMEL, rim)
    box((0, .306, -.011), (1.406, .073, .069), OAK, WOOD, rim)
    for sign in (-1, 1):
        x = sign * .728
        box((x, .348, 0), (.076, .074, .53), JADE, ENAMEL, rim)
        for end in (-1, 1):
            foot = (x, -.183, end * .209)
            tip = (x, .342, end * .117)
            if not detail:
                beam(foot, tip, .069, .079, INK, ENAMEL, 0)
                continue
            tube([foot, (x, .05, end * .209), (x, .188, end * .131), tip],
                 [.033, .041, .028, .049], INK, ENAMEL, 8 if fine else 5)
            if fine:
                turn((x, 0, end * .209),
                     [(-.011, .055), (.021, .055), (.031, .049), (.046, .039)], JADE, ENAMEL, 8)
                turn((x, 0, end * .209), [(.021, .057), (.034, .057)], BRASS, ALLOY, 8, False)
        if detail:
            # Side plates, a front scroll with a button, and a steam-bent handhold.
            with place((x, 0, 0), yaw(-pi / 2)):
                spiral = arc((.147, .523, 0), .061, .064, -1.47 * pi, .25 * pi, 14 if fine else 6)
                tube([(-.24, .627, 0), (-.07, .622, 0), (.084, .599, 0), *spiral[::-1]],
                     .022, JADE, ENAMEL, 6 if fine else 4)
                tube([(.112, .347, 0), (.153, .457, 0), (.197, .481, 0)], .021, INK, ENAMEL, 6)
                if fine:
                    tube(arc((0, .249, 0), .118, .101, 0, tau, 16),
                         .014, BRASS, ALLOY, 5, closed=True)
                    ell(spiral[0], (.031, .031, .03), GOLD, ALLOY, 7, 4)
                    mark_leaf((0, .169, .013), .151, .076, 0, GOLD)
                    beam((-.223, .64, 0), (.062, .616, 0), .039, .061, HONEY, WOOD, .011)


def acorn(p, detail):
    """A pane of amber opal framed by six bronze ribs and enamelled caps."""
    n = (6, 8, 12)[detail]
    with place(p):
        if detail:
            turn(O, [(-.143, .056, .71), (-.094, .107, .96), (-.015, .137, 1.),
                     (.096, .144, 1.), (.139, .116, .83)], "ffce78", LIGHT, n, False)
            turn(O, [(-.187, .021), (-.151, .056), (-.123, .097), (-.103, .113)],
                 INK, ENAMEL, n)
            turn(O, [(.103, .145), (.119, .179), (.14, .179), (.158, .128),
                     (.208, .069), (.243, .044)], PAINT, ENAMEL, n)
            for i in range(6):
                with place(O, yaw(i * tau / 6)):
                    tube([(0, -.111, .108), (0, -.016, .139), (0, .124, .146)],
                         .007, BRONZE, ALLOY, 4)
            if detail == 2:
                for y, r in ((-.103, .115), (.118, .178), (.145, .161)):
                    hoop((0, y, 0), r, .009, GOLD, ALLOY, 12, 4)
                turn(O, [(-.224, .012), (-.203, .03), (-.172, .022)], GOLD, ALLOY, 8)
                turn(O, [(.225, .047), (.25, .041), (.26, .02)], GOLD, ALLOY, 8)
                for i in range(6):
                    with place(O, yaw(tau * i / 6)):
                        with place((0, -.026, .14), pitch(.07)):
                            mark_leaf(O, .117, .039, 0, BRASS)
        else:
            turn(O, [(-.15, .063), (0, .144), (.129, .146)], "ffcf7b", LIGHT, n)
            turn(O, [(.12, .174), (.238, .035)], JADE, ENAMEL, n)


def lamp(detail):
    n = (6, 8, 12)[detail]
    # A rooted iron plinth, fluted shoulder and rising neck.
    if detail:
        turn(O, [(-.273, .121, .61), (-.006, .14), (.043, .14), (.072, .113), (.128, .086),
                 (.305, .077), (.359, .094), (.394, .094), (.474, .055), (.687, .047),
                 (1.834, .034), (1.922, .053), (2.058, .041), (2.203, .037)],
             INK, ENAMEL, n)
        for y, w, h in ((.05, .137, .021), (.37, .096, .033), (.532, .057, .038),
                        (1.863, .054, .045), (2.162, .053, .054)):
            turn(O, [(y, w), (y + h, w)], GOLD, ALLOY, n, False)
        if detail == 2:
            for i in range(8):
                with place(O, yaw(tau * i / 8)):
                    with place((0, .123, .092), pitch(-.048)):
                        mark_leaf(O, .209, .047, 0, BRASS)
                    with place((0, 1.885, .056), pitch(-.049)):
                        mark_leaf(O, .237, .032, 0, GOLD)
    else:
        turn(O, [(-.26, .112), (.375, .089), (.49, .045), (2.21, .035)], INK, ENAMEL, 6)
    with place(O, yaw(-pi / 2)):
        crown = arc((.265, 2.533, 0), .265, .309, pi, 0, (4, 7, 15)[detail])
        tube([(0, 2.166, 0), *crown], .032, JADE, ENAMEL, n)
        if detail:
            # A second curl cradles the stem between the crook and the lamp.
            scroll = arc((.211, 2.515, 0), .091, .093, -.13 * pi, pi, (6, 10, 17)[detail])
            tube([(0, 2.03, 0), (.038, 2.243, 0), (.091, 2.383, 0), (.116, 2.458, 0), *scroll[::-1]],
                 .015, BRASS, ALLOY, 5)
            ell(scroll[0], (.023, .023, .023), GOLD, ALLOY, 8, 4)
            if detail == 2:
                for sign in (1, -1):
                    with place((0, 0, sign * .018), yaw(0 if sign == 1 else pi)):
                        crest((0, 2.247, 0), .171, GOLD)
                tube(arc((.265, 2.533, 0), .267, .341, pi, .037 * pi, 15), .007, GOLD, ALLOY, 5)
                turn((.53, 2.514, 0), [(0, .03), (.016, .046), (.049, .035)], GOLD, ALLOY, 10)
        cyl((.53, 2.47, 0), (.53, 2.566, 0), .018, BRONZE, ALLOY, n)
    acorn((0, 2.254, .53), detail)
