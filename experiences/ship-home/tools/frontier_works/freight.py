# SPDX-License-Identifier: GPL-3.0-or-later
"""The exchange's twin-truss jib, running rope and suspended spare gear."""
from math import pi, tau

import kit as k
from fittings import band, bead, lamp, landing, window

ORANGE = "db6532"


def sheave(p, r):
    with k.place(p, k.pitch(pi/2)):
        k.turn(k.O, [(-.083, r), (-.032, r), (-.023, r*.836),
                     (.023, r*.836), (.032, r), (.083, r)], lamp.DARK, k.ALLOY, 12)
        for s in k.SIDES:
            k.cyl((0, s*.079, 0), (0, s*.101, 0), .61*r, lamp.BRASS, k.ALLOY, 10)
            lamp.bolt((0, s*.104, 0), (0, s, 0), .374*r, lamp.IRON)


def derrick():
    landing(lamp.GUN)
    with k.level(k.CORE):
        # Two splayed legs leave the pressure cabin clear all round.
        for z in (-.111, .626):
            k.beam((-1.189, .143, z), (-.546, 2.964, .24), .164, .168, ORANGE, k.ENAMEL, 0)
            k.beam((-.058, .143, z), (-.546, 2.964, .24), .118, .126, ORANGE, k.ENAMEL, 0)
        for z in (.049, .431):
            for h in (0., .289):
                k.beam((-.933, 1.566+h, z), (1.209, 2.654+h, z),
                       .111, .109, ORANGE, k.ENAMEL, 0)
            k.beam((-.86, 1.614, z), (-1.431, 1.757, z), .128, .133, lamp.BURNISHED, k.ALLOY, 0)
        k.plank((-1.197, 1.628, .241), (.627, .472, .676), lamp.PETROL, k.ENAMEL, .057)
        k.cyl((-.534, 2.342, .24), (-.534, 3.218, .24), .109, lamp.BURNISHED, k.ALLOY, 8)
        k.cyl((-.534, 3.138, .24), (1.167, 2.921, .24), .029, lamp.DARK, k.ALLOY, 6)
        k.cyl((-.534, 3.138, .24), (-1.329, 1.806, .24), .029, lamp.DARK, k.ALLOY, 6)
        k.cyl((-.863, .641, .24), (-.589, 2.873, .24), .021, k.HEMP, k.WOOD, 5)
        k.cyl((-.487, 2.983, .24), (.833, 2.764, .24), .021, k.HEMP, k.WOOD, 5)
        # Rounded pilot cab on the protected side of the braced frame.
        with k.place((-.603, 0, -.676)):
            lamp.loft(.287, .072, [(.142, .214), (.373, .309), (.754, .312), (.813, .271)],
                      lamp.PETROL, k.ENAMEL, 3, True)
            lamp.loft(.287, .072, [(.764, .241), (1.29, .247)], "67bac4", k.CORD, 3)
            lamp.loft(.287, .072, [(1.282, .32), (1.366, .325), (1.451, .212)],
                      lamp.SHELL, k.ENAMEL, 3, True)
        # A cable drum on two triangular cheeks winds from the lower left
        # tangent to the masthead. The service cab sits behind the drum.
        for z in (-.024, .488):
            for side in k.SIDES:
                k.beam((-.598+side*.309, .146, z), (-.598, .562, z),
                       .116, .127, lamp.PETROL, k.ENAMEL, 0)
        k.cyl((-.598, .573, -.17), (-.598, .573, .641), .094, lamp.IRON, k.ALLOY, 8)
        k.cyl((-.598, .573, .036), (-.598, .573, .415), .258, k.HEMP, k.WOOD, 12)
        k.cyl((-.487, 2.869, .053), (-.487, 2.869, .423), .06, lamp.GUN, k.ALLOY, 8)
        k.cyl((.836, 2.655, .007), (.836, 2.655, .463), .078, lamp.GUN, k.ALLOY, 8)
        k.cyl((.178, .131, .24), (1.386, .131, .24), .095, lamp.IRON, k.ALLOY, 8)
        bead((-.534, 3.263, .24), .121, "ff6336")
    with k.level(k.MIDDLE):
        for z in (.049, .431):
            for i in range(9):
                x = -.915+i*.231
                y = 1.57+i*.117
                k.beam((x, y+.287*(i%2), z), (x+.231, y+.117+.287*((i+1)%2), z),
                       .056, .046, lamp.SHELL, k.ENAMEL, 0)
            for i in range(4):
                x = -.821+i*.52
                k.beam((x, 1.598+.266*i, z), (x, 1.937+.266*i, z), .067, .098, lamp.COPPER, k.ALLOY, 0)
        for x in (-.881, -.323):
            for s in k.SIDES:
                k.plank((x, 1.026, -.676+s*.323), (.053, .552, .066), lamp.BRASS, k.ALLOY, 0)
        for z in (.041, .411):
            k.cyl((-.598, .573, z-.034), (-.598, .573, z+.036), .319, ORANGE, k.ENAMEL, 12)
        with k.place((-.598, .573, .568), k.pitch(pi/2)):
            k.hoop(k.O, .264, .041, lamp.BRASS, k.ALLOY, 14, 5)
            for i in range(6):
                with k.place(B=k.yaw(i*tau/6)):
                    k.plank((0, 0, .15), (.039, .049, .198), lamp.PETROL, k.ENAMEL, 0)
            lamp.bolt((0, .077, 0), k.Y, .073, lamp.HONEY, 9)
        with k.place((-.603, 0, -.676)):
            lamp.loft(.287, .072, [(.697, .337), (.775, .339)],
                      lamp.BRASS, k.ALLOY, 3)
            lamp.loft(.287, .072, [(.34, .327), (.459, .327)],
                      lamp.SHELL, k.ENAMEL, 3)
        for s in k.SIDES:
            k.cyl((-.603+s*.538, .786, -.676), (-.603+s*.538, 1.317, -.676),
                  .039, lamp.BRASS, k.ALLOY, 7)
            k.plank((-1.197, 1.63, .241+s*.343), (.542, .109, .028), lamp.HONEY, k.LIGHT, 0)
        for x in (.469, 1.339):
            k.plank((x, .184, .234), (.139, .102, 1.242), lamp.BURNISHED, k.ALLOY, 0)
        with k.place((-.603, .556, -1.054), k.yaw(pi)):
            window(k.O, .105)
        sheave((.836, 2.655, .24), .127)
        sheave((-.487, 2.869, .24), .139)
        bead((1.207, 2.726, .24), .093)
        k.cyl((1.202, 2.808, .033), (1.202, 2.808, .463), .039, k.OAK, k.WOOD, 5)
        k.cyl((1.202, 2.809, .24), (1.196, 2.754, .24), .026, lamp.IRON, k.ALLOY, 5)
    with k.level(k.NEAR):
        for j in range(8):
            with k.place((-.598, .573, .084+.042*j), k.pitch(pi/2)):
                k.hoop(k.O, .257, .019, k.HEMP, k.WOOD, 12, 4)
        for j in range(6):
            a = -1.409+.082*j
            k.plank((a, 1.639, .594), (.021, .303, .024), lamp.DARK, k.ALLOY, 0)
        for j in range(8):
            for s in k.SIDES:
                lamp.bolt((-.847+j*.276, 1.913+.139*j, .24+s*.247), (0, 0, s), .032)


def hawser():
    with k.level(k.CORE):
        k.cyl(k.O, (0, -1., 0), .021, k.HEMP, k.WOOD, 7)


def exchange():
    # The moving eye is at local zero, right at the end of the running line.
    with k.level(k.CORE):
        k.turn(k.O, [(-.174, .046), (-.129, .092), (-.063, .086), (.013, .039)],
               ORANGE, k.ENAMEL, 8)
        for s in k.SIDES:
            k.cyl((0, -.119, 0), (0, -.499, .273*s), .023, lamp.DARK, k.ALLOY, 5)
        k.cyl((0, -.5, -.321), (0, -.5, .321), .088, lamp.BRASS, k.ALLOY, 8)
        with k.place((0, -.5, 0), k.pitch(pi/2)):
            for s in k.SIDES:
                k.hoop((0, s*.135, 0), .251, .057, lamp.COPPER, k.ALLOY, 14, 5)
            for i in range(6):
                with k.place(B=k.yaw(i*tau/6)):
                    k.plank((0, 0, .164), (.069, .299, .211), lamp.IRON, k.ALLOY, 0)
    with k.level(k.MIDDLE):
        with k.place((0, -.5, 0), k.pitch(pi/2)):
            for j in range(14):
                with k.place(B=k.yaw(tau*j/14)):
                    k.plank((0, 0, .312), (.067, .305, .069), lamp.BRASS, k.ALLOY, .008)
            for s in k.SIDES:
                band(.228*s, .116, lamp.COPPER, .061, 10)
