# SPDX-License-Identifier: GPL-3.0-or-later
"""Lantern's rounded second storey and the port light on its roof."""
from math import cos, pi, sin, tau

from foundry import (
    ALLOY, ENAMEL, GLASS, LIGHT, LIT, O, Y, Z, box, cyl, ell, hoop, place,
    rounded, tube, turn, yaw,
)
from .sections import (
    BRASS, BURNISHED, COPPER, CREAM, DARK, EDGE, GLAZE, GUN, HONEY, IRON,
    PETROL, SHELL, SIDES, bolt, face, loft, plan,
)

UPPER = (-.965, 0, 17.327)
A, B = 3.58, 4.681
# Shoulder of a continuous convex band of laminated panes, bottom to top.
WINDOW = [(3.267, 2.314), (3.411, 2.371), (3.72, 2.391), (4.33, 2.378),
          (4.615, 2.351), (4.963, 2.295), (5.273, 2.199), (5.594, 2.052)]
# Height, radius and albedo factor around the softly rolled roof joint.
ROOF = [(5.616, 2.296, .72), (5.687, 2.358, .92), (5.769, 2.343, 1.02),
        (5.944, 2.204, 1.042), (6.192, 1.929, 1.03), (6.415, 1.514, 1.02),
        (6.531, 1.038, 1.01), (6.573, .514, 1.)]


def _hull():
    """Light armour below the projecting lounge. Preserve the hall's real side windows."""
    # All side-column faces remain outside x ±4.0. A sealed connection to
    # the west lounge interrupts the belt around the pressure hull.
    for side in SIDES:
        runs = [(12.91, 26.48)] if side > 0 else [(12.91, 15.39), (22.32, 26.48)]
        for a, b in runs:
            z = (a+b)/2
            with place((side*4.063, 0, z), yaw(-side*pi/2)):
                face((0, .298, 0), b-a+.073, .598, .175, SHELL, ENAMEL, .063, .021)
                face((0, .144, -.094), b-a, .139, .078, PETROL, ENAMEL)
                face((0, .571, -.091), b-a, .084, .091, COPPER, ALLOY)
                face((0, 2.523, 0), b-a+.079, .437, .179, SHELL, ENAMEL)
                face((0, 2.344, -.084), b-a, .078, .083, PETROL, ENAMEL)
                face((0, 2.311, -.098), b-a, .029, .048, BRASS, ALLOY)
                count = max(1, round((b-a)/1.583))
                for k in range(count):
                    x = (k+.5-count/2)*(b-a)/count
                    for sign in SIDES:
                        bolt((x+.504*sign, .468, -.088), (0, 0, -1), .024, COPPER)
                        bolt((x+.504*sign, 2.49, -.088), (0, 0, -1), .024, COPPER)
                    face((x, .309, -.084), .361, .102, .038, EDGE, ALLOY, .047, .008, 2)
        for z in ((13.089, 16.941, 20.75, 26.405) if side > 0 else
                  (13.089, 15.278, 22.469, 24.549, 26.405)):
            with place((side*4.09, 0, z), yaw(-side*pi/2)):
                face((0, 1.354, 0), .172, 2.567, .22, PETROL, ENAMEL)
                face((0, 1.327, -.107), .051, 2.166, .022, COPPER, ALLOY)
                for y in (.282, 2.43):
                    face((0, y, -.091), .205, .221, .092, BURNISHED, ALLOY, .048)
                    bolt((0, y, -.137), (0, 0, -1), .029, BRASS)
        # Web between the rounded front booths and the precisely flat hall wall.
        with place((side*4.053, 1.304, 12.861)):
            rounded(O, (.194, 2.665, .577), SHELL, ENAMEL, .107, .033)
            rounded((0, .181, -.059), (.217, 1.986, .367), GLAZE, ENAMEL, .069, .03)
            rounded((0, -.461, -.058), (.224, .075, .39), COPPER, ALLOY, .062, .018)
    with place((0, 0, 26.666), yaw(pi)):
        face((0, 1.31, 0), 8.233, 2.713, .237, SHELL, ENAMEL, .26, .056, 6)
        face((0, .17, -.116), 8.149, .263, .106, PETROL, ENAMEL)
        for side in SIDES:
            with place((side*2.031, 1.31, -.097)):
                face(O, 3.126, 1.868, .166, PETROL, ENAMEL, .281, .056, 5)
                face((0, 0, -.091), 2.767, 1.602, .119, BURNISHED, ALLOY, .161)
                face((0, 0, -.149), 2.62, 1.516, .108, DARK, ENAMEL, .117)
                for i in range(11):
                    x = (i-5)*.229
                    box((x, 0, -.287), (.108, 1.243, .281), GUN, ALLOY, .032)
                    box((x, 0, -.422), (.074, 1.16, .055), EDGE, ALLOY, .021)
                for y in (-.446, .446):
                    box((0, y, -.452), (2.578, .066, .042), BRASS, ALLOY, .013)
                    box((0, y, -.213), (2.351, .164, .036), "ff942c", LIT, .011)
                for s in SIDES:
                    for y in (-.768, .768):
                        bolt((s*1.433, y, -.084), (0, 0, -1), .063, BRASS)
        face((0, 1.314, -.171), .449, 1.957, .165, GUN, ALLOY)
        for y in (1.72, 1.476, 1.232):
            face((0, y, -.261), .189, .122, .053, HONEY, LIGHT)
    # The transition deck overhangs the west connection only above y = 3.05.
    rounded((0, 2.819, 18.084), (8.363, .272, 17.358), SHELL, ENAMEL, 1.03, .064, 8)
    rounded((0, 2.991, 18.071), (8.474, .176, 17.521), PETROL, ENAMEL, 1.11, .056, 8)
    rounded((0, 3.092, 18.07), (8.564, .122, 17.519), COPPER, ALLOY, 1.084, .046, 8)
    rounded((0, 3.193, 18.085), (8.695, .174, 17.595), GLAZE, ENAMEL, 1.143, .064, 8)
    # A stepped collar seals the meeting of the airlock and the upper lounge.
    with place((0, 0, 10.357)):
        loft(1.292, .765, [(2.629, .759), (2.73, .87), (2.981, .947),
                            (3.097, .917), (3.201, .807)], SHELL, n=7, caps=True)
    # The raised rain cap ends just ahead of the upper glass. Its front
    # edge stays tangent to the pressure collar below, clear of the salon.
    with place((0, 0, 9.371)):
        loft(1.292, .216, [(3.081, .915), (3.127, .997), (3.264, .991),
                            (3.343, .925), (3.411, .787), (3.458, .625)], GLAZE, n=7,
             caps=True, depth=.638)
    for side in SIDES:
        for x in (.977, 2.591):
            with place((side*x, 3.275, 25.478)):
                rounded((0, .081, 0), (1.393, .171, 1.397), IRON, ALLOY, .201, .04)
                rounded((0, .188, 0), (1.287, .072, 1.268), PETROL, ENAMEL, .184, .032)
                for j in range(7):
                    box((0, .231, (j-3)*.147), (.961, .077, .086), GUN, ALLOY, .019)


def _mullion(x, z, angle, width):
    # Window fillets are painted enamel castings with a copper bead on the outside.
    with place((x, 0, z), yaw(angle)):
        points = [(0, h, r) for h, r in WINDOW]
        tube(points, [width*s for s in (1.72, 1.28, 1., 1., 1., 1., 1.29, 1.94)],
             DARK, ENAMEL, 8)
        tube([(0, y, r+width*.955) for y, r in WINDOW], .018, COPPER, ALLOY, 6)
        for side in SIDES:
            p = [(0, 5., 2.266), (0, 5.16, 2.231), (.046*side, 5.293, 2.191),
                 (.122*side, 5.398, 2.147), (.211*side, 5.475, 2.113),
                 (.337*side, 5.514, 2.092), (.461*side, 5.535, 2.086)]
            tube(p, width*.856, PETROL, ENAMEL, 7)
        bolt((0, 5.467, 2.178), Z, .039)


def _windows():
    # Lower shadow joint and continuous light-alloy shelf.
    loft(A, B, [(3.079, 1.761, .69), (3.117, 2.113), (3.195, 2.282),
                (3.231, 2.393), (3.341, 2.419)], SHELL, n=10, caps=True)
    loft(A, B, [(3.209, 2.354), (3.248, 2.431), (3.314, 2.462),
                (3.388, 2.454), (3.421, 2.389), (3.426, 2.334)], PETROL, n=10)
    loft(A, B, [(3.22, 2.384), (3.241, 2.451), (3.273, 2.467),
                (3.288, 2.458)], BRASS, ALLOY, 10)
    loft(A, B, WINDOW, "b0c4bf", GLASS, 12)
    loft(A, B, [(5.511, 2.051), (5.511, 2.124), (5.555, 2.175),
                (5.607, 2.174), (5.617, 2.145)], DARK, ALLOY, 10)
    loft(A, B, [(5.486, 2.109), (5.507, 2.152), (5.534, 2.166),
                (5.548, 2.139)], BRASS, ALLOY, 10)
    for side in SIDES:
        # Centre each telescope on a clear pane.
        for i in (-3, -1, 1, 3):
            _mullion(i*A/5, B*side, 0 if side > 0 else pi, .046)
        for i in (-3, -1, 1, 3):
            _mullion(side*A, i*B/5, side*pi/2, .052)
        for end in SIDES:
            for angle in (0, pi/4, pi/2):
                a = angle if end == 1 else pi-angle
                _mullion(side*A, end*B, side*a, .064 if angle != pi/4 else .038)
    # A waist-high rail inside the windows helps read their curvature.
    rim = [(x+2.187*u, 3.899, z+2.187*v) for x, z, u, v in plan(A, B, 10)]
    tube(rim+[rim[0]], .028, BRASS, ALLOY, 6, closed=True)
    for x, z, u, v in plan(A, B, 2):
        cyl((x+u*2.187, 3.256, z+v*2.187), (x+u*2.187, 3.981, z+v*2.187),
            .025, COPPER, ALLOY, 6)


def _roof():
    loft(A, B, [(5.575, 2.085), (5.576, 2.309), (5.614, 2.379),
                (5.674, 2.381), (5.697, 2.324)], COPPER, ALLOY, 10)
    loft(A, B, ROOF, PETROL, n=12, caps=True)
    loft(A, B, [(5.692, 2.349), (5.714, 2.387), (5.754, 2.384), (5.771, 2.328)],
         EDGE, ALLOY, 12)
    # Seam beads follow the compound curvature of the roof armour.
    for side in SIDES:
        for i in range(-2, 3):
            z, x = i*B/2, i*A/2
            tube([(side*(A+r), y+.006, z) for y, r, _ in ROOF], .018, EDGE, ALLOY, 5)
            tube([(x, y+.006, side*(B+r)) for y, r, _ in ROOF], .018, EDGE, ALLOY, 5)
        for end in SIDES:
            a = pi/4 if end == 1 else 3*pi/4
            tube([(side*(A+r*sin(a)), y+.006, B*end + r*cos(a)) for y, r, _ in ROOF],
                 .018, EDGE, ALLOY, 5)
        for x in (-2.641, -.836, 2.711):
            with place((x, 5.856, side*(B+2.291)), yaw(pi if side > 0 else 0)):
                face(O, .916, .135, .118, DARK, ENAMEL)
                face((0, -.011, -.047), .857, .083, .065, COPPER, ALLOY)
                face((0, -.011, -.089), .642, .043, .026, HONEY, LIGHT, .021)
        for i in range(19):
            bolt(((i-9)*.381, 5.771, side*(B+2.36)), (0, 0, side), .026, BRASS)
        for i in range(6):
            with place((side*(A+2.302), 5.846, i*1.564-3.917), yaw(-side*pi/2)):
                face(O, .941, .162, .127, DARK, ALLOY)
                face((0, 0, -.071), .671, .05, .048, BRASS, ALLOY)
                if i % 2 == 0:
                    face((0, 0, -.103), .573, .029, .021, HONEY, LIGHT)
        for j in range(3):
            # Rounded pressure access hatches with hold-downs and louvres.
            with place((side*2.973, 6.558, -2.842 + j*3.06)):
                turn(O, [(0, .814), (.092, .802), (.164, .737), (.179, .601)], GUN, ALLOY, 20)
                turn(O, [(.151, .639), (.197, .627), (.219, .572)], EDGE, ENAMEL, 20)
                for i in range(7):
                    a = tau*i/7
                    bolt((.675*cos(a), .171, .675*sin(a)), r=.049)
                for i in range(5):
                    box((0, .228, (i-2)*.147), (.786, .027, .083), DARK, ALLOY, .009)
        for i in (0, 1):
            with place((side*(3.244+i*.467), 6.544, 3.726-i*.228)):
                turn(O, [(-.097, .262), (.122, .262), (.167, .23), (.301, .195),
                         (.356, .16)], GUN, ALLOY, 16)
                turn(O, [(.285, .117), (.399, .119), (.471, .056), (1.012, .045),
                         (1.048, .031), (1.751-i*.464, .011)], COPPER, ALLOY, 10)
                hoop((0, .337, 0), .17, .019, BRASS, ALLOY, 16, 5)
                ell((0, 1.015, 0), (.043, .094, .043), BRASS, ALLOY, 8, 5)


def _lantern():
    """Single honey-glass signal over the port. Its crown is the skyline."""
    turn(O, [(0, 1.495), (.113, 1.418), (.172, 1.337), (.222, 1.092), (.277, .944)],
         GUN, ALLOY, 40)
    for i in range(16):
        with place(B=yaw(tau*i/16)):
            bolt((0, .178, 1.237), Y, .057, BRASS)
    turn(O, [(.149, 1.043), (.218, 1.062), (.292, 1.013), (.343, .878),
             (.39, .759), (.457, .688), (.744, .631), (.843, .687),
             (.961, .836), (1.045, .921), (1.081, .893)], COPPER, ALLOY, 48)
    for y, r in ((.273, 1.057), (.464, .682), (.747, .653), (.957, .857)):
        hoop((0, y, 0), r, .032, BRASS, ALLOY, 40)
    turn(O, [(1.021, .964), (1.057, 1.042), (1.163, 1.049), (1.204, .996),
             (1.258, .858)], BRASS, ALLOY, 48)
    hoop((0, 1.091, 0), 1.056, .035, BURNISHED, ALLOY, 40)
    glass = [(1.206, .717), (1.302, .801), (1.618, .87), (1.948, .895),
             (2.285, .878), (2.598, .802), (2.714, .735)]
    turn(O, [(y, r, 1-abs(y-1.95)*.205) for y, r in glass], CREAM, LIGHT, 48)
    for j in range(14):
        with place(B=yaw(j*tau/14)):
            tube([(0, y, r+.014) for y, r in glass], .031, BURNISHED, ALLOY)
            for y in (1.137, 2.719):
                bolt((0, y, 1.045 if y < 2 else .972), Z, .047, BRASS)
    hoop((0, 1.948, 0), .911, .028, COPPER, ALLOY, 48)
    turn(O, [(2.621, .837), (2.669, .966), (2.729, .99), (2.783, .954),
             (2.809, .811)], BRASS, ALLOY, 48)
    dome = [(2.73, .787), (2.819, .808), (2.964, .756), (3.116, .662),
            (3.248, .498), (3.328, .343), (3.382, .185)]
    turn(O, dome, COPPER, ALLOY, 48)
    for j in range(8):
        with place(B=yaw(tau*j/8)):
            tube([(0, y, r+.004) for y, r in dome], .013, BRASS, ALLOY, 6)
    turn(O, [(3.331, .272), (3.4, .185), (3.461, .09), (3.787, .063),
             (4.439, .015)], BRASS, ALLOY, 16)
    ell((0, 3.758, 0), (.224, .211, .224), COPPER, ALLOY, 20, 12)
    hoop((0, 3.757, 0), .223, .012, BRASS, ALLOY, 20, 5)


def pilot_house():
    _hull()
    with place(UPPER):
        _windows()
        _roof()
    with place((.721, 6.551, 13.278)):
        _lantern()
