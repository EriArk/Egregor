# SPDX-License-Identifier: GPL-3.0-or-later
"""Narrow-gauge porter, rotating transfer trays and the warehouse signal desk."""
from kit import *  # noqa: F401, F403

TABLE = 8.99
LINE = TABLE + .628
STOP = 2.885
HEIGHT = 3.55


def rail():
    # Rail-to-deck clearance is 3.42 m. The high rigging lies outside the
    # rider's full sweep. Sleeves and wheels run on the two bright flanges.
    for s in SIDES:
        x = LINE + .185*s
        box((x, HEIGHT, 0), (.063, .212, 8.584), INK, ENAMEL, .012)
        for y in [-.106, .106]:
            box((x, HEIGHT+y, 0), (.134, .046, 8.642), BRASS, ALLOY, .006)
        for i in range(9):
            box((x+.034*s, HEIGHT, i*.962-3.848), (.012, .069, .431),
                IVORY if i % 2 else "f79740", ENAMEL, 0)
    for i in range(15):
        box((LINE, HEIGHT, (i-7)*.583), (.318, .147, .091), IRON, ALLOY, .006)
    for s in SIDES:
        z = s*STOP
        with place((TABLE, 0, z)):
            turn(O, [(0, .78), (.089, .86), (.14, .86), (.286, .716),
                     (.52, .716), (.66, .915)], INK, ENAMEL, 16)
            socket((0, .13, 0), .846, .102, WHITE, HULL)
            cyl((0, .65, 0), (0, .69, 0), 1.061, BRASS, ALLOY, 20)
            for i in range(12):
                with place(O, yaw(tau*i/12)):
                    box((0, .392, .723), (.128, .203, .079), IVORY, ENAMEL, .012)
                    box((0, .396, .765), (.067, .095, .019), MINT, GLOW, .004)
        with place((LINE, 0, s*4.248)):
            socket(O, .148, .197, INK)
            cyl((0, .156, 0), (0, 4.583, 0), .102, WHITE, HULL, 10)
            for y in [.236, .892, 2.799, 3.314, 3.692, 4.382]:
                socket((0, y, 0), .134, .103, BRASS, ALLOY)
            for x in SIDES:
                beam((.057*x, 1.577, 0), (.468*x, 3.426, 0), .082, .088, INK, ENAMEL)
            box((0, 3.391, 0), (1.021, .105, .126), IRON, ALLOY)
            lantern((0, 4.729, 0), .894)
            with place(O, yaw(s*pi/2)):
                pennon((0, 4.23, 0), .924, .34)
            for u in SIDES:
                box((u*.196, HEIGHT, -.606*s), (.164, .339, .11), RED, ENAMEL, .016)
    # The festoon is tensioned between independent extensions behind the rail.
    # Its lowest point clears the motor and does not cross a flag.
    for s in SIDES:
        beam((LINE, 4.17, 4.248*s), (10.538, 4.53, 4.248*s), .059, .059, INK, ENAMEL)
        cyl((10.538, 4.532, 4.248*s), (10.538, 3.393, 4.248*s), .023, BRASS, ALLOY, 6)
        beam((LINE+.429, 3.391, s*4.248), (10.538, 3.391, s*4.248), .074, .071, INK, ENAMEL)
    festoon((10.538, 4.53, -4.248), (10.538, 4.53, 4.248), .681, 17)

    # The fitter stands on the outside of the swept disc, with no crossing
    # required to get from here to the counter or back to the landing pad.
    with place((6.538, 0, -2.324)):
        for s in SIDES:
            seat((s*.287, 0, 0), .518, .046)
        rounded((0, .545, 0), (.813, .13, .372), IVORY, ENAMEL, .068, .024, 2)
        box((.117, .628, 0), (.371, .05, .246), INK, ENAMEL)
        for i in range(4):
            box((.009+.067*i, .661, .036), (.036, .02, .124),
                MINT if i < 3 else MILK, GLOW, .004)
        socket((-.207, .608, 0), .061, .048, INK)
        tube([(.283, .499, .034), (.492, .277, .039), (.58, .052, .039),
              (1.317, .048, -.036), (1.78, .101, -.297)], .024, INK, CORD, 6)


def lever():
    # The shared pivot drives both the switch and the operator's grip.
    cyl(O, (0, .09, -.058), .016, BRASS, ALLOY, 7)
    ell((0, .09, -.058), (.043, .039, .043), RED, ENAMEL, 10, 5)


def turntable():
    # The table is flush at .84 m. Its two pads turn through the same half
    # revolution as the cases riding them, after the hoist has unlatched.
    cyl((0, .69, 0), (0, .836, 0), 1.192, IRON, ENAMEL, 24)
    hoop((0, .748, 0), 1.188, .023, BRASS, ALLOY, 24, 5)
    for i in range(12):
        with place(O, yaw(tau*i/12)):
            box((0, .797, 1.184), (.27, .044, .026), MILK, GLOW, .006)
    socket((0, .836, 0), .104, .042, BRASS, ALLOY)
    for s in SIDES:
        box((s*.628, .839, 0), (.906, .021, .959), INK, ENAMEL, .009)
        for z in SIDES:
            box((s*.628, .873, z*.488), (.676, .074, .048), WHITE, STRIPE, .007)


def carriage():
    # Origin at the track centre, +Z along travel. The open saddle wraps
    # the twin beams. Drive drums are above, lift and headlamps below.
    rounded((0, -.278, 0), (.966, .236, 1.287), WHITE, HULL, .116, .033, 3)
    rounded((0, -.404, 0), (.817, .045, 1.117), INK, ENAMEL, .086, .019, 2)
    for side in SIDES:
        x = side*.351
        box((x, .021, 0), (.127, .534, 1.168), IVORY, ENAMEL, .054)
        box((side*.422, .053, 0), (.036, .272, 1.063), INK, ENAMEL, .016)
        for z in SIDES:
            cyl((0, .23, z*.374), (x, .23, z*.374), .041, IRON, ALLOY, 9)
            cyl((.101*side, .232, z*.374), (.256*side, .232, z*.374),
                .103, SHADOW, ENAMEL, 12)
            face((x, .103, z*.372), scale(X, side), .15, IRON, ENAMEL, 10, .097)
            face((side*.448, .103, z*.372), scale(X, side), .081, BRASS, ALLOY, 10, .031)
            face((side*.483, .103, z*.372), scale(X, side), .04, MINT, GLOW)
            face((x, -.272, .637*z), scale(Z, z), .062, MILK, LIGHT, 10, .026)
        for j in range(3):
            box((side*.447, .044, .091*(j-1)), (.031, .132, .044), MINT, LIGHT, .01)
        box((.482*side, -.286, 0), (.024, .102, .967), IVORY, ENAMEL, .01)
    rounded((0, .385, 0), (.827, .112, .884), WHITE, STRIPE, .104, .032, 3)
    socket((0, .441, 0), .1, .087, INK)
    socket((0, .528, 0), .076, .081, "ff9a2e", LENS)


def reeving():
    # Unit-height ropes are scaled about the clamp, never the cargo.
    for x in SIDES:
        for z in SIDES:
            cyl((.32*x, 0, .363*z), (.32*x, 1, .363*z), .019, INK, CORD, 5)


def clamp():
    box((0, .052, 0), (.763, .104, .875), IVORY, ENAMEL, .029)
    for s in SIDES:
        box((s*.359, .093, 0), (.096, .108, .891), BRASS, ALLOY)
        for k in range(4):
            box((s*.407, .082, -.246+k*.164), (.014, .081, .083),
                INK, ENAMEL, .004)


def parcel():
    # A single shared shell, three dyes. Its lower skid rests at local Y=0.
    trunk(O, .754, .738, .875, WHITE, True)
    for s in SIDES:
        with place((s*.392, .252, 0), yaw(s*pi/2)):
            box((0, 0, 0), (.342, .169, .015), IVORY, ENAMEL, .005)
            for i in range(3):
                box((.069*(i-1), 0, .009), (.043, .091, .012), INK, ENAMEL, .001)
