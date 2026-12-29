# SPDX-License-Identifier: GPL-3.0-or-later
"""A pair of bell kilns and the two field instruments of the Atlas lookout."""
from math import cos, pi, sin, tau

import kit as k
from outer import observatory as salon
from fittings import band, bead, lamp, landing, window

TILE, HEAT, INDIGO = "9b3e2c", "ff8234", "25375a"


def kiln():
    landing(lamp.IRON)
    with k.level(k.CORE):
        # A refractory drum, open hot band and conical smoke hood.
        k.turn(k.O, [(.144, .913), (.279, .977), (.632, 1.004), (1.14, .967), (1.48, .719)],
               TILE, k.POT, 16)
        k.turn(k.O, [(.583, 1.006, .76), (.736, 1.012, 1.06), (.879, 1.017, 1.34),
                     (1.076, .991, .93)], HEAT, k.LIGHT, 24, False)
        k.turn(k.O, [(1.065, 1.), (1.147, 1.015), (1.526, .677), (1.611, .523), (1.74, .576)],
               lamp.GUN, k.ENAMEL, 16)
        for i in range(12):
            with k.place(B=k.yaw(i*tau/12)):
                k.beam((0, .533, 1.015), (0, 1.128, 1.006), .099, .109, lamp.IRON, k.ALLOY, 0)
    with k.level(k.MIDDLE):
        for y, r, h in ((.291, .999, .069), (.569, 1.024, .056), (1.087, 1.057, .067),
                        (1.532, .712, .059), (1.681, .615, .064)):
            band(y, r, lamp.BRASS, h)
        for j in range(12):
            with k.place(B=k.yaw((j+.5)*tau/12)):
                for s in k.SIDES:
                    k.beam((s*.236, .988, .996), (s*.119, 1.097, 1.014), .09, .102, lamp.IRON, k.ALLOY, 0)
                k.cyl((0, .523, 1.024), (0, 1.107, 1.026), .018, lamp.IRON, k.ALLOY, 5)
                k.beam((0, 1.152, 1.), (0, 1.542, .672), .051, .067, lamp.COPPER, k.ALLOY, 0)
    with k.level(k.NEAR):
        for j in range(24):
            with k.place(B=k.yaw(tau*j/24)):
                k.plank((0, .428, .986), (.216, .154, .058),
                        k.choose([TILE, k.BRICK, "b54825"]), k.POT, .012)
                lamp.bolt((0, 1.104, 1.043), k.Z, .026)
    # Hot exhaust passes through paired, deliberately unequal recuperators.
    for s in k.SIDES:
        x, height = 1.253*s, 2.12 if s < 0 else 2.662
        with k.place((x, 0, -.244)):
            with k.level(k.CORE):
                k.turn(k.O, [(.142, .281), (.58, .341), (1.04, .329), (1.243, .207),
                             (height-.212, .162), (height-.078, .228), (height, .222)],
                       lamp.IRON, k.ENAMEL, 10)
                k.turn(k.O, [(height, .167), (height+.171, .17)], HEAT, k.LIGHT, 9)
                k.turn(k.O, [(height+.159, .262), (height+.191, .26), (height+.284, .094)],
                       lamp.COPPER, k.ALLOY, 10)
            with k.level(k.MIDDLE):
                for y, r in ((.43, .341), (1.026, .358), (1.295, .222), (height-.078, .249)):
                    band(y, r, lamp.COPPER, .084, 10)
                for i in range(4):
                    with k.place(B=k.yaw(pi*i/2)):
                        k.cyl((0, height-.051, .206), (0, height+.181, .206), .02, lamp.DARK, k.ALLOY, 5)
                k.tube([(0, 1.683, 0), (-s*.169, 1.627, 0), (-s*.301, 1.376, 0),
                        (-s*.54, 1.282, 0)], .087, lamp.COPPER, k.ALLOY, 8)
                window((0, .77, .33), .16, HEAT)
            with k.level(k.NEAR):
                path = [(.229*sin(tau*j/9), 1.292+.028*j, .229*cos(tau*j/9)) for j in range(21)]
                k.tube(path, .028, lamp.BRASS, k.ALLOY, 5)


def cowl(trade):
    glass = trade == "glass"
    with k.level(k.CORE):
        k.turn(k.O, [(-.027, .527), (.115, .758), (.194, .741)], lamp.PETROL, k.ENAMEL, 12)
        if glass:
            k.turn(k.O, [(.19, .231), (.72, .382), (1.259, .283), (1.776, .008)],
                   "8af4fe", k.LIGHT, 6)
            for i in range(6):
                with k.place(B=k.yaw(i*tau/6)), k.place((0, .16, .417), k.pitch(.189)):
                    h = 1.213 if i%2 else .924
                    k.turn(k.O, [(0, .137), (h*.53, .183), (h*.817, .131), (h, .004)],
                           ["956bdd", "4cbee0", "5085d4"][i%3], k.ENAMEL, 5)
        else:
            k.turn(k.O, [(.193, .375), (.636, .496), (1.042, .363)],
                   "ffae44", k.LIGHT, 10)
            for i in range(6):
                with k.place(B=k.yaw(tau*i/6)):
                    # Twisted outlet vanes cut alternating gaps in the hot band.
                    for j in range(5):
                        def fin(t, a):
                            r = .573+.103*sin(pi*t)
                            return (r*sin(a+.763*t), .183+.891*t, r*cos(a+.763*t))
                        n = .763*(j+.5)/5
                        k.quad(fin(j/5, -.283), fin(j/5, .283), fin((j+1)/5, .283),
                               fin((j+1)/5, -.283), (sin(n), 0, cos(n)), lamp.COPPER, k.ALLOY)
            k.turn(k.O, [(1.013, .689), (1.107, .742), (1.482, .232), (1.69, .142)], TILE, k.POT, 12)
    with k.level(k.MIDDLE):
        band(.18, .786, lamp.BRASS, .063)
        if glass:
            for i in range(6):
                with k.place(B=k.yaw(i*tau/6)):
                    k.tube([(0, .188, .643), (0, .523, .751), (0, .895, .852)],
                           [.042, .029, .016], lamp.BRASS, k.ALLOY, 6)
                    k.ell((0, .898, .851), (.044, .068, .044), lamp.HONEY, k.LIGHT, 7, 4)
            band(1.252, .297, lamp.BRASS, .052, 6)
            k.hoop((0, .492, 0), .737, .027, lamp.BRASS, k.ALLOY, 18, 5)
        else:
            band(1.105, .747, lamp.BRASS, .072)
            band(1.654, .184, lamp.BRASS, .069)
            bead((0, 1.739, 0), .091, HEAT)
            for i in range(6):
                with k.place(B=k.yaw(tau*i/6)):
                    k.tube([(.68*sin(.763*t), .232+.86*t, .68*cos(.763*t))
                            for t in (0., .25, .5, .75, 1.)], .021, lamp.BRASS, k.ALLOY, 5)


def observatory():
    landing(INDIGO, True)
    with k.level(k.CORE):
        k.turn(k.O, [(.15, .992), (.432, .972), (.648, .856), (.842, .54), (.91, .28)],
               INDIGO, k.ENAMEL, 18)
        k.turn(k.O, [(.913, .265), (.991, .222), (1.124, .167), (1.257, .184)],
               lamp.BURNISHED, k.ALLOY, 14)
        for s in k.SIDES:
            k.tube([(s*.791, .154, 0), (s*1.199, .743, 0), (s*1.317, 1.551, 0),
                    (s*1.317, 1.962, 0)], [.161, .14, .082, .103], lamp.PETROL, k.ENAMEL, 8)
            k.cyl((s*1.317, 1.962, -.113), (s*1.317, 1.962, .113), .191, lamp.BRASS, k.ALLOY, 12)
        with k.place((0, 1.962, 0), k.pitch(pi/2)):
            k.hoop(k.O, 1.317, .076, lamp.BRASS, k.ALLOY, 32, 6)
    with k.level(k.MIDDLE):
        for y, r in ((.25, 1.001), (.51, .973), (.875, .503), (1.058, .219), (1.22, .212)):
            band(y, r)
        for j in range(10):
            with k.place(B=k.yaw(j*tau/10)):
                window((0, .384, .945), .099, lamp.MINT if j%3 else lamp.HONEY)
                with k.level(k.NEAR):
                    k.tube([(0, .54, .934), (0, .716, .786), (0, .877, .528)],
                           .026, lamp.COPPER, k.ALLOY, 5)
        with k.level(k.NEAR), k.place((0, 1.962, 0), k.pitch(pi/2)):
            for s in k.SIDES:
                k.hoop((0, .047*s, 0), 1.212, .022, lamp.PETROL, k.ENAMEL, 32, 5)
            for j in range(24):
                with k.place(B=k.yaw(j*tau/24)):
                    k.plank((0, 0, 1.252), (.047 if j%3 else .09, .106, .182),
                            lamp.COPPER, k.ALLOY, 0)
        for s in k.SIDES:
            lamp.bolt((s*1.317, 1.962, .114), k.Z, .129, INDIGO, 10)
        bead((0, 3.406, 0), .114)
    with k.level(k.NEAR):
        for i in range(24):
            a = tau*i/24
            lamp.bolt((1.318*cos(a), 1.962+1.318*sin(a), .074), k.Z, .026, lamp.SHELL)


def survey(trade):
    # Lantern's field colours and pearlescent globe, on a rotating polar
    # mount. The ranger's longer instrument sweeps below the fixed arch.
    with k.level(k.CORE):
        k.cyl((0, -.757, 0), (0, -.125, 0), .089, lamp.BRASS, k.ALLOY, 9)
    if trade == "lodge":
        with k.level(k.CORE):
            for s in k.SIDES:
                k.beam((0, -.487, 0), (.251*s, 0, 0), .099, .089, lamp.COPPER, k.ALLOY)
            k.cyl((-.301, 0, 0), (.301, 0, 0), .13, lamp.BRASS, k.ALLOY, 12)
        with k.place(B=k.pitch(pi*.62)):
            with k.level(k.CORE):
                k.turn(k.O, [(-.89, .138), (-.756, .138), (-.728, .092), (-.682, .092),
                             (-.542, .158), (.201, .215), (.217, .286), (.836, .319),
                             (.888, .365), (.957, .351)], lamp.PETROL, k.ENAMEL, 14)
                # A curved objective in Lantern's blue-green optical glass.
                # The street's transom finish already reflects the local sky.
                k.turn(k.O, [(.944, .303, .28), (.976, .285, .48), (1.009, .218, .76),
                             (1.034, .104, 1.1), (1.039, .043, 1.15)], "58d8ee", k.CORD, 16)
            with k.level(k.MIDDLE):
                for y, r in ((-.812, .153), (-.536, .182), (-.343, .194),
                             (.224, .314), (.292, .313), (.857, .36), (.94, .371)):
                    band(y, r, lamp.BRASS, .06, 14)
                k.cyl((0, -.224, -.324), (0, .446, -.324), .067, lamp.COPPER, k.ALLOY, 8)
                k.cyl((0, -.216, -.328), (0, -.216, -.15), .037, lamp.IRON, k.ALLOY, 6)
                k.turn(k.O, [(.933, .356), (.969, .364), (.995, .354), (1.008, .317),
                             (1.002, .296), (.978, .275, .55)], lamp.BRASS, k.ALLOY, 16, False)
            with k.level(k.NEAR):
                # Four collimation screws, a rubber eyecup and a separate
                # finder with two attached mounting lugs.
                for j in range(4):
                    with k.place(B=k.yaw(tau*(j+.5)/4)):
                        lamp.bolt((0, 1.005, .327), k.Y, .019, lamp.GUN)
                k.turn(k.O, [(-.929, .139), (-.911, .162), (-.878, .154), (-.862, .123)],
                       lamp.DARK, k.ENAMEL, 12)
                k.cyl((0, .139, -.324), (0, .139, -.143), .031, lamp.IRON, k.ALLOY, 6)
                k.cyl((0, .388, -.324), (0, .447, -.324), .083, lamp.BRASS, k.ALLOY, 9)
                k.ell((0, .449, -.324), (.071, .027, .071), "67e3f4", k.CORD, 9, 4)
    else:
        with k.level(k.CORE):
            k.ell(k.O, (.336, .319, .336), "ffcd68", k.LIGHT, 14, 8)
            for i, a in enumerate((.59, 1.77, 2.624)):
                with k.place(B=k.yaw(a)), k.place(B=k.roll((.416, -.611, .782)[i])):
                    r = .539+.214*i
                    k.cyl((-r, 0, 0), (r, 0, 0), .021, lamp.COPPER, k.ALLOY, 5)
                    k.hoop(k.O, r, .031, lamp.BRASS, k.ALLOY, 24, 5)
                    k.ell((r, 0, 0), (.117,)*3, salon.FIELDS[i], k.LIGHT, 10, 6)
                    k.ell((-r, 0, 0), (.076,)*3, lamp.COPPER, k.ALLOY, 8, 4)
        with k.level(k.NEAR):
            # One full hoop traces two opposite meridians.
            for i in range(3):
                with k.place(B=k.yaw(i*pi/3)), k.place(B=k.roll(pi/2)):
                    k.hoop(k.O, .341, .011, lamp.COPPER, k.ALLOY, 16, 4)
        with k.level(k.MIDDLE):
            for s in k.SIDES:
                k.hoop((0, s*.07, 0), .337, .014, lamp.BRASS, k.ALLOY, 16, 5)
