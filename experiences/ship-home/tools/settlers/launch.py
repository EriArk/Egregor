# SPDX-License-Identifier: GPL-3.0-or-later
"""The field launch in metres. +Z exits through the pressure doors.

The hinge is 189 mm beyond the door frame. All travel, including the
compression of the four feet, is solved around these pivots by the film.
Frontier's baker joins finishes and computes two scales of local occlusion.
"""
from math import cos, pi, sin, tau
from pathlib import Path
import sys

from bake import bake
from kit import (
    O, X, Y, Z, ALLOY, CANVAS, ENAMEL, LEAF, LIGHT, WOOD, GLOW, HULL, LENS,
    RADAR, WINDOW, SIDES, WHITE, box, cyl, ell, hoop,
    meshes, panel, pitch, place, roll, rounded, tube, turn, yaw,
)

# Red ceramic petals and a gold caged light echo the escort's distant tender.
SEAL = "101e2c"
INK = "203545"
IRON = "53788b"
GLASS = "124969"
TEAL = "167477"
MILK = "ffe9c3"
IVORY = "fff2d7"
BRASS = "e6a35d"
SILVER = "bbdbdf"
COPPER = "ac562f"
HONEY = "ffb338"
MINT = "53ffe1"
DECK = .456
BOARD = 1.94


def plate(p, w, h, d, color, mat=ENAMEL, r=.08):
    """Rolled rectangular face, normal toward the ramp."""
    with place(p, pitch(pi / 2)):
        rounded(O, (w, d, h), color, mat, r, min(d * .28, .017), 3)


def port(p, r, mat=WINDOW, dye=GLASS):
    """Concentric gasket, bronze fillet, and a bulging lens."""
    with place(p, pitch(pi / 2)):
        turn(O, [(-.046, r*1.18), (.018, r*1.18), (.04, r)], SEAL, ENAMEL, 18)
        hoop((0, .043, 0), r, .018, BRASS, ALLOY, 20, 5)
        ell((0, .032, 0), (r*.94, .042, r*.94), dye, mat, 18, 6)


def crest(p, r, mat=ALLOY):
    """Twin gull wings embracing a rising sun, repeated on the field kit."""
    with place(p):
        ell((0, r*.3, 0), (r*.226, r*.226, .006), MILK, mat, 14, 6)
        for s in SIDES:
            panel((0, -.29*r, 0), (s*r, .44*r, 0), (s*.68*r, -.072*r, 0),
                  (0, -.59*r, 0), IVORY, mat, Z)
            panel((s*.36*r, .108*r, 0), (s*.96*r, .632*r, 0),
                  (s*.72*r, .54*r, 0), (s*.44*r, .25*r, 0), HONEY, mat, Z)


def cradle():
    """A sprung saucer floor, an open aisle, and the pilot's blister aft."""
    rounded((0, .302, -1.997), (2.505, .199, 3.861), SEAL, ENAMEL, .58, .079, 5)
    rounded((0, .37, -1.96), (2.74, .136, 3.921), BRASS, ALLOY, .51, .046, 5)
    rounded((0, .422, -1.96), (2.63, .067, 3.86), IRON, ENAMEL, .53, .03, 4)
    box((0, .421, -1.852), (1.418, .069, 3.70), INK, ENAMEL, .006)
    for s in SIDES:
        box((.598*s, DECK, -1.9), (.025, .002, 3.6), HONEY, GLOW, 0)
        # Three places on a curved bench facing the central aisle.
        with place((s*.979, 0, -1.946), yaw(-s*pi/2)):
            rounded((0, .558, 0), (2.51, .245, .431), INK, ENAMEL, .079, .02, 2)
            for k in range(3):
                x = (k-1)*.782
                rounded((x, .723, .022), (.743, .115, .462), COPPER, CANVAS, .071, .033, 2)
                plate((x, 1.01, -.137), .733, .601, .142, TEAL, CANVAS)
                box((x, 1.207, -.059), (.54, .081, .016), BRASS, CANVAS, .007)
            tube([(-1.23, 1.18, .05), (-1.23, 1.9, .05), (-1.11, 2., .05),
                  (1.11, 2., .05), (1.23, 1.9, .05), (1.23, 1.18, .05)], .025, BRASS, ALLOY, 6)
    plate((0, 1.312, -3.411), 2.38, 1.93, .268, INK, ENAMEL, .41)
    plate((0, 1.321, -3.261), 1.17, 1.723, .09, TEAL, ENAMEL, .236)
    port((0, 1.664, -3.204), .231, GLOW, HONEY)
    for s in SIDES:
        box((s*.487, 1.328, -3.213), (.033, 1.341, .016), BRASS, ALLOY, .005)
        box((s*.753, 1.462, -3.247), (.061, 1.036, .092), MINT, GLOW, .014)
    plate((0, 1.061, -3.189), .771, .171, .082, SEAL)
    for i in range(5):
        box((.102*(i-2), 1.06, -3.141), (.059, .041, .011), MINT, GLOW, 0)
    ell((0, 1.585, -3.966), (1.20, .791, .624), GLASS, WINDOW, 24, 9)
    for y, r in ((1.414, 1.01), (1.705, 1.02)):
        with place((0, y, -3.966), ((1.19, 0, 0), Y, (0, 0, .624))):
            hoop(O, r, .048, BRASS, ALLOY, 26)


def keel():
    """Underfloor lift manifold seen from the low approach camera."""
    with place((0, 0, -1.944)):
        turn(O, [(.139, .623), (.168, .664), (.21, .694)], IRON, ALLOY, 24)
        cyl((0, .124, 0), (0, .149, 0), .572, INK, ENAMEL, 24)
        hoop((0, .12, 0), .431, .023, "279193", RADAR, 24, 5)
        hoop((0, .119, 0), .296, .019, BRASS, ALLOY, 20, 5)
        turn(O, [(.083, .143), (.105, .198), (.138, .234)], TEAL, ENAMEL, 16)
        cyl((0, .078, 0), (0, .095, 0), .096, HONEY, GLOW, 12)
        for i in range(8):
            with place(O, yaw(tau*i/8)):
                box((0, .111, .445), (.083, .041, .201), BRASS, ALLOY, 0)
        for z in (-1.197, 1.308):
            for s in SIDES:
                tube([(.411*s, .172, .377*z), (.77*s, .173, .72*z),
                      (.886*s, .173, z), (1.047*s, .179, z),
                      (1.183*s, .331, z)], .047, COPPER, ALLOY, 6)
                cyl((.202*s, .182, .61*z), (.202*s, .182, 1.187*z),
                    .027, "1c757b", RADAR, 5)
            for k in range(4):
                box((0, .194, z*(.811+.083*k)), (.283, .047, .032), IRON, ALLOY, 0)


def shoulder(s):
    """An armoured curved flank, three large observation ports and rub rail."""
    with place((s*1.126, 0, -1.929), yaw(s*pi/2)):
        plate((0, 1.308, 0), 3.673, 1.875, .331, INK, ENAMEL, .324)
        plate((0, .918, .117), 3.612, 1.035, .376, WHITE, HULL, .271)
        plate((0, 1.643, .122), 3.665, .871, .301, MILK, ENAMEL, .31)
        plate((0, 1.632, .253), 3.248, .643, .127, SEAL, ENAMEL, .286)
        for i in range(3):
            port((s*(i-1)*.821, 1.635, .334), .251)
        for y, dye, mat in ((1.228, BRASS, ALLOY), (1.141, HONEY, GLOW), (.515, INK, ENAMEL)):
            cyl((-1.649, y, .31), (1.649, y, .31), .031, dye, mat, 7)
        for x in (-1.32, 1.32):
            with place((x, 1.057, .311), roll(.21)):
                box(O, (.118, 1.265, .057), BRASS, ALLOY, .012)
        plate((0, .814, .323), 1.315, .411, .061, INK)
        for i in range(10):
            with place(((i-4.5)*.118, .811, .372), roll(-.26)):
                box(O, (.051, .28, .057), IRON, ALLOY, .012)
        for k in (0, 1):
            tube([(-1.607, .858, .352), (-1.51, 1.9, .32+k*.036),
                  (-1.35, 2.102, .24), (1.35, 2.102, .24), (1.51, 1.9, .32+k*.036),
                  (1.607, .858, .352)], .021, COPPER if k else HONEY, ALLOY, 6)


def engine(x, z):
    """Lift bell. Exhaust begins at y=.299 inside the hot ceramic ring."""
    with place((x, 0, z)):
        turn(O, [(.34, .283), (.41, .29), (.454, .319), (.751, .326), (.94, .295),
                 (1.093, .251), (1.151, .146)], INK, ENAMEL, 18)
        turn(O, [(.576, .347), (.632, .367), (.865, .364), (1.047, .32), (1.173, .201),
                 (1.184, .127)], WHITE, HULL, 20)
        for h, r, c, m in ((.367, .293, BRASS, ALLOY), (.507, .326, MINT, RADAR),
                            (.61, .36, BRASS, ALLOY), (.862, .36, MILK, ENAMEL)):
            hoop((0, h, 0), r, .027, c, m, 18, 5)
        turn(O, [(.305, .306), (.314, .326), (.354, .33), (.382, .27)], IRON, ALLOY, 18)
        cyl((0, .296, 0), (0, .309, 0), .239, MINT, RADAR, 16)
        for i in range(6):
            with place(O, yaw(i*tau/6)):
                tube([(0, .65, .365), (0, .842, .369), (0, 1.047, .318),
                      (0, 1.18, .178)], .017, BRASS, ALLOY, 5)
                box((0, .435, .308), (.059, .107, .079), COPPER, ALLOY, .01)
        ell((0, 1.174, 0), (.168, .06, .168), HONEY, LIGHT, 10, 5)


def roof():
    """Porcelain deck, six overlapping petals, amber resonator under its cage."""
    for y, w, h, d, c, m in ((2.205, 2.746, .225, 3.96, INK, ENAMEL),
                             (2.314, 2.84, .125, 4.03, BRASS, ALLOY),
                             (2.383, 2.791, .105, 3.99, MILK, ENAMEL)):
        rounded((0, y, -1.976), (w, h, d), c, m, .576, h*.31, 5)
    for s in SIDES:
        box((s*.464, 2.087, -1.946), (.05, .032, 2.878), MILK, LIGHT, .01)
    with place((0, 2.391, -1.945)):
        turn(O, [(-.052, 1.283), (.063, 1.346), (.14, 1.291),
                 (.346, .666)], TEAL, ENAMEL, 24, sc=(1., 1.29))
        with place(O, (X, Y, (0, 0, 1.27))):
            for i in range(8):
                with place(O, yaw(i*tau/8)):
                    with place((0, .172, .839), pitch(.211)):
                        ell(O, (.408, .242, .665), WHITE, HULL, 16, 7, .26)
                        tube([(0, .238*sin(j*pi/12), .663*cos(j*pi/12))
                              for j in range(13)], .019, BRASS, ALLOY, 5)
                        ell((0, .108, .591), (.079, .034, .078), HONEY, LIGHT, 9, 4)
        turn(O, [(.232, .643), (.298, .742), (.377, .724), (.429, .61),
                 (.571, .501)], INK, ENAMEL, 28)
        for y, r, dye, mat in ((.369, .711, BRASS, ALLOY), (.475, .582, MINT, GLOW),
                               (.563, .535, BRASS, ALLOY)):
            hoop((0, y, 0), r, .034, dye, mat, 28, 5)
        ell((0, .837, 0), (.329, .502, .329), HONEY, LIGHT, 20, 10)
        ell((0, 1.353, 0), (.14, .055, .14), MILK, LIGHT, 12, 6)


def rotor():
    for y, r in ((.626, .513), (.964, .472), (1.264, .279)):
        hoop((0, y, 0), r, .031, BRASS, ALLOY, 24, 6)
    for k in range(6):
        with place(O, yaw(k*tau/6)):
            tube([(0, .532, .501), (.049, .761, .506), (.082, .962, .467),
                  (.121, 1.227, .279), (.06, 1.331, .146), (0, 1.351, 0)],
                 .032, BRASS, ALLOY, 6)
            ell((.072, .936, .465), (.063, .095, .054), MINT, RADAR, 9, 4)


def portal():
    # Door pockets are open across the full 1.29 m span on either side.
    # Both inner leaves travel behind the fixed badge cheeks.
    box((0, .418, .091), (1.284, .075, .2), INK, ENAMEL, .006)
    for s in SIDES:
        x = s*1.005
        plate((x, 1.282, -.252), .762, 1.87, .135, SEAL, ENAMEL, .124)
        plate((x, 1.263, -.003), .725, 1.891, .143, WHITE, HULL, .14)
        plate((x, 1.361, .045), .574, 1.35, .104, MILK, ENAMEL, .17)
        plate((x, 1.427, .106), .463, 1.059, .036, TEAL, ENAMEL, .187)
        port((x, 1.679, .143), .19, LIGHT, "ffdc93")
        # Rolled wire cages protect the prismatic work lights.
        for dy in (-.063, .063):
            tube([(x-.191, 1.679+dy, .18), (x-.134, 1.679+dy, .209),
                  (x, 1.679+dy, .229), (x+.134, 1.679+dy, .209),
                  (x+.191, 1.679+dy, .18)], .008, BRASS, ALLOY, 6)
        for i in range(5):
            box((x, 1.304-i*.064, .136), (.267, .035, .044), SEAL, ENAMEL, .007)
        for side in SIDES:
            for h in (1.981, .806):
                cyl((x+.18*side, h, .092), (x+.18*side, h, .118), .022, BRASS, ALLOY, 7)
        # Polished brass handles around the two lamp housings.
        tube([(s*1.302, .701, .012), (s*1.337, .763, .141), (s*1.337, 1.986, .141),
              (s*1.257, 2.103, .134), (s*.648, 2.103, .133)], .029, BRASS, ALLOY, 7)
        plate((x, .537, .076), .461, .137, .056, INK)
        for k in (-1, 0, 1):
            box((x+k*.115, .537, .116), (.086, .048, .034), MINT, RADAR, .005)
        box((s*.673, 1.292, .071), (.033, 1.478, .039), MINT, LENS, .012)
        # Roller fairleads keep both cables just outside the walking strip.
        box((s*.704, 1.59, .109), (.109, .206, .091), INK, ENAMEL, .018)
        cyl((s*.644, 1.568, .144), (s*.765, 1.568, .144), .047, BRASS, ALLOY, 9)
        box((s*.747, .427, .086), (.193, .135, .243), INK, ENAMEL, .024)
        cyl((s*.604, DECK, .189), (s*.849, DECK, .189), .083, TEAL, ENAMEL, 12)
        cyl((s*.641, DECK, .189), (s*.641, DECK, .28), .04, BRASS, ALLOY, 9)
    plate((0, 2.232, -.032), 2.349, .316, .208, INK, ENAMEL, .119)
    plate((0, 2.282, .077), 1.678, .202, .066, TEAL)
    for s in SIDES:
        box((s*.509, 2.287, .121), (.492, .026, .027), MILK, LIGHT, .006)
        port((s*.97, 2.25, .065), .084, GLOW, HONEY)
    # The outer ramp hides the main crest when down. Repeat on the brow.
    crest((0, 2.273, .12), .159)
    tube([(-.649, .472, -.015), (-.649, 1.987, -.015), (-.554, 2.104, -.015),
          (.554, 2.104, -.015), (.649, 1.987, -.015), (.649, .472, -.015)],
         .026, BRASS, ALLOY, 6)


def body():
    cradle()
    keel()
    roof()
    for s in SIDES:
        shoulder(s)
        for z in (-.636, -3.141):
            engine(s*1.39, z)
        for z in (-.878, -2.16):
            with place((1.31*s, 0, z)):
                turn(O, [(.164, .105), (.203, .151), (.262, .151),
                         (.343, .137), (.42, .137)], INK, ENAMEL, 10)
                hoop((0, .206, 0), .138, .014, BRASS, ALLOY, 10, 5)
    portal()


def foot():
    """Copper shoe, rubber heel and oil-damped chromed plunger."""
    turn(O, [(0, .134), (.022, .151), (.05, .151), (.079, .127), (.095, .084)],
         SEAL, ENAMEL, 14)
    hoop((0, .061, 0), .139, .012, BRASS, ALLOY, 14, 5)
    cyl((0, .081, 0), (0, .379, 0), .065, SILVER, ALLOY, 11)
    cyl((0, .094, 0), (0, .119, 0), .085, COPPER, ALLOY, 10)


def ramp():
    # The convex threshold tapers to a 16 mm shoe at the turf. Y=0 is
    # the tread plane. The outer face is the tender's armoured bow badge.
    box((0, -.049, .875), (1.237, .089, 1.737), SEAL, ENAMEL, .022)
    box((0, -.019, .92), (1.197, .035, 1.789), IRON, ENAMEL, .009)
    for j in range(12):
        z = .109+.143*j
        box((0, -.004, z), (1.126, .009, .119), INK if j%2 else "2c4654", ENAMEL, .003)
        for s in SIDES:
            box((s*.519, .002, z), (.033, .006, .086), HONEY, GLOW, .001)
    for s in SIDES:
        box((s*.59, -.006, .917), (.065, .07, 1.759), BRASS, ALLOY, .013)
        box((s*.592, .029, .921), (.018, .011, 1.62), MINT, LENS, .003)
        cyl((s*.54, .019, .792), (s*.64, .019, .792), .037, BRASS, ALLOY, 9)
        cyl((s*.628, .019, .792), (s*.643, .019, .792), .022, TEAL, ENAMEL, 8)
    with place((0, -.015, 1.802), pitch(-.14)):
        box((0, -.012, .011), (1.207, .032, .199), IRON, ALLOY, .006)
    box((0, -.008, BOARD-.066), (1.177, .017, .132), BRASS, ALLOY, .006)
    for k in (-1, 0, 1):
        cyl((.422*k-.138, -.012, .017), (.422*k+.138, -.012, .017), .024, BRASS, ALLOY, 8)
    rounded((0, -.095, .895), (1.145, .056, 1.579), WHITE, HULL, .173, .012, 4)
    for s in SIDES:
        box((s*.448, -.124, .902), (.029, .006, 1.337), MILK, ENAMEL, 0)
        for k in range(3):
            with place((s*(.091+.112*k), -.128, 1.441), yaw(.19*s)):
                box(O, (.034, .009, .206), INK, ENAMEL, .004)
    # Taper the shoulders to clear the pad rim and mill the last ribs
    # to one bearing plane. Taper the fairleads along with the rails.
    slope = (DECK + .011) / BOARD
    for group in meshes:
        for i in range(0, len(group.pos), 3):
            x, y, z = group.pos[i:i+3]
            ratio = 1. - .091*z
            group.pos[i] = x * ratio
            group.nrm[i] /= ratio
            group.nrm[i+2] += .091*x*group.nrm[i]
            minimum = (z*slope - .483) / (1.-slope**2)**.5
            group.pos[i+1] = max(minimum, y)
    with place((0, -.132, .83), pitch(pi/2)):
        port(O, .328, ENAMEL, TEAL)
        crest((0, .015, .081), .243, GLOW)


def leaf():
    plate((.319, 1.297, -.133), .637, 1.69, .069, IRON, ENAMEL, .033)
    plate((.316, 1.308, -.099), .595, 1.542, .041, TEAL, ENAMEL, .137)
    plate((.323, 1.671, -.077), .455, .604, .023, INK, ENAMEL, .149)
    plate((.323, 1.671, -.062), .39, .539, .018, GLASS, WINDOW, .137)
    for x in (.038, .567):
        box((x, 1.255, -.074), (.024, 1.445, .033), BRASS, ALLOY, .007)
    for y in (.73, .85, .97):
        box((.348, y, -.067), (.395, .042, .023), IVORY, ENAMEL, .006)
    box((.101, 1.179, -.072), (.077, .342, .042), SEAL, ENAMEL, .016)
    box((.101, 1.188, -.045), (.03, .213, .016), MINT, LENS, .005)


def kitbag():
    """Centre the raised handle in the performer's palm."""
    rounded((0, -.193, 0), (.168, .238, .353), HONEY, ENAMEL, .045, .021, 3)
    rounded((0, -.104, 0), (.179, .056, .365), TEAL, ENAMEL, .038, .014, 3)
    for s in SIDES:
        box((0, -.199, s*.103), (.184, .251, .038), INK, ENAMEL, .009)
        for x in SIDES:
            box((x*.095, -.12, s*.103), (.012, .069, .053), BRASS, ALLOY, .004)
        with place((s*.086, -.214, 0), yaw(pi/2*s)):
            plate(O, .157, .103, .009, TEAL, ENAMEL, .012)
            crest((0, .0, .006), .062, GLOW)
    tube([(0, -.093, -.069), (0, -.017, -.069), (0, 0, -.054), (0, 0, .054),
          (0, -.017, .069), (0, -.093, .069)], .013, BRASS, ALLOY, 6)
    cyl((0, 0, -.052), (0, 0, .052), .02, INK, ENAMEL, 8)


def pack():
    """The surveyor's canvas rucksack, rolled groundsheet and brass buckles."""
    rounded((0, -.017, -.062), (.264, .259, .154), COPPER, CANVAS, .042, .028, 3)
    rounded((0, .075, -.068), (.273, .088, .17), HONEY, CANVAS, .035, .029, 3)
    cyl((-.164, .119, -.075), (.164, .119, -.075), .046, TEAL, CANVAS, 10)
    for s in SIDES:
        cyl((.068*s, .119, -.075), (.099*s, .119, -.075), .05, BRASS, ALLOY, 10)
        box((s*.083, -.017, -.135), (.024, .247, .044), INK, CANVAS, .009)
        box((s*.083, .033, -.157), (.042, .033, .014), BRASS, ALLOY, .003)
        tube([(.081*s, .045, -.088), (.087*s, .104, .019), (.091*s, .113, .101),
              (.087*s, .096, .168), (.08*s, .021, .221), (.112*s, -.047, .182),
              (.139*s, -.077, .111), (.112*s, -.069, -.033)], .014, HONEY, CANVAS, 6)
        box((s*.086, .065, .206), (.039, .025, .018), BRASS, ALLOY, .004)


def sapling():
    """A new shoot in a padded nursery pot. Grip at the side lugs."""
    turn(O, [(-.117, .091), (-.087, .119), (.051, .137), (.065, .132)],
         TEAL, ENAMEL, 16)
    hoop((0, .04, 0), .135, .009, BRASS, ALLOY, 16, 5)
    cyl((0, .062, 0), (0, .074, 0), .121, "503629", WOOD, 16)
    for s in SIDES:
        cyl((s*.118, 0, 0), (s*.17, 0, 0), .023, BRASS, ALLOY, 8)
    crest((0, -.008, .133), .064, GLOW)
    tube([(0, .062, 0), (.024, .123, .011), (.056, .164, .012), (.081, .21, 0)],
         .009, "357346", LEAF, 6)
    for k in range(5):
        with place((.018+.014*k, .091 + .022*k, .013), yaw(k*2.4+.77)):
            with place(O, roll(.36+.12*k)):
                ell((.073, 0, 0), (.093, .023, .048), "ace653" if k%2 else "37af64", LEAF, 10, 5, .32)
    ell((.081, .208, 0), (.025, .032, .024), HONEY, GLOW, 10, 5)


if __name__ == "__main__":
    for part in (body, rotor, foot, ramp, leaf, kitbag, pack, sapling):
        bake(Path(sys.argv[1]), "settlers_" + part.__name__, part)
