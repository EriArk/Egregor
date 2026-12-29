# SPDX-License-Identifier: GPL-3.0-or-later
"""The same chair marks, bare planked table and service planes at every address."""
from math import atan2, cos, pi, sin, tau

from studio import (ALLOY, AMBER, BARK, BLACK, BRASS, CANVAS, CHESTNUT, COPPER, CREAM,
                    DYE, EMBERS, ENAMEL, FIRE, GOLD, HONEY, INK, IRON, LAGOON, MALT,
                    MILK, MINT, NEEDLE, O, OAK, PLAIN, RED, RUST, SIDES, SUN, TEAL, TICK,
                    TRADE, WOOD, Y, add, bar, beam, biconvex, bob, box, choose, cyl,
                    disc, ell, face, fern, hoop, meshes, potted, place, ring, roll,
                    rosette, rounded, rr, slab, spindle, tube, turn, yaw)


def board():
    # The elliptic rim and every slat end are generated from the same stations.
    # No upper-face overlap, decal or proud nails beneath a meal.
    m = meshes[WOOD]
    oak = ["c47b43", "ce8447", "cf8042", "d48a4a", "b96734"]
    for i in range(32):
        a, b = (pi*j/32 for j in (i, i+1))
        shade_id = int((1-cos((a+b)*.5))*5.5)
        seed = .37*shade_id
        color = oak[shade_id*3 % len(oak)]
        points = []
        for t, s in [(a, -1), (a, 1), (b, 1), (b, -1)]:
            x, z = 1.48*s*sin(t), .825*cos(t)
            points.append(m.vertex((x, .761, z), Y, color, .35*x+seed, .86*z-seed))
        m.quad(*points)
    turn(O, [(.624, .929), (.64, .968), (.674, .969), (.683, .939),
             (.704, .98), (.716, .988), (.746, .988), (.755, .998), (.761, 1.)],
         CHESTNUT, WOOD, 64, False, (1.48, .825))
    turn(O, [(.606, .897), (.636, .93)], BARK, WOOD, 32, True, (1.48, .825))
    for y, r, k in ((.655, .972, .007), (.697, .976, .011), (.731, .989, .008)):
        tube([(r*1.48*cos(j*tau/64), y, r*.825*sin(j*tau/64)) for j in range(65)],
             k, BRASS if k < .01 else OAK, ALLOY, 4, closed=True)
    for i in range(22):
        a = tau*i/22
        x, z = 1.434*sin(a), .801*cos(a)
        with place((x, .658, z), yaw(atan2(sin(a)/1.48, cos(a)/.825))):
            biconvex((0, 0, .002), .016, .024, GOLD)
    # Fluted urns spread onto flat, gilt-edged feet. Cross brace below the knees.
    for s in SIDES:
        with place((s*.782, 0, 0)):
            turn(O, [(0, .189), (.042, .213), (.097, .14), (.165, .173), (.245, .149),
                     (.378, .087), (.427, .105), (.47, .089), (.548, .17), (.632, .207)],
                 MALT, WOOD, 12)
            rounded((0, .044, 0), (.357, .088, .972), CHESTNUT, WOOD, .11, .022, 2)
            for y, r in ((.096, .151), (.418, .107), (.55, .172)):
                hoop((0, y, 0), r, .013, BRASS, ALLOY, 12, 4)
            for j in SIDES:
                beam((0, .123, j*.35), (0, .237, j*.08), .092, .107, MALT)
                beam((0, .445, j*.025), (0, .619, j*.44), .083, .104, OAK)
                box((0, .051, j*.414), (.354, .054, .093), BRASS, ALLOY, .012)
    box((0, .185, 0), (1.55, .104, .09), CHESTNUT)
    box((0, .568, 0), (1.95, .123, .177), MALT)


def chair():
    rounded((0, .373, .008), (.574, .065, .531), MALT, WOOD, .081, .012, 3)
    rounded((0, .418, .027), (.545, .064, .473), MILK, TRADE, .104, .023, 3)
    for s in SIDES:
        for j in SIDES:
            spindle((s*.21, 0, j*.19), .357, .045, CHESTNUT, 7)
        box((s*.203, .129, 0), (.037, .038, .4), MALT, WOOD, .007)
        box((0, .326, s*.204), (.477, .067, .057), CHESTNUT)
        # The top rail curves out, clear of a seated spine and hand path.
        tube([(s*.196, .348, -.262), (s*.203, .57, -.269),
              (s*.208, .88, -.276), (s*.198, .962, -.285)],
             [.037, .039, .029, .037], MALT, WOOD, 8)
        bob((s*.198, .957, -.287), .044, GOLD)
    box((0, .364, -.25), (.469, .079, .095), CHESTNUT)
    box((0, .157, 0), (.44, .041, .037), OAK, WOOD, .007)
    for i in range(-2, 3):
        beam((.061*i, .374, -.254), (.073*i, .854, -.292),
             .043, .028, OAK if i%2 else MALT, WOOD, .006)
    with place((0, .852, -.294), yaw(pi)):
        box(O, (.442, .126, .045), MILK, DYE, .013)
        for s in SIDES:
            biconvex((s*.109, 0, .025), .032, .048, CREAM)
        rosette((0, 0, .024), .061, 7)
    for y, r, color in ((.894, .032, MALT), (.924, .013, BRASS)):
        tube([(.212*s/5, y+.058*(1-(s/5)**2), -.292) for s in range(-5, 6)],
             r, color, WOOD if r>.02 else ALLOY, 6)


def supper():
    with place((0, 0, -1.38)):
        board()
        for s in SIDES:
            with place((1.90*s, 0, 0), yaw(-s*pi/2)):
                chair()


def pull(p, w):
    with place(p):
        for s in SIDES:
            disc((w*s*.5, 0, .018), .024, COPPER, depth=.027, n=9)
        tube([(-w*.5, 0, .02), (-w*.39, -.039, .042), (0, -.052, .057),
              (w*.39, -.039, .042), (w*.5, 0, .02)], .009, GOLD, ALLOY, 6)


def cupboard():
    box((0, .428, .585), (2.301, .756, 1.119), BARK, WOOD, .025)
    for s in SIDES:
        for i in range(3):
            with place((s*.764, .203+i*.214, 1.194)):
                box(O, (.639, .202, .073), MALT, WOOD, .013)
                box((0, .004, .042), (.56, .132, .024), MILK, DYE, .011)
                pull((0, .019, .054), .167)
        with place((s*.191, .424, 1.224)):
            box(O, (.362, .651, .084), OAK, WOOD)
            box((0, 0, .041), (.279, .568, .029), MALT, WOOD, .01)
            for j in SIDES:
                biconvex((0, j*.106, .059), .079, .103, MILK, DYE)
            disc((-.097*s, 0, .082), .031, GOLD, n=10)
        for x in (.403, 1.121):
            spindle((x*s, .039, 1.237), .748, .049, CHESTNUT, 8)
        # End-grain panels, fitted iron ventilation louvers, brass pins.
        with place((s*1.144, .417, .669), yaw(s*pi/2)):
            box(O, (1.10, .687, .056), MALT)
            box((0, 0, .032), (.967, .567, .024), CHESTNUT)
            for i in range(-2, 3):
                slab((0, .088*i, .048), (.802, .051, .024), OAK)
            for t in SIDES:
                for u in SIDES:
                    disc((t*.493, u*.302, .028), .022, BRASS, n=7)
    box((0, .049, .651), (2.362, .098, 1.222), CHESTNUT)
    box((0, .765, .658), (2.373, .072, 1.292), BRASS, ALLOY)
    # Entire x ±.375, z ±1.1 service rectangle sits on one uninterrupted board.
    rounded((0, .829, .644), (2.405, .112, 1.341), "dc9651", WOOD, .07, .014, 4)


def firebox():
    # The iron grate is genuinely open. The fire is behind the brass rails.
    box((0, .421, .498), (2.304, .816, .988), TEAL, ENAMEL, .03)
    box((0, .412, .984), (1.052, .557, .08), BLACK, PLAIN)
    for s in SIDES:
        with place((s*.847, 0, 1.097)):
            box((0, .419, 0), (.583, .758, .308), IRON, ALLOY, .029)
            for i in range(3):
                box((0, .208+.212*i, .16), (.456, .188, .04), MILK, DYE)
                disc((0, .207+.212*i, .194), .07, TEAL, depth=.014, n=10)
                rosette((0, .208+.212*i, .198), .063, 5)
            for u in SIDES:
                cyl((u*.249, .088, .166), (u*.249, .789, .166), .023, COPPER, ALLOY, 7)
        with place((s*1.14, .419, .594), yaw(s*pi/2)):
            box(O, (1.15, .713, .058), IRON, ALLOY)
            for j in SIDES:
                box((.272*j, 0, .029), (.5, .603, .042), TEAL, ENAMEL)
                for i in range(-2, 3):
                    slab((.272*j, i*.092, .055), (.399, .037, .017), INK, ALLOY)
    for y, h, c in ((.063, .126, IRON), (.164, .09, COPPER), (.679, .11, IRON), (.766, .086, BLACK)):
        box((0, y, 1.133), (2.33 if y<.099 else 1.15, h, .306), c, ALLOY)
    for i in range(-4, 5):
        x = i*.102
        ell((x, .236, 1.117+rr(-.05, .028)), (.107, .053, .087), "c53f18", EMBERS, 7, 4)
        h = rr(.14, .27)
        tube([(x, .228, 1.103), (x+.024, .239+h*.37, 1.123), (x-.015, .234+h*.73, 1.116),
              (x+.041, .243+h, 1.129)], [.053, .056, .033, .003], "ff8724", FIRE, 6)
        ell((x+.019, .311, 1.164), (.04, .071, .031), HONEY, FIRE, 6, 4)
    for i in range(-5, 6):
        cyl((i*.104, .163, 1.258), (i*.104, .67, 1.258), .011, IRON, ALLOY, 7)
    for y in (.271, .568):
        box((0, y, 1.261), (1.119, .035, .035), COPPER, ALLOY, .008)
    box((0, .416, 1.272), (.801, .028, .033), BRASS, ALLOY, .007)
    for s in SIDES:
        box((s*.531, .425, 1.232), (.059, .504, .137), BRASS, ALLOY, .018)
        for j in SIDES:
            disc((s*.526, .42+j*.207, 1.314), .021, GOLD, n=7)
    # Exact kettle support, one flush hob with .42 m all-round clearance.
    rounded((0, .803, .632), (2.404, .093, 1.366), COPPER, ALLOY, .077, .014, 3)
    rounded((0, .85, .637), (2.383, .043, 1.337), IRON, ENAMEL, .054, .011, 3)
    turn((0, 0, .88), [(.864, .352), (.875, .352), (.877, .335), (.885, .335)], BLACK, ALLOY, 40)
    hoop((0, .877, .88), .345, .006, "ff7024", EMBERS, 40, 4)
    for s in SIDES:
        for x in (.571, 1.082):
            for z in (.577, 1.202):
                bob((x*s, .869, z), .022, BRASS)
        # Flat side tiles anticipate the stove's hood, leaving the centre open.
        box((.842*s, .873, .846), (.401, .019, .576), TEAL, ENAMEL, .008)
        for x in range(-1, 2):
            slab((.842*s+.104*x, .884, .846), (.032, .005, .451), COPPER, ALLOY)


def dial(p, r, heat):
    with place(p):
        disc(O, r, INK, ENAMEL, .07, 24)
        disc((0, 0, .009), r*.922, "fff0be" if heat else TEAL, ENAMEL, .013, 24)
        ring((0, 0, .022), r*.974, .021, BRASS, n=24)
        for i in range(-6, 7):
            with place((0, 0, .017), roll(.31*i)):
                c = RED if i < -3 and heat else (IRON if heat else GOLD)
                slab((0, r*.722, .001), (.015 if i%2 else .024, r*(.138 if i%2 else .254), .014), c, ALLOY)
        face((0, -.42*r, .022), r*.668, .021, COPPER if heat else MINT, ALLOY)
        # Pivot projection is fixed in the wall plane at z=.80 in room space.
        mat = NEEDLE if heat else SUN
        bar((0, -.23*r, .038), (0, r*.749, .038), r*.092, .012, RED if heat else HONEY, mat)
        biconvex((0, .756*r, .041), r*.1, .119*r, RUST if heat else CREAM, mat)
        disc((0, 0, .067), .027, GOLD, depth=.035, n=10)


def fixture(s):
    with place((4.4*s, 0, .8), yaw(-s*pi/2)):
        if s < 0:
            firebox()
        else:
            cupboard()
        # The backsplash plane never intrudes on either reserve.
        box((0, 1.989, .034), (2.362, 2.267, .127), CHESTNUT)
        for j in range(-4, 5):
            for i in range(5):
                p = (j*.253, 1.003+i*.251, .114)
                color = choose(["a2d7be", "84beb2", "68afa4"]) if s<0 else choose(["ffc076", "f8d698"])
                box(p, (.247, .245, .059), color, ENAMEL, .011)
                if (j+i)%2 == 0:
                    with place(add(p, (0, 0, .031)), roll(pi/4)):
                        face(O, .133, .133, MILK, DYE)
        box((0, .926, .201), (2.367, .083, .303), OAK)
        for t in SIDES:
            for high in (0, 1):
                y = 1.04+.625*high
                p = (t*.982, y, .245)
                spindle(p, .619, .102, COPPER if s<0 else MALT, 8)
            box((t*1.007, 1.623, .158), (.301, 1.409, .154), BARK)
            box((t*.953, 2.217, .202), (.361, .102, .369), MALT)
        if s < 0:
            # Heat gauge with a real linkage to the iron range.
            box((0, 1.672, .182), (.729, .622, .113), TEAL, ENAMEL, .039)
            for t in SIDES:
                tube([(t*.781, .929, .236), (t*.781, 1.889, .236),
                      (t*.633, 2.037, .236), (t*.192, 2.037, .236),
                      (t*.192, 2.318, .236)], .041, COPPER, ALLOY, 9)
                for y in (1.06, 1.651, 1.823):
                    turn((t*.781, y, .236), [(0, .058), (.073, .058)], BRASS, ALLOY, 9)
                for j in range(3):
                    cyl((t*.452, 1.338+.194*j, .192), (t*.622, 1.338+.194*j, .192),
                        .022, BRASS, ALLOY, 7)
            dial((0, 1.665, .278), .283, True)
        else:
            # Daylight regulator. The pendulum and hands are separate vertex groups.
            box((0, 1.631, .181), (.646, 1.213, .173), BARK, WOOD, .032)
            box((0, 1.402, .257), (.449, .713, .072), TEAL, ENAMEL)
            dial((0, 1.852, .339), .258, False)
            box((0, 1.492, .32), (.018, .534, .022), GOLD, TICK, .004)
            disc((0, 1.259, .357), .079, AMBER, TICK, .048)
            disc((0, 1.259, .364), .048, HONEY, TICK, .017)
            for t in SIDES:
                box((.605*t, 1.279, .266), (.537, .068, .329), MALT)
                with place((t*.569, 1.31, .231)):
                    fern(potted(O, .106, .203, RED if t<0 else LAGOON), .218)
                box((.621*t, 1.927, .276), (.512, .071, .293), MALT)
                for j in range(4):
                    x = t*(.422+.084*j)
                    h = rr(.131, .241)
                    box((x, 1.96+h/2, .253), (.077, h, .187), choose([INK, RUST, MALT, TEAL]), CANVAS, .006)
                    slab((x, 2.007, .348), (.078, .016, .009), BRASS, ALLOY)
