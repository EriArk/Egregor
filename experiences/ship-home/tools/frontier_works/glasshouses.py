# SPDX-License-Identifier: GPL-3.0-or-later
"""The rotating orchard under glass and the fog collectors of the ice works."""
from math import cos, pi, sin, tau

import kit as k
from fittings import band, bead, lamp, landing

DOME = ((.341, .944), (.52, 1.), (1.453, 1.), (1.784, .947),
        (2.081, .789), (2.292, .537), (2.47, .204))
RADII = (1.391, .959)
JADE, AZURE = "218578", "2488ad"


def panes_conservatory():
    with k.level(k.CORE):
        k.turn(k.O, DOME, k.WATER, k.CORD, 24, False, RADII)


def conservatory():
    landing(lamp.PETROL)
    with k.level(k.CORE):
        k.turn(k.O, [(.148, .971), (.283, 1.046), (.403, 1.044), (.478, .982)],
               JADE, k.ENAMEL, 16, False, (1.391, .954))
        k.cyl((0, .136, 0), (0, .241, 0), .576, lamp.BURNISHED, k.ALLOY, 14)
        k.turn(k.O, [(2.409, .473), (2.499, .383), (2.566, .229), (2.709, .22)],
               lamp.PETROL, k.ENAMEL, 14, True, (1., .79))
        k.turn(k.O, [(2.702, .217), (3.047, .209)], lamp.HONEY, k.LIGHT, 10)
        k.turn(k.O, [(3.013, .309), (3.091, .266), (3.352, .041)], lamp.COPPER, k.ALLOY, 10)
        for i in range(12):
            a = tau*i/12
            path = [(RADII[0]*r*cos(a), y, RADII[1]*r*sin(a)) for y, r in DOME]
            # Retain both axes of the crown at the bay silhouette level.
            with k.level(k.MIDDLE if i%2 and i%3 else k.CORE):
                k.tube(path, .039, lamp.PETROL, k.ENAMEL, 5)
        for y, r in ((.477, 1.), (1.451, 1.), (2.081, .788)):
            k.turn(k.O, [(y-.043, r+.019), (y+.046, r+.024)],
                   lamp.BRASS, k.ALLOY, 24, False, RADII)
    with k.level(k.MIDDLE):
        # Engraved rose dormers set in every second arc of the glazed roof.
        for i in range(12):
            a = tau*(i+.5)/12

            def mark(u, h, r=1.008):
                return (RADII[0]*r*cos(a+u), h, RADII[1]*r*sin(a+u))

            with k.level(k.NEAR):
                k.tube([mark(-.262+.524*j/8, 1.196+.236*sin(j*pi/8)) for j in range(9)],
                       .026, lamp.BRASS, k.ALLOY, 5)
            if i%2 == 0:
                bead(mark(0, 1.406, 1.02), .064, lamp.HONEY)
            else:
                with k.level(k.NEAR), k.place(mark(0, 1.455, 1.027), k.yaw(pi/2-a)):
                    k.diamond(k.O, .128, lamp.COPPER, k.ALLOY)
        for i in range(6):
            with k.place(B=k.yaw(tau*i/6)):
                k.cyl((0, 2.63, .211), (0, 3.077, .211), .022, lamp.PETROL, k.ENAMEL, 6)
        for s in k.SIDES:
            # Feed water up the outer piers into the circular drip line.
            k.tube([(1.359*s, .179, 0), (1.508*s, .517, 0), (1.508*s, 1.372, 0),
                    (1.409*s, 1.462, 0)], .049, lamp.COPPER, k.ALLOY, 7)
            for y in (.591, 1.276):
                k.cyl((1.508*s, y, 0), (1.508*s, y+.068, 0), .076, lamp.BRASS, k.ALLOY, 8)
    with k.level(k.NEAR):
        for i in range(12):
            a = tau*i/12
            for y, r in ((.33, 1.048), (.523, 1.026), (1.437, 1.029)):
                lamp.bolt((RADII[0]*r*cos(a), y, RADII[1]*r*sin(a)), (cos(a), 0, sin(a)), .036)


def flowers(p, radius, research):
    with k.place(p):
        for j in range(8):
            with k.place(B=k.yaw(tau*j/8)), k.place(B=k.pitch(1.01 if j%2 else .656)):
                pigment = ("b466de" if j%2 else "ea70b1") if research else "e96835"
                k.orchard.frond(radius*(1.17 if j%2 else 1.), pigment)
        k.ell((0, radius*.517, 0), (radius*.327, radius*.447, radius*.327),
              lamp.MINT if research else lamp.HONEY, k.LIGHT, 8, 4)


def garden(trade):
    research = trade == "research"
    with k.level(k.CORE):
        k.turn(k.O, [(-.009, .668), (.15, .828), (.315, .827)], k.BRICK, k.POT, 14)
        k.cyl((0, .307, 0), (0, .321, 0), .776, k.DARK, k.WOOD, 14)
        if research:
            k.tube([(0, .298, 0), (-.107, .627, 0), (-.065, 1.13, 0), (0, 1.481, 0)],
                   [.106, .096, .053, .045], "3c8b5f", k.LEAF, 7)
            flowers((0, 1.469, 0), .579, True)
        else:
            # A grafted citrus with three rising leaders and low fruit.
            k.tube([(0, .25, 0), (-.085, .691, .04), (0, 1.263, 0), (0, 1.738, 0)],
                   [.143, .117, .089, .042], k.OAK, k.WOOD, 8)
            for i in range(3):
                with k.place(B=k.yaw(i*tau/3)):
                    k.tube([(0, .73, 0), (.243, .938, 0), (.438, 1.422, 0)],
                           [.073, .052, .031], k.OAK, k.WOOD, 7)
                    k.ell((.365, 1.428, 0), (.366, .368, .388), "68ad4a", k.LEAF, 9, 5, .41)
            k.ell((0, 1.661, 0), (.466, .431, .458), "a2c447", k.LEAF, 9, 6, .4)
        for i in range(18):
            with k.place((0, .314, 0), k.yaw(tau*i/18)):
                with k.place((0, 0, .336), k.pitch(.373+i%3*.273)):
                    k.orchard.frond(.566, ["297052", "93c657", "3b9945"][i%3])
    with k.level(k.MIDDLE):
        band(.26, .843)
        for i in range(9):
            with k.place(B=k.yaw(tau*i/9)):
                if research:
                    # Long-stemmed satellite blooms around the specimen.
                    h = .873+.279*sin(i*2.043)
                    k.tube([(0, .259, .36), (.077, .67, .523), (0, h, .594)],
                           .024, "36834c", k.LEAF, 6)
                    flowers((0, h, .594), .205, True)
                else:
                    y = 1.235+.258*cos(i*4.173)
                    k.cyl((0, 1.454, .373), (0, y, .653), .014, "4f8237", k.LEAF, 5)
                    k.ell((0, y, .653), (.129, .149, .129),
                          "ff9c29" if i%3 else "eb4826", k.POT, 8, 5)
                    with k.place((0, y+.097, .637), k.roll(.889)):
                        k.orchard.frond(.211, "aec347")
    with k.level(k.NEAR):
        for j in range(25):
            with k.place(B=k.yaw(j*2.382)), k.place((0, .321, .581), k.pitch(.61)):
                k.orchard.frond(k.rr(.213, .396), k.choose(["d8de62", "619538", "5fbe4a"]))


def panes_condenser():
    with k.level(k.CORE):
        for s in k.SIDES:
            k.turn((s*.664, 0, -.565), [(.501, .371), (2.131, .371)], k.WATER, k.CORD, 14, False)


def condenser():
    landing(lamp.PETROL)
    with k.level(k.CORE):
        # A sealed cold wheel turns in the open throat between the reservoirs.
        k.cyl((0, 1.36, -.657), (0, 1.36, .573), .132, lamp.IRON, k.ALLOY, 10)
        k.turn((0, 0, -.489), [(.148, .227), (.573, .133), (1.397, .154)],
               lamp.COPPER, k.ALLOY, 9)
        for s in k.SIDES:
            with k.place((s*.664, 0, -.565)):
                k.turn(k.O, [(.14, .432), (.314, .411), (.537, .393)], lamp.PETROL, k.ENAMEL, 12)
                k.turn(k.O, [(.533, .314), (1.516+.234*s, .316)], "55cfdc", k.LIGHT, 12)
                k.turn(k.O, [(2.055, .388), (2.226, .379), (2.36, .121), (2.706, .109)],
                       lamp.PETROL, k.ENAMEL, 12)
            # Hooded, elliptical, open collectors flare away from the wheel.
            with k.place((s*.675, 2.543, -.402), k.roll(-s*.406)):
                k.turn(k.O, [(-.131, .132), (.154, .198), (.319, .308), (.555, .692),
                             (.69, .804), (.758, .827)], JADE, k.ENAMEL, 16, False, (.886, .865))
                k.turn(k.O, [(.094, .113), (.292, .24), (.538, .546),
                             (.646, .702), (.749, .788)], AZURE, k.ENAMEL, 16, False, (.886, .865))
                k.turn(k.O, [(.692, .844), (.772, .849), (.778, .771)],
                       lamp.BRASS, k.ALLOY, 16, False, (.886, .865))
                k.cyl((0, .424, 0), (0, .451, 0), .36, "8ae6f2", k.LIGHT, 16)
            k.tube([(s*1.31, .18, .48), (s*1.255, .706, .476), (s*1.277, 1.876, .37),
                    (s*1.211, 2.37, .174), (s*.69, 2.587, -.399)],
                   .086, lamp.COPPER, k.ALLOY, 7)
    with k.level(k.MIDDLE):
        for s in k.SIDES:
            with k.place((s*.664, 0, -.565)):
                for y in (.349, .52, 1.224, 2.103):
                    band(y, .401, lamp.BRASS, .064, 12)
                for j in range(4):
                    with k.place(B=k.yaw(j*tau/4)):
                        k.cyl((0, .485, .367), (0, 2.171, .367), .026, lamp.COPPER, k.ALLOY, 6)
                with k.level(k.NEAR):
                    k.tube([(.339*sin(j*tau/10), .673+j*.047, .339*cos(j*tau/10))
                            for j in range(29)], .027, lamp.BRASS, k.ALLOY, 5)
            for y in (.482, .629, .776):
                k.cyl((s*1.271, y, .469), (s*1.271, y+.062, .469), .127, lamp.PETROL, k.ENAMEL, 8)
            with k.level(k.NEAR), k.place((s*.675, 2.543, -.402), k.roll(-s*.406)):
                for i in range(8):
                    with k.place(B=k.yaw(i*tau/8)):
                        k.tube([(0, .121, .167), (0, .313, .294), (0, .567, .629),
                                (0, .709, .729)], .021, lamp.BRASS, k.ALLOY, 5)
        k.tube([(-.67, 2.213, -.536), (0, 2.353, -.531), (.67, 2.213, -.536)],
               .07, lamp.COPPER, k.ALLOY, 8)


def wheel(trade):
    fishery = trade == "fishery"
    with k.place(B=k.pitch(pi/2)):
        with k.level(k.CORE):
            k.turn(k.O, [(-.289, .247), (.26, .244), (.381, .163)], lamp.COPPER, k.ALLOY, 12)
            for s in k.SIDES:
                k.hoop((0, .235*s, 0), 1.018, .058, lamp.PETROL, k.ENAMEL, 22, 5)
            for i in range(10):
                with k.place(B=k.yaw(tau*i/10)):
                    if fishery:
                        k.beam((0, 0, .111), (0, 0, 1.016), .078, .081, k.OAK, k.WOOD, 0)
                        with k.place((0, 0, .927), k.yaw(.29)):
                            k.plank(k.O, (.25, .532, .068), "298199", k.ENAMEL, 0)
                            k.plank((.091, 0, .082), (.067, .542, .179), lamp.COPPER, k.ALLOY, 0)
                    else:
                        # A scroll of wide cold vanes. Each one curls about
                        # the shaft and joins the opposing rims at the tip.
                        def vane(t, side):
                            return (.188*sin(pi*t), side*(.096+.154*t), .137+.91*t)
                        for j in range(4):
                            a, b = j/4., (j+1)/4.
                            k.quad(vane(a, -1), vane(a, 1), vane(b, 1), vane(b, -1),
                                   k.norm((1., 0., -.65*cos(pi*(a+b)*.5))),
                                   "72dede" if i%2 else AZURE, k.ENAMEL)
        with k.level(k.NEAR):
            for s in k.SIDES:
                k.hoop((0, .284*s, 0), 1.018, .022, lamp.BRASS, k.ALLOY, 24, 5)
        with k.level(k.MIDDLE):
            for i in range(10):
                with k.place(B=k.yaw(tau*i/10)):
                    k.cyl((0, -.253, 1.016), (0, .262, 1.016), .043, lamp.BRASS, k.ALLOY, 6)
                    if fishery:
                        k.ell((0, .303, .942), (.062, .089, .137),
                              k.IVORY if i%2 else "eb6631", k.POT, 8, 4)
                    else:
                        k.tube([(0, .146, .149), (.189, .181, .663), (0, .231, 1.018)],
                               .024, lamp.MINT, k.LIGHT, 5)
            k.ell((0, .388, 0), (.149, .069, .149), lamp.MINT, k.LIGHT, 10, 5)
