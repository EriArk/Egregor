# SPDX-License-Identifier: GPL-3.0-or-later
"""Upholstered observation booths and the active departures kiosk."""
from math import cos, pi, sin, tau

from foundry import (ALLOY, CANVAS, ENAMEL, LIGHT, O, POT, WOOD, Y, add, box, cyl,
                     ell, hoop, pitch, place, roll, shade, tube, turn, yaw)
from .profiles import plate, table
from .fittings import BRASS, COPPER, HONEY, IVORY, NAVY, TEAL, planter, rivet, star

LEATHER = '275665'
WALNUT = '895035'


def seat(length, leather=LEATHER, arms=True):
    """Bench along X, facing +Z, with seat top .34 and upholstered back at -.21."""
    table((0, .089, 0), (length, .178, .493), NAVY, ENAMEL, .048)
    table((0, .193, 0), (length+.011, .043, .507), BRASS, ALLOY, .05, .008)
    plate((0, .104, .249), (length-.109, .092, .032), COPPER, ALLOY, .025, .006)
    plate((0, .104, .266), (length-.142, .053, .015), HONEY, LIGHT, .012, .003)
    # A continuous wrap beneath the separate rolls hides gaps along the welts.
    table((0, .269, .04), (length-.024, .119, .438), shade(leather, .72),
          CANVAS, .045, .022)
    plate((0, .403, -.219), (length, .627, .087), WALNUT, WOOD, .056)
    count = round((length-.077)/.151)
    span = (length-.08) / count
    for j in range(count):
        x = (j-(count-1)*.5) * span
        tint = shade(leather, (.99, 1.014, 1.035, 1.0)[j%4])
        table((x, .28, .058), (span-.002, .12, .422), tint, CANVAS,
              .03, .025, 2)
        with place((x, .515, -.174), pitch(-.114)):
            plate(O, (span-.002, .433, .17), tint, CANVAS, (.051, .051, .012, .012), .033, 3)
    # Piping follows both exposed rolled edges. Short saddle stitches stay
    # visible at arm's length without a separate upholstery texture.
    for side in (-1, 1):
        with place((side*(length*.5-.039), 0, 0)):
            tube([(0,.237,.258), (0,.258,.272), (0,.31,.272), (0,.332,.251),
                  (0,.339,.207), (0,.339,-.101), (0,.35,-.116), (0,.655,-.147),
                  (0,.707,-.159), (0,.726,-.19), (0,.726,-.237)],
                 .0065, 'af824e', CANVAS, 5)
            for k in range(7):
                box((side*.002, .314, .223-k*.047), (.007,.004,.022), 'b0976b', CANVAS, 0)
                box((side*.002, .376+k*.045, -.124-k*.006), (.007,.022,.004), 'b0976b', CANVAS, 0)
    for j in range(count):
        x = (j-(count-1)*.5)*span
        for k in (-1, 0, 1):
            box((x+k*.033,.282,.269), (.021,.003,.002), 'a68c65', CANVAS, 0)
    plate((0,.423,-.265), (length-.093,.412,.025), shade(WALNUT,.72), WOOD,.065,.009)
    plate((0,.423,-.281), (length-.141,.356,.013), shade(WALNUT,.85), WOOD,.056,.004)
    for sign in (-1, 1):
        with place((sign*(length*.5-.021), 0, 0), yaw(sign*pi/2)):
            for z, d, c, mat in ((0, .044, BRASS, ALLOY), (.024, .012, WALNUT, WOOD)):
                plate((.167*sign, .384, z), (.208, .69, d), c, mat,
                      (.103, .103, .019, .019), .012, 4)
            if arms:
                plate((0, .112, 0), (.508, .156, .053), NAVY, ALLOY, .035, .009)
                plate((-.051*sign, .11, .031), (.331, .067, .018), HONEY, LIGHT, .018, .005)
                table((0, .193, .001), (.517, .036, .061), BRASS, ALLOY, .021, .007)
                points = [(.078,.419), (-.131,.419), (-.176,.41), (-.205,.379),
                          (-.212,.34), (-.212,.208)]
                tube([(u*sign,v,.01) for u,v in points], .014, BRASS, ALLOY, 7)
                table((-.035*sign,.423,.008), (.234,.035,.047), '6a3823', WOOD, .023,.009)
                cyl((-.212*sign,.192,.01),(-.212*sign,.239,.01),.022,COPPER,ALLOY,8)
            plate((.167*sign,.376,.031), (.177,.651,.016), '633721', WOOD,
                  (.088,.088,.013,.013), .006, 4)
            table((.167*sign,.074,.008), (.232,.111,.078), NAVY, ENAMEL,.02,.009)
            table((.167*sign,.128,.008), (.232,.015,.078), BRASS, ALLOY,.018,.005)
            star((.167*sign, .554, .041), .065, False)
            for y in (.175, .347, .673):
                rivet((.167*sign, y, .041), .01)


def lamp(p):
    with place(p):
        turn(O, [(0, .072), (.009, .072), (.023, .049), (.026, .024), (.042, .018),
                 (.104, .01), (.111, .023), (.118, .025), (.127, .014), (.162, .013)], BRASS, ALLOY, 16)
        turn(O, [(.134, .104), (.141, .106), (.245, .066), (.25, .064)], HONEY, LIGHT, 16)
        turn(O, [(.129, .109), (.141, .109), (.143, .104)], BRASS, ALLOY, 16, False)
        turn(O, [(.244, .068), (.255, .068), (.267, .014), (.279, .01)], BRASS, ALLOY, 16)
        for j in range(8):
            with place(O, yaw(tau*j/8)):
                cyl((.105, .141, 0), (.063, .25, 0), .003, COPPER, ALLOY, 4)


def cup(p, body='eee1c9'):
    with place(p):
        turn(O, [(0, .056), (.008, .072), (.014, .079), (.017, .073), (.009, .048),
                 (.009, .001)], body, POT, 16, False)
        turn(O, [(.01, .031), (.018, .037), (.031, .041), (.079, .049),
                 (.08, .045), (.068, .044)], body, POT, 16, False)
        turn(O, [(.076, .0492), (.079, .0491)], BRASS, ALLOY, 16, False)
        turn(O, [(.068, .044), (.072, .044)], '632d18', ENAMEL)
        tube([(.042, .061, 0), (.055, .063, 0), (.067, .058, 0), (.071, .05, 0),
              (.068, .037, 0), (.06, .028, 0), (.04, .025, 0)], .005, body, POT, 6)


def booth(x, primary):
    with place((x, 0, 16.05)):
        for side in (-1, 1):
            with place((side*.65, 0, 0), yaw(-side*pi*.5)):
                seat(.94)
        turn(O, [(.003, .194), (.016, .204), (.036, .196), (.045, .082),
                 (.054, .071), (.078, .043), (.418, .033), (.444, .056),
                 (.461, .079), (.474, .173)], BRASS, ALLOY, 20)
        table((0, .499, 0), (.596, .058, .815), BRASS, ALLOY, .086, .01)
        table((0, .528, 0), (.572, .034, .786), WALNUT, WOOD, .077, .01)
        lamp((.082, .545, -.116))
        hoop((0,.147,0),.292,.014,BRASS,ALLOY,26,6)
        for i in range(4):
            with place(O,yaw(i*pi*.5)):
                cyl((.022,.076,0),(.292,.147,0),.011,COPPER,ALLOY,7)
        if primary:
            with place((-.14, .545, .19), yaw(pi*.85)):
                cup(O)
            with place((.19, .55, .141), yaw(.24)):
                box(O, (.141, .01, .176), IVORY, CANVAS, .002)
                box((0, .005, .069), (.119, .002, .011), TEAL, CANVAS, .001)
        else:
            with place((-.105, .547, .116), yaw(-.26)):
                box(O, (.186, .008, .256), 'ede0c5', CANVAS, .002)
                box((0, .016, 0), (.202, .012, .265), '974331', WOOD, .004)
                for sign in (-1, 1):
                    box((.069*sign, .023, 0), (.006, .002, .241), BRASS, ALLOY, 0)


def case(p, size, angle=0, leather='85432c'):
    """Leather-bound travel bag, complete with wraparound straps and clasps."""
    w, h, d = size
    with place(add(p, (0, h*.5, 0)), yaw(angle)):
        plate(O, size, leather, CANVAS, .043, .019)
        table((0, h*.11, 0), (w+.005, .014, d+.008), shade(leather, .62),
              CANVAS, .017, .004, 2)
        for s in (-1, 1):
            x = s*w*.273
            table((x, 0, 0), (.041, h+.007, d+.017), '6e3524', CANVAS, .015, .005, 2)
            plate((x, h*.092, d*.5+.015), (.063, .055, .015), BRASS, ALLOY, .013, .004, 2)
            plate((x, h*.092, d*.5+.024), (.039, .034, .009), '62342b', CANVAS, .008, .003, 2)
            rivet((x, h*.092, d*.5+.03), .008)
            for j in (-1, 1):
                at = (s*(w*.5-.039), j*(h*.5-.039), 0)
                plate(at, (.078, .081, d+.009), COPPER, ALLOY, .029, .011, 3)
                rivet(add(at, (0, 0, d*.5+.006)), .012)
            box((s*.063, h*.5, 0), (.045, .028, .048), BRASS, ALLOY, .006)
        tube([(x, y+h*.5, 0) for x,y in [(-.063,.01),(-.063,.047),(-.047,.061),
                                           (.047,.061),(.063,.047),(.063,.01)]],
             .012, '543120', CANVAS, 7)


def departures():
    # The passenger's X action still targets (-12.65,.82,16.01).
    with place((-12.65, 0, 15.99)):
        table((0, .421, 0), (.814, .838, .331), TEAL, ENAMEL, .088, .019)
        table((0, .061, 0), (.907, .12, .391), NAVY, ALLOY, .083)
        table((0, .127, 0), (.869, .027, .375), BRASS, ALLOY, .072)
        plate((0, .538, .171), (.701, .526, .041), NAVY, ENAMEL, .062)
        star((0, .417, .196), .113)
        table((0, .839, 0), (.897, .046, .416), COPPER, ALLOY, .067, .012)
        table((0, .876, 0), (.922, .052, .429), WALNUT, WOOD)
        plate((0, 1.034, -.118), (.711, .284, .098), BRASS, ALLOY, .072, .013)
        plate((0, 1.029, -.061), (.657, .232, .041), NAVY, ENAMEL, .053)
        for i in range(4):
            box((-.191+i*.068, 1.027, -.037), (.057, .137, .012), TEAL, ENAMEL, .003)
            box((-.191+i*.068, .976+.018*i, -.028), (.01, .025+.036*i, .007), HONEY, LIGHT, .002)
        for x in (.128, .217):
            cyl((x, 1.028, -.046), (x, 1.028, -.012), .032, BRASS, ALLOY, 10)
        with place((0, .902, .102)):
            table((0, .011, 0), (.473, .023, .121), NAVY, ALLOY)
            for i in range(8):
                for s in (-1, 1):
                    box((-.184+i*.053, .031, .023*s), (.046, .019, .036),
                        'c3925a' if i < 7 else HONEY, ALLOY, .004)

    # A framed split-flap surround. The live destination and service remain Label3D.
    with place((-15.658, 0, 18.011), yaw(pi/2)):
        plate((0, 1.338, 0), (2.763, 1.342, .158), NAVY, ENAMEL, .174, .026)
        plate((0, 1.338, .074), (2.636, 1.235, .08), BRASS, ALLOY, .141, .014)
        plate((0, 1.338, .116), (2.554, 1.153, .055), '1a292e', ENAMEL, .119, .012)
        for x in (-1.211, 1.211):
            for y in (.868, 1.292, 1.796):
                rivet((x, y, .144), .023)
            for j in range(3):
                plate((x*.875, 1.196+j*.079, .148), (.074, .033, .024), HONEY, LIGHT, .013, .005, 2)
        star((0, 1.958, .157), .124)
        for y in (1.083, 1.454):
            box((0, y, .149), (2.338, .012, .015), COPPER, ALLOY, .004)
        for x in (-.93, .93):
            box((x, 1.264, .149), (.012, .373, .015), COPPER, ALLOY, .004)
        table((0, .628, .06), (2.884, .074, .317), WALNUT, WOOD)
        plate((0, .364, 0), (2.632, .384, .12), TEAL, ENAMEL, .061)
        for i in range(5):
            box((0, .265+.052*i, .064), (2.435, .022, .026), NAVY, ALLOY, .004)


def lounge():
    departures()
    booth(-9.65, True)
    booth(-6.256, False)
    with place((-14.343, 0, 15.928)):
        seat(1.443)
    planter((-11.323, 0, 15.941), 233)
    planter((-7.951, 0, 16.042), 317)
    planter((-4.599, 0, 15.921), 106, True)
    case((-10.631, .004, 16.731), (.475, .333, .264), -.14)
    case((-14.559, .004, 16.384), (.464, .278, .202), .084, '775341')
    planter((-14.48, 0, 21.824), 607, True)
