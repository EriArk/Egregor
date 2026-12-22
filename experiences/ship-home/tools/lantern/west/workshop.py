# SPDX-License-Identifier: GPL-3.0-or-later
"""Lantern's repair counter. The rotor is in a cradle at the mechanic's elbow."""
from math import cos, pi, sin, tau

from forge import (ALLOY, CANVAS, ENAMEL, LIGHT, O, WOOD, X, Y, Z, add, basis,
                   beam, box, cross, cyl, ell, meshes, norm, pitch, place, roll,
                   shade, sub, tube, turn, yaw)
from foundry import LIT
from .profiles import plate, table
from .fittings import NAVY, foliage, rivet, star

BRASS, COPPER, STEEL = 'eca95b', 'b36d40', 'bbbab2'
BLUE, TEAL, DARK = '21898c', '254d51', '1c292f'
IRON, BLACK, WALNUT = '576270', '11181e', '854931'
ICE, HONEY = 'bafffa', 'ffd58b'


def compressor():
    """A swept face on each blade plus its bright rolled lip, axis +Y."""
    m = meshes[ALLOY]
    for k in range(16):
        with place(O, yaw(tau * k / 16)):
            previous = None
            for i in range(5):
                t = i / 4
                r = .04 + .108 * t
                ring = []
                for j, (offset, depth, slope, tone) in enumerate((
                    (-.152, .053, -.84, .44), (-.107, .088, -.6, .72),
                    (.085, .121, -.35, .89), (.105, .121, .25, 1.12), (.113, .113, .96, .64),
                )):
                    a = offset - .15*t - .09*sin(pi*t)
                    x, z = cos(a), sin(a)
                    v = norm((-z*slope + .21*x, 1-abs(slope)*.55, x*slope + .21*z))
                    ring.append(m.vertex((r*x, depth - .008*t, r*z), v,
                                         shade('9eafb4', tone * (.65 + .35*t)), t, j*.25))
                if previous:
                    m.connect(previous, ring)
                previous = ring


def rotor():
    with place((-10.97, .802, 20.9), yaw(-.35)):
        # Trunnions and two cast yokes bolt to the bench. Keep the intake clear.
        table((0, -.235, 0), (.526, .034, .362), DARK, ALLOY, .026, .007)
        for s in (-1, 1):
            x = s * .207
            table((x, -.214, 0), (.098, .02, .346), COPPER, ALLOY, .019, .005)
            with place((x, -.114, -.012), yaw(s * pi/2)):
                plate(O, (.234, .183, .045), IRON, ALLOY, (.073, .073, .009, .009), .007)
                plate((0, .071, 0), (.124, .157, .053), IRON, ALLOY, .061, .01)
                cyl((0, .082, -.044), (0, .082, .031), .043, COPPER)
                cyl((0, .082, .031), (0, .082, .044), .022, BRASS, ALLOY, 6)
            for z in (-.144, .144):
                cyl((x, -.205, z), (x, -.192, z), .013, BRASS, ALLOY, 6)
        with place(O, pitch(pi / 2)):
            turn(O, [(-.172, .121), (-.159, .148), (-.11, .171), (-.057, .184),
                     (.071, .184), (.108, .176), (.11, .149), (.034, .145)], BLUE, ENAMEL, 36, False)
            turn(O, [(-.188, .12), (-.172, .136), (-.148, .146), (-.145, .15)],
                 IRON, ALLOY, 32)
            # The exhaust end faces arrivals. Cooling louvers sit in a separate
            # brass ring, so the unit also reads as a turbine from the aisle.
            turn(O, [(-.193,.125),(-.187,.131),(-.177,.132)], COPPER, ALLOY, 32)
            turn(O, [(-.196,.112),(-.193,.117)], DARK, ALLOY, 28)
            turn(O, [(-.198,.075),(-.196,.086)], '53a5aa', LIT, 28)
            for j in range(12):
                with place(O, yaw(j*tau/12)):
                    with place((.069,-.199,0), yaw(.31)):
                        box(O, (.081,.016,.021), STEEL, ALLOY,.004)
                    cyl((.116,-.203,0),(.116,-.19,0), .006,BRASS,ALLOY,6)
            turn(O, [(-.218,.024),(-.212,.042),(-.201,.047),(-.196,.042)], BRASS, ALLOY, 20)
            turn(O, [(-.222,.015),(-.218,.017)], DARK, ALLOY, 10)
            turn(O, [(-.144, .15), (-.137, .161), (-.12, .171), (-.111, .172)], COPPER, ALLOY, 32, False)
            turn(O, [(-.08, .18), (-.077, .186), (-.068, .187), (-.063, .184)], DARK, ALLOY, 32, False)
            turn(O, [(.069, .184), (.076, .191), (.102, .19), (.109, .186),
                     (.111, .166)], COPPER, ALLOY, 40, False)
            turn(O, [(.099, .181), (.114, .186), (.124, .184), (.13, .177),
                     (.13, .157), (.124, .147), (.116, .145), (.043, .144, .55)], BRASS, ALLOY, 40, False)
            turn(O, [(.026, .149), (.051, .148)], BLACK, ALLOY, 32)
            compressor()
            for j in range(12):
                with place(O, yaw(tau * j / 12)):
                    cyl((.168, .129, 0), (.168, .136, 0), .0075, IRON, ALLOY, 6)
                    rivet((.168,.136,0),.0047,STEEL,Y,6)
                    cyl((.183, .038, 0), (.189, .038, 0), .0067, BRASS, ALLOY, 6)
                    rivet((.189,.038,0),.0047,STEEL,X,6)
                    cyl((.183,-.046,0),(.189,-.046,0),.005,COPPER,ALLOY,6)
                    if j % 3 == 1:
                        box((.183, -.01, 0), (.006, .113, .012), DARK, ALLOY, .002)
            turn(O, [(.049, .034), (.107, .056), (.13, .057), (.139, .047)], IRON, ALLOY, 24)
            turn(O, [(.132, .048), (.141, .056), (.156, .057), (.165, .05),
                     (.165, .038), (.186, .033), (.197, .022)], BRASS, ALLOY, 24)
            turn(O, [(.186, .026), (.209, .022), (.215, .019)], COPPER, ALLOY, 8)
            turn(O, [(.215, .012), (.228, .009)], STEEL, ALLOY, 12)
            box((0, .229, 0), (.012, .002, .003), BLACK, ALLOY, 0)


def task_lamp():
    """The joints are coaxial. A loose wire follows the two counterbalanced arms."""
    with place((-11.161, .55, 20.522), yaw(-.24)):
        turn(O, [(0, .068), (.028, .068), (.04, .041), (.093, .033)], COPPER, ALLOY)
        pivots = [(0, .084, 0), (-.279, .654, 0), (.088, .871, 0)]
        for j in (0, 1):
            for s in (-1, 1):
                d = (.018*s, .012*s*(-1 if j else 1), 0)
                beam(add(d, pivots[j]), add(d, pivots[j+1]), .019, .023, IRON, ALLOY, .003)
            a, b = pivots[j:j+2]
            tube([a, (a[0]*.52+b[0]*.48, a[1]*.52+b[1]*.48-.058, -.004), b], .007, BLACK, ALLOY, 5)
        for p in pivots:
            cyl(add(p, (0, 0, -.026)), add(p, (0, 0, .026)), .036, COPPER, ALLOY)
            cyl(add(p, (0, 0, .026)), add(p, (0, 0, .033)), .016, BRASS, ALLOY, 8)
        p = pivots[-1]
        with place(p, basis((-.125, 1, -.335))):
            turn(O, [(-.104, .048), (-.079, .045), (-.075, .036), (-.024, .033),
                     (-.016, .024)], BRASS, ALLOY)
            turn(O, [(-.236, .127), (-.204, .124), (-.151, .103), (-.129, .084),
                     (-.108, .048), (-.102, .043)], TEAL, ENAMEL, 24)
            turn(O, [(-.232, .125), (-.228, .13), (-.218, .127)], STEEL, ALLOY, 24, False)
            turn(O, [(-.238, .119), (-.232, .119)], ICE, LIGHT, 24)
            ell((0, -.24, 0), (.039, .014, .039), 'eeffff', LIGHT, 12, 4)


def spanner(p, h):
    """Two open jaws, with an inset on the drop-forged handle."""
    with place(p):
        w = h*.064
        box(O, (w, h*.73, .012), STEEL, ALLOY, .003)
        box((0, 0, .0064), (w*.48, h*.59, .002), IRON, ALLOY, .0006)
        for j in range(2):
            with place(O, roll(pi*j)), place((0, h*.356, 0), roll(.19)):
                q = w*(1.39 if j else 1.54)
                plate(O, (q*1.88, q*.94, .016), STEEL, ALLOY, q*.445, .002, 3)
                for side in (-1, 1):
                    with place((side*q*.911,q*.415,0),roll(-side*.152)):
                        plate(O, (q*.506,q*1.375,.016), STEEL, ALLOY,q*.212,.002,3)
                box((0,-q*.483,0), (q*.89,q*.252,.013), STEEL, ALLOY,.003)


def driver(p, c):
    with place(p):
        turn(O, [(-.016, .014), (0, .02), (.023, .026), (.047, .021),
                 (.112, .027), (.135, .021), (.137, .011)], c, ENAMEL, 10)
        turn(O, [(-.135, .004), (-.015, .006), (-.015, .013), (0, .014)], STEEL, ALLOY, 8)
        cyl((0, 0, 0), (0, .012, 0), .022, BRASS, ALLOY, 12)


def drawers(p, w, count, d=.14):
    with place(p):
        for j in range(count):
            y = (j+.5)*d
            plate((0, y, 0), (w-.012, d-.008, .029), shade(IRON, .90+.05*(j%2)), ALLOY, .015, .005, 2)
            for s in (-1, 1):
                rivet((s*(w*.5-.026), y+.038, .015))
                box((s*.053, y, .028), (.012, .024, .036), COPPER, ALLOY, .004)
            box((0, y, .046), (.119, .019, .016), BRASS, ALLOY, .004)
            if w>.42:
                box((-.146, y, .018), (.101, .047, .012), COPPER, ALLOY, .003)
                box((-.146, y, .025), (.082, .031, .006), 'f5d79e', ENAMEL, .002)


def oil_can(p, height=.21):
    with place(p):
        turn(O, [(0, .063), (.01, .071), (height-.024, .071),
                 (height-.016, .064), (height-.01, .031), (height, .028)], STEEL, ALLOY)
        cyl((0, height, 0), (0, height+.012, 0), .032, BRASS, ALLOY)
        turn(O, [(.001,.065),(.009,.073),(.021,.073),(.024,.071)], COPPER, ALLOY)
        turn(O, [(height-.054,.071),(height-.051,.074),(height-.04,.074),
                 (height-.038,.071)], BRASS, ALLOY, 16, False)
        cyl((0,height+.012,0),(0,height+.023,0), .022, IRON, ALLOY, 14)
        rivet((0,height+.023,0), .011, BRASS, Y, 10)
        tube([(.064, .024, 0), (.097, .03, 0), (.107, .048, 0),
              (.107, height-.055, 0), (.097, height-.043, 0), (.064, height-.041, 0)],
             .009, COPPER, ALLOY, 6)


def pegboard():
    """Drawer chest with a return wing facing the aisle where the mechanic stands."""
    with place((-11.862, 0, 20.657), yaw(1.13)):
        plate((0, 1.012, 0), (1.49, 2.024, .13), TEAL, ENAMEL, .118, .022)
        plate((0, 1.207, .071), (1.30, 1.274, .026), '27343d', ALLOY, .063)
        for x in (-.69, .69):
            box((x, 1.187, .074), (.024, 1.397, .03), COPPER, ALLOY, .006)
            for y in (.732, 1.092, 1.455, 1.809):
                rivet((x, y, .09), .015, BRASS)
        for col in range(13):
            for row in range(11):
                rivet(((col-6)*.091, .762+row*.097, .086), .009, BLACK, Z, 5)
        for j in range(7):
            x = -.543+j*.13
            length = .411-j*.026
            spanner((x, 1.667-length*.46, .117), length)
            cyl((x, 1.62, .086), (x, 1.62, .15), .009, COPPER, ALLOY, 6)
        star((.49, 1.547, .091), .106)
        box((-.19, 1.012, .14), (.78, .039, .108), IRON, ALLOY, .008)
        for j in range(6):
            driver((-.495+j*.121, 1.03, .167), (BLUE, WALNUT, TEAL, COPPER, DARK, BLUE)[j])
        table((-.214, .369, .191), (.99, .732, .332), DARK)
        for x in (-.453, .024):
            drawers((x, .099, .361), .464, 4)
        table((-.211, .744, .196), (1.023, .048, .368), WALNUT, WOOD)
        for i in range(3):
            oil_can((-.58+i*.18, .768, .233), (.182,.162,.116)[i])
        table((0, 1.875, .14), (1.48, .077, .28), WALNUT, WOOD)
        table((-.127, 1.818, .189), (.989, .052, .127), BRASS, ALLOY)
        table((-.127, 1.79, .189), (.932, .023, .105), HONEY, LIGHT)
        for j in range(3):
            oil_can((-.581+j*.182, 1.914, .169), .147+j*.037)
        turn((.503, 1.913, .15), [(0, .098), (.169, .121), (.188, .126)], COPPER, ALLOY)
        foliage((.503, 2.086, .159), .651, .172, 343, False, True)


def tray(p):
    with place(p):
        table(O, (.229, .015, .145), IRON, ALLOY, .014, .005)
        for s in (-1, 1):
            box((s*.109, .017, 0), (.011, .045, .135), STEEL, ALLOY, .003)
            box((0, .017, s*.067), (.22, .045, .011), STEEL, ALLOY, .003)
        box((0, .016, 0), (.009, .038, .135), STEEL, ALLOY, .003)
        for j in range(5):
            x = .023+j%2*.042
            z = (j//2-1)*.032+.006*(j%2)
            turn((x, .007, z), [(0, .013), (.011, .013), (.012, .006), (0, .006)],
                 BRASS if j%2 else STEEL, ALLOY, 6, False)
            with place((-x, .017, z), pitch(pi*.4)):
                cyl((0, -.027, 0), (0, .014, 0), .004, STEEL, ALLOY, 6)
                cyl((0, .012, 0), (0, .021, 0), .009, COPPER, ALLOY, 8)


def wipe():
    # Soft cotton folds with a woven stripe. The turned-down hem is visible
    # while approaching the service position along the front of the bench.
    m = meshes[CANVAS]
    points = []
    for i in range(25):
        u = i/24
        points.append([])
        for j in range(12):
            v = j/11
            sx = u*.177-.09-.009*v-.004*sin(v*7)
            sz = v*.127-.066+.009*sin(12*u)
            a = 16*u+3*v
            b = 29*u-4*v
            h = .037+.006*sin(a)+.003*cos(b)+.003*sin(v*6)
            if i==0 or i==24 or j==0 or j==11:
                h = .011
            points[i].append((sx,h,sz))
    last = []
    for i in range(25):
        row = []
        tint = '29635d' if i in (14,15,18,19) else 'e6d7b8'
        for j in range(12):
            tangent = sub(points[min(i+1,24)][j],points[max(i-1,0)][j])
            across = sub(points[i][min(j+1,11)],points[i][max(j-1,0)])
            n = norm(cross(across,tangent))
            row.append(m.vertex(points[i][j],n,tint,i/24,j/11))
        if last:
            m.connect(last,row)
        last = row


def repair_bench():
    with place((-10.833, 0, 20.92)):
        table((0, .25, 0), (.548, .483, .823), TEAL, ENAMEL, .051, .01)
        table((0, .061, 0), (.591, .083, .899), NAVY, ALLOY)
        drawers((0, .123, .415), .467, 3, .112)
        table((0, .474, 0), (.676, .036, .997), COPPER, ALLOY)
        table((0, .52, 0), (.696, .06, 1.026), WALNUT, WOOD, .052, .011)
        for s in (-1, 1):
            for edge in (-1, 1):
                rivet((s*.314, .551, edge*.463), .012, BRASS, Y)
        # A cutting mat is kept on the mechanic's side of the rotor.
        table((-.13, .553, .358), (.404, .006, .245), '37685f', CANVAS, .012, .002)
        for j in range(10):
            box((-.31+j*.04, .5563, .358), (.0015, .001, .228), 'b7c8a4', CANVAS, 0)
        for j in range(6):
            box((-.13, .5564, .257+j*.04), (.379, .001, .0015), 'bdcda4', CANVAS, 0)
        with place((-.202, .557, .344), yaw(.22)):
            table((0, .013, 0), (.172, .026, .126), 'dccbb1', CANVAS, .022, .012)
            wipe()
        with place((.212, .557, .228), yaw(.111)):
            tray(O)
        oil_can((.224, .55, .04), .162)
        with place((.207, .552, -.281),yaw(-.11)):
            table((0,.032,0), (.238,.064,.24), NAVY, ALLOY,.012,.004)
            table((0,.074,0), (.237,.017,.24), STEEL, ALLOY,.013,.004)
            for j in (-1,1):
                box((j*.074,.054,.122), (.022,.049,.011), BRASS, ALLOY,.002)
            with place((0,.087,0), pitch(-pi*.5)):
                spanner(O,.202)
    rotor()
    task_lamp()


def counter():
    """The walk-up work order station and movable vise, facing -Z."""
    with place((-8.571, 0, 21.888), yaw(pi)):
        table((0, .37, 0), (2.764, .701, .663), TEAL, ENAMEL, .073, .016)
        table((0, .056, 0), (2.813, .11, .711), NAVY)
        table((0, .109, 0), (2.801, .021, .707), BRASS, ALLOY)
        table((0, .69, 0), (2.88, .058, .749), BRASS, ALLOY)
        table((0, .74, 0), (2.916, .059, .783), WALNUT, WOOD)
        for x in (-1.037, -.508, .508, 1.037):
            drawers((x, .128, .334), .507, 4, .131)
        plate((0, .396, .333), (.406, .508, .04), NAVY, ENAMEL, .06, .012)
        star((0, .396, .358), .118)
        for j in range(2):
            x = .625+j*.432
            table((x, .796, .026), (.369, .055, .352), COPPER, ALLOY)
            turn((x, .823, .026), [(0, .127), (.057, .126), (.063, .095)], DARK, ALLOY)
            turn((x, .886, .026), [(0, .082), (.081, .068), (.088, .074)], BRASS, ALLOY)
            for s in (-1, 1):
                box((x+.094*s, .962, .026), (.071, .135, .194), BLUE, ENAMEL)
                box((x+.076*s, 1.032, .026), (.078, .037, .217), STEEL, ALLOY, .007)
            cyl((x, .932, .021), (x, .932, .206), .014, STEEL)
            cyl((x-.097, .932, .183), (x+.097, .932, .183), .008, BRASS)
        plate((-.32, .996, .065), (.978, .426, .13), BRASS, ALLOY, .082, .015)
        plate((-.32, 1.005, .14), (.91, .348, .042), DARK, ENAMEL, .063, .01)
        for j in range(3):
            rivet((-.615+j*.292, .916, .164), .024, (HONEY, BLUE, HONEY)[j])
        oil_can((-1.17, .77, -.087), .184)
        oil_can((-.966, .77, -.087), .241)
        tray((-1.13, .779, .191))
        plate((0, 1.456, -.328), (3.044, 1.143, .09), TEAL, ENAMEL, .105)
        for j in range(10):
            x = -1.294+j*.288
            with place((x, 1.485, -.253), roll(-.12)):
                spanner(O, .45-.037*(j%4))
                cyl((0, .126, -.032), (0, .126, .025), .012, COPPER, ALLOY, 6)
        table((0, 1.841, -.19), (3.205, .084, .302), WALNUT, WOOD)
        table((0, 1.783, -.105), (2.818, .039, .096), ICE, LIGHT)
        for x in (-1.21, .952):
            for j in range(2):
                oil_can((x+j*.188, 1.885, -.152), (.171, .132)[j])
        plate((0, 2.09, -.177), (1.924, .341, .077), BRASS, ALLOY, .114, .012)
        plate((0, 2.09, -.13), (1.865, .286, .04), DARK, ENAMEL, .094, .009)


def service_step():
    # Standing platform at the local resident's work height. The pilot can
    # inspect the vise from either side, but never has to climb this mat.
    with place((-11.416,0,20.934),yaw(-.395)):
        table((0,.041,0),(.484,.071,.568),NAVY,ALLOY,.077,.012)
        table((0,.076,0),(.497,.029,.576),COPPER,ALLOY,.071,.009)
        table((0,.107,0),(.473,.042,.551),'263637',CANVAS,.063,.009)
        for j in range(13):
            box((0,.128,(j-6)*.037),(.361,.004,.014),DARK,CANVAS,.0015)
        for s in (-1,1):
            for x in (-.185,.185):
                rivet((x,.126,.209*s),.01,BRASS,Y)
            box((s*.237,.041,0),(.011,.024,.16),BRASS,ALLOY,.004)


def workshop():
    service_step()
    pegboard()
    repair_bench()
    counter()
