# SPDX-License-Identifier: GPL-3.0-or-later
"""Cargo gantry and the fuel-transfer installation beyond the starboard windows."""
from math import cos, pi, sin

from foundry import (
    ALLOY, ENAMEL, FLOOR, LIGHT, LIT, WOOD, O, Z, beam, box, cyl, hoop, pitch,
    place, roll, rounded, shade, tube, turn, yaw,
)
from .apron import _rail, _truss
from .sections import (
    BRASS, BURNISHED, COPPER, DARK, EDGE, GUN, HONEY, IRON,
    MINT, PETROL, RUBBER, SHELL, SIDES, bolt, face,
)


def _plinth():
    # A freight apron sharing the aft pressure deck's spines. The front edge
    # begins a full metre aft of the departing ferry's swept volume.
    rounded((9.021, -.518, 17.471), (10.02, .463, 8.014), IRON, ENAMEL, 1.074, .124, 6)
    rounded((9.021, -.317, 17.471), (10.213, .119, 8.159), COPPER, ALLOY, 1.149, .036, 6)
    rounded((9.021, -.169, 17.471), (10.175, .241, 8.117), GUN, FLOOR, 1.115, .067, 6)
    for j in range(6):
        x = 5.347 + 1.494*j
        for side in SIDES:
            z = 17.46 - 3.95*side
            face((x, -.513, z), 1.198, .237, .196, PETROL, ENAMEL, .077, .033, 2)
            if j % 2:
                face((x, -.521, z-.1*side), .631, .073, .071, HONEY, LIGHT, .035, .011, 2)
            else:
                for i in range(4):
                    box((x-.381+i*.251, -.476, z-.107*side), (.079, .217, .054),
                        BURNISHED, ALLOY, 0)
        for i in range(5):
            z = 14.617 + 1.431*i
            box((x, -.041, z), (1.468, .021, 1.408), shade(GUN, 1.+(i+j)%3*.033), FLOOR, 0)
    # Twin trolley tracks and an apron along the no-step line.
    for z in (14.141, 15.481, 19.733, 20.961):
        box((9.751, -.014, z), (6.806, .049, .071), BURNISHED, ALLOY, .009)
        for x in (7.031, 10.221, 12.644):
            box((x, .016, z), (.226, .045, .214), GUN, ALLOY, .009)
    _rail([(x, 13.676) for x in (4.319, 5.721, 7.123, 8.525, 9.927, 11.33, 12.734)], [1, 6])
    _rail([(x, 21.301) for x in (4.317, 6.019, 7.72, 9.42, 11.12, 12.82)], [2, 5])
    for z in (14.088, 17.471, 20.843):
        p = (3.291, -2.641, z)
        q = (9.219, -1.898, z)
        _truss(p, q)
        _truss(q, (13.763, -.577, z))
        for i in range(3):
            _truss(p if not i else q, (5.017 + i*2.923, -.633, z))
        _truss(p, (7.048, -.655, z))
        box(q, (.448, .446, .42), IRON, ALLOY, .04)
        bolt((q[0], q[1], z-.214), (0, 0, -1), .064, BRASS)
    for x in (6.11, 11.266):
        with place((x, 0, 17.441)):
            turn(O, [(-1.636, .615), (-1.545, .84), (-1.247, .92), (-.624, 1.065)], GUN, ALLOY)
            turn(O, [(-1.687, .63), (-1.637, .692), (-1.597, .643)], HONEY, LIT)


def _fuel_pod():
    """Pressure vessel in four saddle clamps with insulated pipework."""
    turn(O, [(-.047, .76), (.013, .876), (.089, .921), (.209, .84), (.241, .674)],
         IRON, ALLOY, 24)
    turn(O, [(.168, .52), (.213, .653), (.346, .76), (.538, .802),
             (1.849, .802), (2.114, .771), (2.263, .693), (2.392, .529),
             (2.469, .303)], "cd8651", ALLOY, 28)
    for y in (.471, 1.929):
        turn(O, [(y-.157, .781), (y-.121, .841), (y+.127, .841),
                 (y+.159, .78)], PETROL, ENAMEL, 28, False)
        turn(O, [(y-.032, .836), (y-.025, .85), (y+.026, .85),
                 (y+.033, .834)], MINT, LIT, 28, False)
    turn(O, [(2.411, .35), (2.449, .375), (2.521, .379), (2.572, .247),
             (2.693, .197)], GUN, ALLOY, 16)
    turn(O, [(2.653, .178), (2.707, .23), (2.75, .182)], BRASS, ALLOY, 16)
    for j in range(4):
        with place(B=yaw(j*pi/2)):
            box((0, .489, .838), (.118, .862, .11), GUN, ALLOY, .018)
            box((0, .318, .889), (.192, .31, .117), IRON, ALLOY, .021)
            bolt((0, .324, .948), Z, .042)
            face((0, 1.507, .808), .295, .395, .096, SHELL, ENAMEL, .051, .011, 2)
            face((0, 1.516, .872), .209, .158, .056, DARK, ENAMEL, .024, .01, 2)
            for x in (-.06, 0, .06):
                box((x, 1.52, .903), (.022, .091, .016), HONEY, LIT, 0)
    # Service return hose loops down past the inspection glazing, leaving
    # the centre of the window clear. The pipe terminates at a real wall flange.
    tube([(0, 2.612, 0), (-.817, 2.612, 0), (-1.068, 2.521, 0), (-1.244, 2.294, 0),
          (-1.311, 1.359, 0), (-1.397, .951, 0), (-1.481, .779, 0),
          (-1.772, .53, 0), (-2.754, .387, 0)], .079, "408e86", ENAMEL, 9)
    for a, b in ((-.264, -.438), (-.666, -.797)):
        cyl((a, 2.611, 0), (b, 2.611, 0), .12, BRASS, ALLOY)
    cyl((-2.609, .398, 0), (-2.803, .398, 0), .187, COPPER, ALLOY)
    tube([(.687, .91, 0), (.97, .87, 0), (1.05, .68, 0), (1.075, -.069, 0)],
         .074, BURNISHED, ALLOY)


def _freight(p, size, color, framed=False):
    with place(p):
        w, h, d = size
        box(O, size, color, WOOD, .052)
        for s in SIDES:
            for z in (-d*.5, d*.5):
                box((s*w*.313, 0, z), (.088, h+.051, .041), BURNISHED, ALLOY, .009)
                box((0, s*h*.413, z), (w+.024, .059, .056), IRON, ALLOY, .009)
            for x in (-w*.5, w*.5):
                box((x, s*h*.413, 0), (.05, .059, d+.043), IRON, ALLOY, .009)
            box((s*w*.313, 0, 0), (.088, h+.048, d+.036), COPPER, ALLOY, .01)
        box((0, .056, -d*.5-.007), (.223, .161, .026), SHELL, ENAMEL, .005)
        if framed:
            for sign in SIDES:
                for z in (-d*.51, d*.51):
                    box((sign*w*.47, 0, z), (.071, h+.057, .091), DARK, ALLOY, .009)
                    beam((sign*w*.464, -.412*h, z), (sign*w*.114, .412*h, z),
                         .047, .061, GUN, ALLOY, .01)
                for y in (-.281, .304):
                    box((sign*w*.469, y, 0), (.082, .048, d+.046), GUN, ALLOY, .007)


def _bearing(p, r):
    with place(p, pitch(pi/2)):
        turn(O, [(-.304, r*.79), (-.231, r), (.203, r), (.271, r*.914),
                 (.31, r*.79)], GUN, ALLOY, 16)
        for side in SIDES:
            cyl((0, side*.281, 0), (0, side*.387, 0), r*.70, PETROL, ENAMEL, 16)
            cyl((0, side*.382, 0), (0, side*.405, 0), r*.337, COPPER, ALLOY, 10)
            bolt((0, side*.406, 0), (0, side, 0), r*.205, BRASS)


def _derrick():
    # A short slewing pedestal on the freight winch house.
    rounded((0, .127, 0), (3.243, .364, 2.991), IRON, ALLOY, .307, .056)
    rounded((0, 1.046, 0), (3.073, 1.778, 2.874), GUN, ENAMEL, .373, .104)
    rounded((0, 1.95, 0), (3.229, .208, 3.032), PETROL, ENAMEL, .402, .071)
    for s in SIDES:
        x = s*.689
        face((x, 1.175, -1.408), 1.161, 1.224, .24, EDGE, ALLOY, .136, .027)
        face((x, 1.187, -1.523), 1.021, 1.036, .078, DARK, ENAMEL, .117, .027)
        for y in (.763, .935, 1.105, 1.278, 1.449):
            box((x, y, -1.589), (.857, .079, .121), GUN, ALLOY, .018)
        box((x, 1.591, -1.568), (.669, .071, .046), HONEY, LIT, .013)
        with place((1.48*s, 1.067, 0), yaw(-s*pi/2)):
            face(O, 1.917, 1.423, .166, RUBBER, ENAMEL, .177, .042)
            face((0, 0, -.081), 1.748, 1.281, .134, GUN, ENAMEL, .144, .037)
            box((.612, .331, -.206), (.184, .461, .159), BURNISHED, ALLOY, .041)
    turn(O, [(2.034, 1.043), (2.139, 1.071), (2.275, .919), (2.319, .603)], GUN, ALLOY, 24)
    turn(O, [(2.217, .812), (2.325, .811), (2.401, .606), (2.731, .463),
             (3.588, .282), (3.809, .321)], PETROL, ENAMEL, 16)
    for y, r in ((2.393, .645), (2.674, .534), (3.526, .344)):
        hoop((0, y, 0), r, .048, BRASS, ALLOY, 16)
    # Boom, articulated ram, running cable and two sheaves.
    boom, angle, pivot = 4.187, .246, 3.819
    tip = (boom*cos(angle), pivot+boom*sin(angle), 0)
    with place((0, pivot, 0), roll(angle)):
        box((boom*.5, 0, 0), (boom, .33, .393), SHELL, ENAMEL, .048)
        box((boom*.5, -.172, 0), (boom, .107, .422), COPPER, ALLOY, .026)
        box((boom*.5, .159, 0), (boom, .042, .426), GUN, ALLOY, .018)
        # A recessed work lamp picks out the lifting slings against the sky.
        rounded((boom-.317, -.258, 0), (.476, .142, .329), PETROL, ENAMEL, .091, .026, 2)
        rounded((boom-.317, -.338, 0), (.323, .051, .231), HONEY, LIGHT, .084, .019, 2)
        for j in range(1, 5):
            x = boom*j/5
            box((x, 0, 0), (.108, .462, .467), BURNISHED, ALLOY, .023)
            bolt((x, 0, -.236), (0, 0, -1), .039)
        for s in SIDES:
            cyl((0, .324, s*.113), (boom, .257, s*.113), .019, GUN, ALLOY, 7)
            cyl((.081, -1.291, .207*s), (1.018, -.647, .207*s), .084, GUN, ALLOY, 9)
            cyl((.978, -.669, .207*s), (1.708, -.177, .207*s), .051, BRASS, ALLOY, 8)
        _bearing(O, .41)
        _bearing((boom, 0, 0), .317)
    # Secured load and four lifting slings, above the trolley rails.
    with place((tip[0], 0, 0)):
        for s in SIDES:
            cyl((s*.19, tip[1], 0), (s*.046, 3.83, 0), .02, DARK, ALLOY, 6)
            for z in (-.399, .399):
                cyl((s*.062, 3.821, 0), (s*.632, 2.979, z), .019, BURNISHED, ALLOY, 6)
        _bearing((0, 3.853, 0), .112)
        _freight((0, 2.583, 0), (1.387, .84, .861), "b9895b", True)


def siding():
    _plinth()
    for z in (15.8, 18.6):
        with place((6.9, 0, z)):
            _fuel_pod()
    with place((9.616, 0, 17.688), yaw(.139)):
        _derrick()
    for j, (x, z, a, stacked) in enumerate((
        (8.566, 14.846, .132, True), (9.572, 14.937, -.131, False),
        (10.611, 15.06, .241, False), (11.208, 19.955, .08, True),
        (12.163, 19.799, -.17, True), (7.989, 19.919, -.21, False),
    )):
        with place((x, 0, z), yaw(a)):
            _freight((0, .324, 0), (.79, .672, .711), "a46636" if j % 2 else "985d31")
            if stacked:
                _freight((0, 1., 0), (.774, .624, .683), "bc8149")
