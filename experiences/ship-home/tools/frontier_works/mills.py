# SPDX-License-Identifier: GPL-3.0-or-later
"""The wool carders, weavers and bakery drive three different sail plans."""
from math import cos, pi, sin, tau

import kit as k
from fittings import band, lamp, landing, window


def mill():
    landing(lamp.PETROL, True)
    with k.place((0, 0, -.14)):
        with k.level(k.CORE):
            k.turn(k.O, [(.14, .922, .63), (.336, .911), (1.602, .576), (1.967, .575)],
                   lamp.SHELL, k.PLAIN, 14)
            k.turn(k.O, [(1.646, .657), (1.68, .85), (1.786, .795),
                         (2.236, .494), (2.432, .231), (2.491, .059)],
                   "257577", k.ENAMEL, 14)
            k.cyl((0, 1.91, .444), (0, 1.91, 1.062), .127, k.OAK, k.WOOD, 9)
        with k.level(k.MIDDLE):
            for y, r, col in ((.231, .948, lamp.COPPER), (.382, .921, lamp.PETROL),
                              (1.262, .728, lamp.COPPER), (1.538, .66, lamp.PETROL),
                              (1.721, .859, lamp.BRASS)):
                band(y, r, col, .077)
            for i in range(10):
                with k.place(B=k.yaw(i*tau/10)):
                    k.beam((0, .257, .929), (0, 1.655, .57), .076, .064, k.OAK, k.WOOD, 0)
                    with k.place((0, 1.691, 0)):
                        k.tube([(0, 0, .852), (0, .516, .531), (0, .747, .238)],
                               .024, lamp.BRASS, k.ALLOY, 5)
                    if i%2:
                        with k.place((0, .778, .781), k.pitch(-.241)):
                            window(k.O, .178)
            k.turn((0, 2.391, 0), [(0, .12), (.163, .102), (.296, .023)],
                   lamp.BRASS, k.ALLOY, 10)
            k.ell((0, 2.653, 0), (.072, .087, .072), lamp.HONEY, k.LIGHT, 9, 5)
            for z in (.779, .933):
                k.cyl((0, 1.91, z), (0, 1.91, z+.05), .161, lamp.BRASS, k.ALLOY, 12)
        with k.level(k.NEAR):
            for j in range(16):
                with k.place(B=k.yaw(tau*j/16)):
                    k.plank((0, 1.386, .65), (.124, .159, .05), lamp.PETROL, k.ENAMEL)
                    lamp.bolt((0, 1.39, .68), k.Z, .039)
            for i in range(14):
                with k.place(B=k.yaw(tau*(i+.5)/14)):
                    k.plank((0, 1.681, .844), (.089, .177, .035), lamp.COPPER, k.ALLOY, .01)
                    lamp.bolt((0, 1.701, .867), k.Z, .021, lamp.HONEY)


def sail_point(t, u, trade):
    # The foot of the cloth pulls toward the shaft. It bellies forward
    # between its spars and sweeps aft at the scalloped outer edge.
    width = {"loom": .492, "range": .433, "homes": .385}[trade]
    chord = (.19 + .81*t**.63)*width
    return (.025 + u*chord, .322 + 1.245*t - u*t*.151 - .052*t*sin(pi*u),
            .016 + (.111 + .039*sin(pi*t))*u + .057*sin(pi*u)*sin(pi*t))


def cloth(trade):
    wool = trade == "range"
    flour = trade == "homes"
    pattern = {"loom":  ("f0aa41", "bd3932", "d54932", "dd6031", "ffde88", "267878", "f7be51"),
               "range": ("246c6a", "e6dcb4", "fff4ce", "fff4ce", "f0d79a", "247574", "fef8d4"),
               "homes": ("ba5430", "f9cd71", "f7b65b", "de8036", "b84931", "ffedbf", "c15238")}[trade]

    def point(t, u):
        return sail_point(t, u, trade)

    with k.level(k.CORE):
        k.cyl((0, .092, 0), (0, 1.59, 0), .033, k.OAK, k.WOOD, 6)
        # The baker leaves the inner lattice bare to spill wind.
        for i, pigment in enumerate(pattern):
            if flour and i < 2:
                continue
            for j in range(3):
                a, b, u, v = i/7, (i+1)/7, j/3, (j+1)/3
                normal = k.norm((-.22-.22*cos(pi*(u+v)*.5), -.04*cos(pi*a), 1))
                k.quad(point(a, u), point(a, v), point(b, v), point(b, u), normal, pigment, k.CANVAS)
        k.cyl((0, 1.561, 0), point(1., 1.), .023, lamp.BRASS, k.ALLOY, 5)
        k.tube([point(j/5, 1.) for j in range(6)], .02 if flour else .015, k.OAK, k.WOOD, 5)
        if flour:
            for i in range(3):
                k.cyl(point(i/7, 0), point(i/7, 1), .018, k.OAK, k.WOOD, 5)
    with k.level(k.MIDDLE):
        for t in (.0, .2857, .715):
            k.cyl((0, .317+1.245*t, .006), point(t, 1), .016, k.HEMP, k.WOOD, 5)
        k.tube([(0, .193, 0), point(.0, 1.), point(.25, 1.)], .012, lamp.COPPER, k.ALLOY, 5)
        if wool:
            # Tied fleece fringe, clear of the next leading spar.
            for i in range(6):
                with k.level(k.NEAR), k.place(point(.51+.084*i, 1.)):
                    k.tube([k.O, (.065, -.037, .014), (.091, -.089, .01)],
                           [.016, .023, .029], k.IVORY, k.CANVAS, 5)
        elif not flour:
            # Embroidered double lozenge on the broad madder panel.
            for u in (.31, .72):
                with k.place(point(.453, u), k.yaw(-.38)):
                    with k.place((0, 0, .012), k.roll(pi/4)):
                        k.plank(k.O, (.102, .102, .014), k.IVORY, k.CANVAS, 0)
    with k.level(k.NEAR):
        for t in (.256, .766, 1.51):
            k.cyl((0, t, 0), (0, t+.061, 0), .045, lamp.BRASS, k.ALLOY, 8)
        for i in range(4):
            k.cyl((0, .33+i*.316, .031), point(i/4, .143), .009, k.HEMP, k.WOOD, 5)


def sails(trade):
    count = {"loom": 4, "range": 6, "homes": 5}[trade]
    for j in range(count):
        with k.place(B=k.roll(tau*j/count)):
            cloth(trade)
    with k.place(B=k.pitch(pi/2)):
        with k.level(k.CORE):
            k.turn(k.O, [(-.084, .148), (.026, .236), (.091, .21), (.148, .132)],
                   lamp.PETROL, k.ENAMEL, 12)
            k.ell((0, .154, 0), (.111, .071, .111), lamp.HONEY, k.LIGHT, 10, 5)
        with k.level(k.MIDDLE):
            band(.07, .238, h=.057)
            for j in range(10):
                with k.place(B=k.yaw(tau*j/10)):
                    k.beam((0, .132, .117), (0, .093, .207), .031, .03, lamp.BRASS, k.ALLOY, 0)
