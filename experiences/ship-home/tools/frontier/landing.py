# SPDX-License-Identifier: GPL-3.0-or-later
"""The shared landing extension and the recoverable survey instrument."""
from kit import *  # noqa: F401, F403


def edge(z):
    # The host apron is a nine-metre disc at (-7.5, 0, 0). Leave a shadow
    # joint between the curved sill and its landing lights.
    return sqrt(81-z*z)-7.5+.009


def floorboard(z, end, x, width, color):
    m = meshes[DECK]
    u, v = rr(0, 2), rr(0, 2)
    def strip(ax, bx, al, bl, height, normal, shade_factor):
        points = [(ax, height, z), (bx, height, end), (bl, height, end), (al, height, z)]
        m.quad(*(m.vertex(p, normal, shade(color, shade_factor),
                          p[0]*.251+u, p[2]*.58+v) for p in points))
    a, b = x if isinstance(x, tuple) else (x, x)
    strip(a, b, width, width, 0., Y, 1.)
    strip(a, b, width, width, -.094, scale(Y, -1), .67)
    p = [(a, 0, z), (b, 0, end), (width, 0, end), (width, 0, z)]
    for i in range(4):
        left, right = p[i], p[(i+1) % 4]
        panel(left, right, madd(right, Y, -.094), madd(left, Y, -.094),
              shade(color, .65), WOOD, cross(sub(right, left), Y))


def flex_joint(z, end, number):
    # The actual dial radius is 8.79 m. Carry the gasket 38 mm under
    # its polygonal skirt. Even the deepest recess stays above the
    # -28 mm ground datum, below the bronze sill and the walking plane.
    def strip(r0, r1, y0, y1, tone, finish):
        def at(r, y, v):
            return (sqrt(r*r-v*v)-7.5, y, v)
        panel(at(r0, y0, z), at(r0, y0, end), at(r1, y1, end),
              at(r1, y1, z), tone, finish)
    strip(8.752, 8.83, -.012, -.009, INK, ENAMEL)
    strip(8.83, 8.86, -.009, -.006, COPPER, ALLOY)
    strip(8.86, 8.90, -.006, -.016, SHADOW, ENAMEL)
    strip(8.90, 9.036, -.016, -.011, IRON if number % 4 else INK, ENAMEL)


def drainage():
    # Recess the channels in the two outermost planks. The full section
    # stays inside the same 11 by 9 metre collision envelope.
    for side in SIDES:
        for i in range(8):
            x = .32 + i*1.315
            end = x+1.315
            def strip(z0, z1, y0, y1, tone, finish):
                panel((x, y0, z0*side), (end, y0, z0*side),
                      (end, y1, z1*side), (x, y1, z1*side), tone, finish)
            strip(4.397, 4.432, -.003, -.007, IRON if i % 2 else INK, ENAMEL)
            strip(4.432, 4.458, -.007, -.019, SHADOW, ENAMEL)
            strip(4.458, 4.477, -.019, -.005, COPPER, ALLOY)
            strip(4.477, 4.500, -.005, -.069, INK, ENAMEL)


def extension():
    # Cut planks butt against an arced bronze band.
    drainage()
    for i in range(36):
        z = -4.5 + i*.25
        end = z+.25
        flex_joint(z, end, i)
        edge0, edge1 = edge(z), edge(end)
        mid = (z+end)/2
        a, b = (edge0+.136, edge1+.136)
        color = choose(["c78657", "c17c50", "b67650", "cf8b54", "c48559"])
        start, stop = max(-4.401, z+.004), min(4.401, end-.004)
        # Keep adjacent sawn ends in line with the same straight chord
        # as the brass band, including the two shortened edge planks.
        slope = (b-a)*4
        floorboard(start, stop, (a+.003+(start-z)*slope, b+.003+(stop-end)*slope), 10.84, color)
        box(((10.84+min(a, b))*.5, -.144, mid),
            (10.84-min(a, b), .099, .25), SHADOW, ENAMEL, 0)
        for offset, width, level, c in [(0, .135, -.004, BRASS), (.022, .032, -.002, INK)]:
            left, right = edge0+offset, edge1+offset
            panel((left, level, z), (right, level, end),
                  (right+width, level, end), (left+width, level, z), c, ALLOY)
        for x in [a+.072, 10.755]:
            face((x, 0, mid), Y, .022, BRASS, ALLOY, 6, .004)
        if i % 2 == 0:
            for x in (3.84, 7.44):
                face((x, 0, mid), Y, .014, COPPER, ALLOY, 6, .003)
    # The undercarriage is visible from the air. Deep stringers and a pair
    # of A-frames at each side anchor the service edge to the island.
    box((10.92, -.15, 0), (.16, .30, 9), INK, ENAMEL, .017)
    for s in SIDES:
        box((5.69, -.223, 4.43*s), (10.59, .277, .138), INK, ENAMEL, .014)
        box((5.69, -.139, 4.486*s), (10.59, .047, .028), WHITE, STRIPE, .007)
    for x in (1.92, 6.00, 10.18):
        box((x, -.31, 0), (.266, .24, 8.72), IRON, ENAMEL, .017)
        for s in SIDES:
            foot = (x, -3.27, 3.83*s)
            with place(foot):
                turn(O, [(0, .286), (.086, .311), (.22, .246), (.32, .179),
                         (1.51, .179), (1.53, .226), (2.91, .226)], IRON, ALLOY, 10)
                for y in (.36, 1.61, 2.66):
                    socket((0, y, 0), .253, .103, COPPER, ALLOY)
                beam((0, 1.62, 0), (0, 2.86, -s*2.14), .172, .183, INK, ENAMEL)
                if x < 10:
                    beam((.14, 1.91, 0), (2.09, 2.97, 0), .146, .182, CEDAR)
                if x > 2:
                    beam((-.14, 1.91, 0), (-2., 2.97, 0), .146, .182, CEDAR)
    for z in (-3.83, 0., 3.83):
        box((6.22, -.279, z), (9.19, .175, .208), CEDAR, WOOD)
    # Inlaid lane markers, flush with the walking surface.
    for s in SIDES:
        for i in range(4):
            x = 1.92+.63*i
            box((x, .0025, s*1.16), (.53, .005, .076), BRASS, ALLOY, 0)
            box((x-.085, .006, s*1.16), (.312, .003, .039), IVORY, ENAMEL, 0)
        for x in [2.18, 2.53]:
            panel((x-.13, .004, s*.22), (x+.039, .004, 0), (x+.097, .004, 0), (x-.072, .004, s*.22), IVORY, ENAMEL)


def guardrail():
    def fence(a, b, intervals):
        for i in range(intervals+1):
            p = mix(a, b, i/intervals)
            if i < intervals:
                q = mix(a, b, (i+1)/intervals)
                beam(add(p, (0, .743, 0)), add(q, (0, .743, 0)), .068, .078, TEAK)
                tube([add(mix(p, q, t/6), (0, .44-.126*sin(pi*t/6), 0))
                      for t in range(7)], .024, ROPE, CORD, 5)
            if i < intervals or b[0] < 10:
                seat(p, .79, .045)
                socket(add(p, (0, .776, 0)), .071, .053, BRASS, ALLOY)

    for side in SIDES:
        fence((1.22, 0, 4.39*side), (10.9, 0, 4.39*side), 6)
    fence((10.9, 0, -4.39), (10.9, 0, 4.39), 5)
    seat((10.9, 0, 4.39), .79, .045)
    socket((10.9, .776, 4.39), .071, .053, BRASS, ALLOY)
    for side in SIDES:
        lantern((1.22, .941, 4.39*side), .614)
        for x in [2.24, 8.67]:
            box((x, -.214, side*4.494), (.568, .071, .012), MILK, LIGHT, .003)


def beacon():
    # Instrument local −Z is forward. At +90 degrees yaw this faces the pad.
    for i in range(3):
        with place(O, yaw(tau*i/3)):
            foot = (0, 0, .41)
            socket(foot, .083, .038, SHADOW)
            socket(add(foot, (0, .038, 0)), .062, .039, COPPER, ALLOY)
            a, b = (0, .077, .41), (0, .751, .072)
            cyl(a, b, .031, IRON, ALLOY, 8)
            cyl(mix(a, b, .2), mix(a, b, .92), .049, "ffae4a", ENAMEL, 10)
            for t in [.14, .65, .92]:
                cyl(mix(a, b, t), mix(a, b, t+.066), .052, INK, ENAMEL, 10)
            beam((0, .36, .049), mix(a, b, .24), .025, .036, COPPER, ALLOY, .004)
    cyl((0, .295, 0), (0, .86, 0), .079, IRON, ALLOY, 10)
    socket((0, .323, 0), .087, .075, INK)
    socket((0, .603, 0), .129, .176, INK)
    socket((0, .669, 0), .134, .033, MINT, LIGHT)
    # Gimballed field terminal with a recessed scope, knobs and bumper.
    with place((0, 1.027, -.092), pitch(.241)):
        rounded(O, (.702, .473, .286), "ef9641", ENAMEL, .071, .045, 3)
        box((0, 0, -.145), (.651, .42, .056), IVORY, ENAMEL, .022)
        box((0, .018, -.169), (.598, .323, .047), INK, ENAMEL, .021)
        box((-.052, .026, -.196), (.437, .25, .013), "08374a", RADAR, .006)
        with place((-.091, .025, -.207), pitch(-pi/2)):
            for r in [.094, .063]:
                hoop(O, r, .004, MINT, GLOW, 24, 4)
            face((-.028, .003, .027), Y, .012, MILK, LIGHT)
            face((.051, .003, -.038), Y, .008, MINT, LIGHT)
        for i in range(6):
            box((.035+i*.018, -.026, -.205), (.009, .021+.09*sin(i*.64), .007),
                MINT, GLOW, 0)
        for i in range(4):
            box((.239, -.068+i*.066, -.196), (.053, .028, .015),
                MINT if i > 0 else MILK, GLOW, .004)
        for s in SIDES:
            face((.256*s, -.171, -.175), scale(Z, -1), .031, BRASS, ALLOY, 10, .022)
            face((.349*s, 0, 0), scale(X, s), .074, INK, ENAMEL, 10, .032)
            face((.381*s, 0, 0), scale(X, s), .044, BRASS, ALLOY, 10, .01)
        for i in range(5):
            box((-.086+i*.043, -.171, -.179), (.026, .017, .019), IRON, ENAMEL, .003)
    # Power loop and telescoping, opal-headed signalling mast.
    tube([(.206, .839, .01), (.237, .68, .018), (.167, .58, .05),
          (.121, .652, .162), (.049, .813, .142)], .017, INK, CORD, 7)
    cyl((0, .741, .128), (0, 1.588, .128), .041, INK, ALLOY, 10)
    for y, r in [(.777, .091), (1.303, .074), (1.467, .111)]:
        socket((0, y, .128), r, .058, BRASS, ALLOY)
    for side in SIDES:
        tube([(.324*side, 1.03, .042), (.324*side, 1.239, .082),
              (.257*side, 1.331, .097), (0, 1.331, .128)], .023, IRON, ALLOY, 8)
    with place((0, 1.523, .128)):
        turn(O, [(0, .117), (.043, .142), (.195, .139), (.232, .11)], MINT, LENS, 12)
        for y in [.008, .218]:
            socket((0, y, 0), .155, .036, INK)
        socket((0, .255, 0), .103, .046, BRASS, ALLOY)
        hoop((0, .119, 0), .175, .014, MILK, LIGHT, 20)


def scanner():
    # Counterbalanced twin antenna on a brass bearing. Origin at spindle.
    cyl(O, (0, .071, 0), .046, COPPER, ALLOY, 10)
    for i in range(2):
        with place((0, .063, 0), yaw(pi*i)):
            beam(O, (.23, .038, 0), .041, .044, INK, ENAMEL, .007)
            with place((.224, .066, 0), roll(.46)):
                box(O, (.063, .179, .064), WHITE, HULL, .019)
                box((0, .074, 0), (.071, .04, .069), MILK, LIGHT, .009)
