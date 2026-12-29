# SPDX-License-Identifier: GPL-3.0-or-later
"""Machined landing lights and instrument stands. +Z faces the landing."""
from math import cos, sin
from kit import (ALLOY, BRASS, COPPER, ENAMEL, INK, IVORY, IRON, LIGHT, MINT,
                 SHADOW, SIDES, WHITE, WOOD, X, Y, Z, O, add, beam, box, cyl,
                 ell, face, hoop, meshes, mix, pitch, place, roll, rounded, tau,
                 tube, turn, yaw)

# These material slots share the Frontier forge's single-surface stream.
CASE, TRIM, HINGE, OPAL, LIP, SIGNAL, GLASS, BADGE, LENS, METER = range(9, 19)
RUBBER = "112632"
CEDAR = "b96b3d"
HONEY = "fff1bc"
BONE = "ffe9bf"


def band(y, r, h, c, mat=ALLOY, n=12):
    cyl((0, y, 0), (0, y+h, 0), r, c, mat, n)


def flare():
    """The lens leaf pivots on X at y=.038 z=.081. +Z is outboard."""
    # Save the rounded shoulders for the body and hinge. The thin stacked
    # seals, trim and flush lens inserts read as sharp sheet edges.
    box((0, .004, 0), (.936, .033, .315), RUBBER, ENAMEL, 0)
    box((0, .022, 0), (.863, .022, .266), COPPER, ALLOY, 0)
    box((0, .036, -.008), (.614, .022, .233), INK, ENAMEL, 0)
    cyl((-.39, .038, .081), (.39, .038, .081), .027, IRON, ALLOY, 6)
    for s in SIDES:
        box((s*.347, .04, .002), (.109, .079, .265), IVORY, ENAMEL, .021)
        cyl((s*.386, .04, .08), (s*.418, .04, .08), .036, BRASS, ALLOY, 6)
        face((s*.347, .079, -.064), Y, .022, INK, ENAMEL, 6, .003)
        box((s*.435, .026, 0), (.047, .038, .169), HONEY, LIGHT, 0)
    # Only these three tags move together, revealing the dark well beneath.
    box((0, .052, -.006), (.59, .061, .209), WHITE, HINGE, .018)
    box((0, .073, -.049), (.522, .038, .106), BRASS, LIP, 0)
    box((0, .081, -.064), (.467, .034, .085), MINT, OPAL, 0)
    box((0, .046, -.11), (.466, .028, .017), MINT, OPAL, 0)


def silk(points, material, colour):
    m = meshes[material]
    corners = [m.vertex(p, Z, colour, u, v) for p, (u, v) in
               zip(points, ((0., 0.), (1., 0.), (1., 1.), (0., 1.)))]
    m.quad(*corners)


def badge():
    # A recessed enamel button on the copper flange. Preserve the entire
    # habitat punch within its rim, including the long diagonal of a leaf.
    m = meshes[BADGE]
    rim = []
    for i in range(16):
        c, s = cos(tau*i/16), sin(tau*i/16)
        rim.append(m.vertex((.157+.046*c, .042+.046*s, .094), Z,
                            WHITE, .5+.65*c, .5+.65*s))
    for i in range(2, len(rim)):
        m.tri(rim[0], rim[i-1], rim[i])


def console():
    # A sloped marine chronometer. The raised lip and upper glass protect
    # a pair of pilot lamps, the contact trace and the keyed enamel seal.
    with place((0, .891, .156), pitch(-.26)):
        with place(O, pitch(tau*.25)):
            rounded(O, (.464, .122, .33), IVORY, ENAMEL, .054, .014, 2)
            rounded((0, .066, 0), (.428, .039, .266), INK, ENAMEL, .043, .012, 2)
        box((-.047, .004, .084), (.283, .206, .017), RUBBER, ENAMEL, .008)
        silk([(-.182, -.088, .094), (.088, -.088, .094),
              (.088, .096, .094), (-.182, .096, .094)], METER, WHITE)
        face((.157, .042, .084), Z, .051, COPPER, ALLOY, 12, .008)
        badge()
        for i in range(3):
            box((.126+.031*i, -.063, .09), (.018, .043, .013), WHITE, SIGNAL, .004)
        for s in SIDES:
            face((s*.226, .006, 0), (s, 0, 0), .051, INK, ALLOY, 10, .021)
            face((s*.244, .006, 0), (s, 0, 0), .033, BRASS, ALLOY, 8, .011)


def shoe():
    # Ground shows at y=-.028. The lower seal is embedded; the steel
    # anchors are in the same 34 cm footprint as the host's cylinder.
    turn(O, [(-.095, .281), (-.027, .332), (.003, .325), (.017, .281)],
         RUBBER, ENAMEL, 18)
    band(.014, .288, .035, COPPER, ALLOY, 18)
    turn(O, [(.046, .278), (.077, .266), (.09, .226)], IRON, ENAMEL, 14)
    band(.089, .193, .064, BRASS)
    band(.146, .208, .054, INK, ENAMEL)
    band(.152, .211, .019, WHITE, SIGNAL)
    for i in range(4):
        with place(O, yaw(tau*(i+.5)/4)):
            face((.231, .074, 0), Y, .024, BRASS, ALLOY, 6, .018)


def west():
    """Ceramic core thief, three braces around a spiral sample chamber."""
    shoe()
    band(.194, .126, .613, "155569", GLASS, 16)
    for i in range(6):
        band(.229+.071*i, .13, .012, BRASS, ALLOY, 14)
    for i in range(3):
        with place(O, yaw(tau*(i+.5)/3)):
            foot, joint = (0, .058, .268), (0, .734, .18)
            cyl(foot, joint, .042, IRON, ALLOY, 8)
            cyl(mix(foot, joint, .21), mix(foot, joint, .89), .056, WHITE, CASE, 9)
            for t in (.15, .72):
                cyl(mix(foot, joint, t), mix(foot, joint, t+.064), .059, BRASS, ALLOY, 9)
            box((0, .104, .259), (.113, .145, .103), INK, ENAMEL, .018)
    tube([(.15, .185, .105), (.191, .293, .15), (.152, .563, .186),
          (.15, .69, .101)], .014, COPPER, ALLOY, 6)
    tube([(0, .18, .145), (0, .28, .152), (0, .407, .152),
          (0, .631, .144)], .022, WHITE, SIGNAL, 6)
    band(.614, .195, .057, BRASS)
    turn(O, [(.667, .224), (.724, .265), (.767, .242), (1.016, .225),
             (1.036, .195)], WHITE, CASE, 14, sc=(1., .836))
    band(.727, .266, .026, INK, ENAMEL, 14)
    band(1.022, .236, .041, BRASS, ALLOY, 14)
    for s in SIDES:
        tube([(s*.184, .757, 0), (s*.27, .761, 0), (s*.291, .795, 0),
              (s*.291, .989, 0), (s*.27, 1.013, 0), (s*.18, 1.016, 0)],
             .02, IRON, ALLOY, 6)
        cyl((s*.291, .80, 0), (s*.291, .969, 0), .034, CEDAR, WOOD, 8)
        for y in (.839, .888, .937):
            box((s*.079, y, -.183), (.125, .021, .019), INK, ENAMEL, .006)
    console()
    socket()


def east():
    """Counterweighted ranging fork. Sealed ceramic battery, bus and hoses."""
    shoe()
    turn(O, [(.171, .136), (.259, .2), (.51, .2), (.541, .167)], WHITE, CASE, 8)
    for i in range(4):
        band(.258+.058*i, .21, .027, BRASS if i in (0, 3) else INK, ALLOY, 8)
    band(.54, .124, .37, IRON)
    band(.573, .134, .062, WHITE, SIGNAL, 10)
    for s in SIDES:
        box((s*.225, .491, -.036), (.115, .819, .147), IVORY, ENAMEL, .024)
        box((s*.227, .272, -.036), (.129, .213, .159), WHITE, CASE, .016)
        box((s*.227, .16, -.036), (.137, .051, .167), BRASS, ALLOY, .01)
        beam((s*.226, .608, .031), (s*.226, .777, .164), .077, .084, IRON, ALLOY)
        tube([(s*.101, .185, -.073), (s*.184, .215, -.163), (s*.223, .33, -.189),
              (s*.191, .585, -.186), (s*.144, .712, -.125)], .022, COPPER, ALLOY, 7)
    rounded((0, .883, -.017), (.569, .322, .345), WHITE, CASE, .077, .041, 2)
    box((0, .903, -.191), (.346, .192, .034), RUBBER, ENAMEL, .012)
    for i in range(5):
        box((.059*(i-2), .907, -.211), (.024, .132, .019), BRASS, ALLOY, .005)
    for s in SIDES:
        face((s*.281, .89, -.032), (s, 0, 0), .109, INK, ALLOY, 12, .018)
        face((s*.298, .89, -.032), (s, 0, 0), .078, IVORY, ENAMEL, 12, .019)
        face((s*.316, .89, -.032), (s, 0, 0), .053, WHITE, SIGNAL, 12, .008)
    console()
    socket()


def socket():
    # The keyed shaft stays captive through the full 67 mm plunger stroke.
    band(1.03, .156, .139, INK)
    band(1.067, .161, .043, WHITE, SIGNAL)
    band(1.141, .171, .042, BRASS)
    band(1.181, .139, .025, RUBBER)
