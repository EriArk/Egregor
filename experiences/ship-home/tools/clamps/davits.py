# SPDX-License-Identifier: GPL-3.0-or-later
"""The high bearing always hangs from the far bank. Reflect the complete
davit about the centreline for a gallery watching the port side."""
from shop import *
from rams import telltale


def pedestal():
    with level(CORE):
        box((-5.781, -3.975, 2.438), (1.243, .372, 1.794), DARK, IRON, .056)
        bar((-5.781, -3.778, 2.438), (1.089, .139, 1.606), COPPER, ALLOY)
        # Top of the Y ram in dock space is 4.858 m.
        box((0, 4.988, 0), (1.09, .294, 1.188), INK, IRON, .074)
        trim((0, 5.165, 0), .519, .124, GILT, ALLOY, 12, True)
        with place((.483, 5.108, 0), roll(-pi*.5)):
            trim(O, .315, .162, METAL, IRON, 12, True)
    with place((.556, 5.108, 0), roll(-pi*.5)):
        telltale(1)
    with level(MIDDLE):
        for s in SIDES:
            for t in SIDES:
                screw((-5.781+s*.459, -3.71, 2.438+t*.674), Y, .072)
                screw((s*.461, 5.126, t*.496), Y, .054)
            bar((0, 4.897, s*.583), (.82, .096, .057), EGG, STRIPE)


def crane():
    # Fireclay counterweights and an exposed chain wheel. The load hangs
    # between the flanges, rather than from the decorative cables.
    with level(CORE):
        for x in (-6.137, -5.421):
            blade([(x, -3.841, 2.385, .196, .685), (x, -3.515, 2.385, .213, .727),
                   (x, .094, 2.574, .162, .367), (x, 2.814, 3.098, .186, .439),
                   (x, 4.649, 2.769, .163, .48)], PAINT, HULL)
            stay((x, 2.788, 3.201), (x, 4.823, -.184), .28, BRONZE, ALLOY)
            stay((x, 4.537, -.362), (x, 4.537, 4.263), .32, DARK, IRON)
            stay((x, 4.91, -.389), (x, 4.91, 4.384), .198, PAINT, HULL)
        for z in SIDES:
            a = (-5.767, 4.668, .324 + z*.59)
            b = (-.139, 5.158, z*.363)
            stay(a, b, .281, PAINT, HULL, .239)
            stay(add(a, (0, .647, 0)), add(b, (0, .261, 0)), .183, COPPER)
            for j in range(5):
                p = mix(a, b, j*.2)
                q = add(mix(a, b, (j+1)*.2), (0, .573-.079*j, 0))
                stay(p, q, .091, GILT, ALLOY)
        with place((-5.769, 4.69, 4.064), yaw(pi*.5)):
            trim_hub(.826)
        for i in range(3):
            box((-5.763, 3.799-.28*i, 4.169), (.881, .218, .725), "874535", IRON, .044)
        for s in SIDES:
            stay((-5.76+.337*s, 3.082, 4.175), (-5.76+.337*s, 4.618, 4.175), .107)
        bar((-.316, 5.264, 0), (.45, .307, .746), PAINT, HULL)
    with level(MIDDLE):
        with place((-5.227, 4.69, 4.064), yaw(pi*.5)):
            gear(O, .781, .117, 14)
        # Three wear strips, with a brace around the hoisting rack.
        for x in (-6.137, -5.421):
            for j in range(3):
                with place((x, 1.442+j*.19, 2.826+j*.035), pitch(.187)):
                    with place(B=roll(-.288)):
                        bar(O, (.382, .078, .843), EGG, ENAMEL)
            for y, z, width in [(-2.75, 2.425, 1.389), (.073, 2.571, .838), (2.94, 3.07, .995)]:
                bar((x, y, z), (.445, .172, width), BRONZE, ALLOY)
                for s in SIDES:
                    screw((x+.222, y, z+s*.264), X, .061)
        for j in range(8):
            p = (-6.004 if j%2 else -5.753, 4.706, j*.566-.14)
            stay((p[0]-.45, p[1]-.18, p[2]), (p[0]+.45, p[1]+.19, p[2]), .068, GILT)
        for s in SIDES:
            x = -5.778+.224*s
            tube([(x, -3.764, 2.698), (x, .33, 2.876), (x, 2.709, 3.34),
                  (x, 3.441, 3.114), (x, 4.612, 2.637)], .088, BRONZE, ALLOY, 7)
            a = (-5.813, 4.697, .319+s*.61)
            b = (-.186, 5.188, s*.383)
            stay(add(a, (0, .083, 0)), add(b, (0, .083, 0)), .043, EGG, LIGHT)
        for j in range(7):
            y = -3.082 + j*.918
            stay((-6.11, y, 2.56), (-5.407, y+.763, 2.56), .142, COPPER, ALLOY)
        with place((-5.226, 4.69, 4.064), yaw(pi*.5)):
            for j in range(5):
                with place(B=roll(j*tau/5)):
                    bar((0, .875, .023), (.121, .131, .117), EGG, LIGHT)
    with level(NEAR):
        for z in [.0, 1.536, 3.09]:
            for y in (4.534, 4.922):
                screw((-5.263, y, z), X, .072)


def trim_hub(r):
    with place(B=pitch(pi*.5)):
        hoop_band(0, r, .139, .373, "953e25", ENAMEL, 18)
        for s in SIDES:
            hoop_band(.384*s, r+.037, .078, .044, GILT, ALLOY, 18)
        for i in range(3):
            with place(B=yaw(pi*i/3)):
                bar((0, 0, 0), (.139, .175, r*1.945), STEEL)
        trim(O, .27, .866, DARK, IRON, 10, True)


def fan():
    # A folding light gate. The spread of the polished vanes carries the
    # upper bearing on a suspended, triangulated rail.
    with level(CORE):
        for x in (-6.06, -5.494):
            blade([(x, -3.788, 2.476, .155, .434), (x, -.452, 2.982, .116, .117),
                   (x, 1.763, 2.414, .123, .227), (x, 3.697, .972, .134, .343)], PAINT, HULL)
            stay((x, -3.789, 1.968), (x, 1.864, 2.169), .121, GILT, ALLOY)
        with place((-5.52, 3.64, .94), yaw(pi*.5)):
            lens(O, .467, .418, "a7eaff", GLASS)
            lens((0, 0, .409), .243, .112, EGG, LIGHT, 6)
        for i in range(9):
            t = (i-4)*.264
            a = (-5.775, 3.61, .941)
            b = (-5.74, 3.787+1.918*cos(t), .941+3.814*sin(t))
            path = [(*mix(a, b, f), r, w) for f, r, w in
                    ((.102, .068, .04), (.617, .118, .182), (.849, .084, .157), (.99, .022, .021))]
            blade(path, "ae9cea" if i%2 else "71c0f4", GLASS)
            stay(add(a, (.118, 0, 0)), add(b, (.093, 0, 0)), .053, GILT)
            jewel(b, .108, .238, EGG, 5, STRIPE)
        for s in SIDES:
            a = (-5.72, 4.314, .263+s*1.314)
            b = (-.064, 5.169, s*.306)
            stay(a, b, .156, "e6d4ff", ENAMEL)
            stay((-5.679, 3.652, .949), b, .143, PAINT, HULL)
            stay((-5.771, 5.519, .827), b, .077, GILT)
        jewel((0, 5.389, 0), .241, .59, "b3e7ff", 6, GLASS)
    with level(MIDDLE):
        for s in SIDES:
            a = (-5.74, 4.307, .263+s*1.314)
            b = (-.075, 5.169, s*.306)
            for j in range(1, 7):
                t = j*.143
                p = mix(a, b, t)
                q = mix((-5.679, 3.652, .949), b, t)
                stay(q, p, .052, GILT)
            stay(add(a, (0, .104, 0)), add(b, (0, .104, 0)), .029, "94defe", LIGHT)
        path = [(-5.74, 3.787+1.918*cos(t), .941+3.814*sin(t)) for t in
                ((i-8)*.132 for i in range(17))]
        tube(path, .051, COPPER, ALLOY, 6)
        for j in range(3):
            jewel((-5.773, .196+j*.59, 2.308), .246, .77, "b492f4", 6, GLASS)
    with level(NEAR):
        for t in (-1., 1.):
            cyl((-5.763, 3.677, .874), (-5.732, 4.498, .916+3.2*t), .022, EGG, ALLOY, 6)


def flute():
    # A lifted double return, pressure spheres and paired open horns.
    with level(CORE):
        for s in SIDES:
            x = -5.78 + s*.254
            pipe = [(x, -3.863, 2.381), (x, -.694, 2.419), (x, 1.18, 2.884),
                    (x, 2.552, 2.662), (x, 3.731, 1.995), (x, 4.602, 1.083),
                    (x, 4.941, .316*s+.352), (-5.169, 5.18, s*.348),
                    (-3.663, 5.353, s*.429), (-1.67, 5.336, s*.429), (-.024, 5.133, s*.367)]
            tube(pipe, .201, PAINT, HULL, 10)
            stay((-5.764, 3.725, 1.997), (-.439, 4.984, s*.372), .124, GILT)
        for p, r in [((-5.771, -2.069, 2.347), .629), ((-5.771, 2.842, 2.371), .581)]:
            ell(p, (r, r*1.267, r), "206578", ENAMEL, 12, 7)
            trim(p, r*1.022, .217, GILT, ALLOY, 12)
        with place((-5.773, 4.166, 2.241), yaw(pi*.5)):
            for r, h, u in ((.82, .218, 0.), (.413, -.454, -1.219)):
                with place((u, h, 0), pitch(pi*.5)):
                    turn(O, [(-.454, .27), (-.144, r*.64), (.251, r), (.378, r*1.027),
                             (.399, r*.93), (.156, r*.714), (.022, r*.185)], COPPER, ALLOY, 12)
                    trim((0, .106, 0), r*.35, .076, INK, IRON, 10, True)
                    trim((0, .35, 0), r*1.045, .064, "6dfcea", LIGHT, 12)
        trim((0, 5.292, 0), .362, .274, PAINT, HULL, 12, True)
        ell((0, 5.416, 0), (.342, .286, .342), COPPER, ALLOY, 10, 6)
    with level(MIDDLE):
        for y in (-3.233, -1.024, -.548, .015):
            for s in SIDES:
                trim((-5.78+s*.254, y, 2.535+.224*y if y > -.69 else 2.39),
                     .239, .103, GILT, ALLOY, 10)
        path = [(-5.762, 2.551, 2.632), (-5.762, 3.266, 2.989),
                (-5.762, 3.715, 3.506), (-5.762, 4.41, 3.43), (-5.762, 4.64, 2.868)]
        tube(path, .119, "339893", ENAMEL, 8)
        for i in range(6):
            x = -4.957 + .826*i
            y = 5.376 - (x+2.791)**2*.029
            with place((x, y, 0), roll(pi*.5)):
                for s in SIDES:
                    trim((0, 0, .42*s), .251, .116, COPPER, ALLOY, 9)
            stay((x, y, -.47), (x, y, .47), .104, COPPER)
    with level(NEAR):
        for j in range(3):
            trim((0, 5.518+j*.053, 0), .341-.051*j, .027, EGG, STRIPE)


def davit(family):
    pedestal()
    {"cinder": crane, "prism": fan, "sounding": flute}[family]()
