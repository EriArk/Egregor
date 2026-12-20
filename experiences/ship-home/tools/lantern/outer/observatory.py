# SPDX-License-Identifier: GPL-3.0-or-later
"""Brass field model, celestial ceiling and the two reversible observation telescopes."""
from math import cos, pi, sin, tau

from foundry import (
    ALLOY, ENAMEL, GLASS, LIGHT, LIT, O, WOOD, Y, Z, box, cyl, ell, hoop,
    pitch, place, roll, rounded, tube, turn, yaw,
)
from .sections import (
    BRASS, BURNISHED, COPPER, CREAM, DARK, HONEY, PETROL, RUBBER, SHELL, SIDES, bolt,
)

# Three enamel markers in the same tints as the home arm of the regional atlas.
FIELDS = ("65e0cf", "ae9dfd", "ffb578")
VELVET = "112d42"
GUNMETAL = "434c50"


def _crown():
    # Pearlescent globe around the brass central hub.
    turn(O, [(-.278, .064), (-.24, .091), (-.201, .109), (.199, .103),
             (.243, .09), (.269, .041)], BRASS, ALLOY, 16)
    ell(O, (.219, .212, .219), "ffdc89", LIGHT, 24, 14)
    hoop(O, .219, .008, BRASS, ALLOY, 32, 6)
    for s in SIDES:
        hoop((0, .136*s, 0), .17, .006, COPPER, ALLOY, 24, 6)
    for j in range(6):
        with place(B=yaw(tau*j/6)), place(B=roll(pi/2)):
            hoop(O, .218, .005, COPPER, ALLOY, 24, 5)
    turn(O, [(.24, .034), (.304, .032), (.373, .057), (.422, .024),
             (.512, .013)], BRASS, ALLOY, 12)
    ell((0, .532, 0), (.038, .038, .038), CREAM, LIGHT, 10, 6)


def _arch():
    # A meridian track on two pedestal forks. Its centre is deliberately
    # above the eye line of the small residents, preserving views underneath.
    radius = 1.016
    coarse = [(radius*cos(j*pi/36), 1.181+radius*.831*sin(j*pi/36), 0) for j in range(37)]
    tube(coarse, .036, COPPER, ALLOY, 9)
    for side in SIDES:
        tube([(x, y, .038*side) for x, y, _ in coarse], .011, BRASS, ALLOY, 6)
        tube([(side*.733, .367, 0), (side*.852, .474, 0), (side*.924, .594, 0),
              (side*.995, .836, 0), (side*1.016, 1.184, 0)],
             [.063, .059, .057, .043, .037], BURNISHED, ALLOY, 8)
        cyl((side*1.016, 1.181, -.059), (side*1.016, 1.181, .059), .103, BRASS, ALLOY, 16)
        for d in SIDES:
            bolt((side*1.016, 1.181, d*.061), (0, 0, d), .071, PETROL, 10)
    for j in range(1,24):
        a = pi*j/24
        for sign in SIDES:
            p = radius*cos(a), 1.181+radius*.831*sin(a), .036*sign
            bolt(p, (0, 0, sign), .016 if j%3 else .028, BRASS, 6)
    ell((0, 2.035, 0), (.074, .063, .074), BRASS, ALLOY, 12, 6)


def orrery():
    # Heavy turned walnut plinth, brushed gear scale and a velvet star plate.
    turn(O, [(.011, .76), (.026, .846), (.061, .889), (.128, .891),
             (.157, .839), (.211, .608), (.338, .593), (.372, .737),
             (.402, .839), (.446, .881)], "81442e", WOOD, 48)
    turn(O, [(.073, .889), (.079, .899), (.11, .899), (.118, .891)],
         COPPER, ALLOY, 48, False)
    turn(O, [(.187, .73), (.217, .71), (.241, .686), (.278, .68), (.309, .675),
             (.361, .715), (.387, .824)], PETROL, ENAMEL, 48)
    turn(O, [(.416, .858), (.428, .913), (.466, .941), (.496, .936),
             (.518, .904), (.524, .856)], BRASS, ALLOY, 56)
    turn(O, [(.504, .808), (.527, .818), (.531, .816)], VELVET, ENAMEL, 56)
    for y, r, section, c, mat in ((.19, .719, .019, BRASS, ALLOY), (.31, .676, .013, HONEY, LIT),
                                   (.436, .915, .012, BURNISHED, ALLOY), (.515, .89, .011, HONEY, LIT),
                                   (.531, .729, .005, BRASS, ALLOY), (.531, .441, .005, BRASS, ALLOY)):
        hoop((0, y, 0), r, section, c, mat, 48, 6)
    for j in range(48):
        with place(B=yaw(j*tau/48)):
            box((0, .536, .771), (.009, .006, .031 if j%4 else .064), BRASS, ALLOY, 0)
            if not j % 4:
                bolt((0, .538, .679), Y, .022, CREAM, 8)
                bolt((0, .281, .677), Z, .023, BRASS)
            if j % 4 == 2:
                ell((0, .537, .577), (.018, .008, .018), FIELDS[(j//4)%3], LIT, 7, 3)
    turn(O, [(.529, .273), (.547, .283), (.571, .223), (.582, .151), (.627, .107),
             (.752, .061), (.86, .041), (.93, .091), (.984, .09)],
         COPPER, ALLOY, 24)
    for h, r in ((.59, .152), (.66, .101), (.727, .079), (.782, .068), (.889, .071)):
        hoop((0, h, 0), r, .014, BRASS, ALLOY, 20, 6)
    with place((0, 1.181, 0)):
        _crown()
    with place(B=yaw(-.332)):
        _arch()


def field(index):
    """One independently rotating armature. Its mesh origin is the polar shaft."""
    radius = (.385, .585, .794)[index]
    tint = FIELDS[index]
    # The brass satellites remain in separate radial bands at conjunction.
    size = (.062, .076, .072)[index]
    hoop(O, radius, .009, BRASS, ALLOY, 40, 6)
    # The two suspended outer tracks need clearance around the inner one.
    for side in SIDES:
        start = .177 if not index else radius-.068
        cyl((side*start, 0, 0), (side*radius, 0, 0), .009, COPPER, ALLOY, 7)
        cyl((side*(start+.014), 0, 0), (side*(start+.049), 0, 0), .019, BRASS, ALLOY, 9)
    ell((-radius, 0, 0), (.048, .047, .048), COPPER, ALLOY, 10, 6)
    with place((radius, 0, 0)):
        ell(O, (size, size, size), tint, LIT, 16, 10)
        ell(O, (size*1.102,)*3, tint, GLASS, 16, 8)
        with place(B=roll(.385+.24*index)):
            hoop(O, size*1.23, .006, BRASS, ALLOY, 22, 5)
            if index:
                hoop(O, size*1.329, .004, BRASS, ALLOY, 22, 5)
            for j in range(index+1):
                a = tau*(j+.23)/(index+1)
                ell((size*1.23*cos(a), 0, size*1.23*sin(a)), (.011,)*3, CREAM, LIGHT, 7, 4)


def celestial_map():
    """Recessed midnight enamel above the instrument. All marks face down."""
    with place((0, 2.186, 0), pitch(pi)):
        turn(O, [(0, 1.691), (.027, 1.661), (.058, 1.581), (.061, 1.452)],
             PETROL, ENAMEL, 56)
        turn(O, [(.054, 1.429), (.065, 1.424)], VELVET, ENAMEL, 56)
        for r, t, c, mat in ((1.638, .021, COPPER, ALLOY), (1.552, .015, BRASS, ALLOY),
                             (1.496, .023, HONEY, LIGHT), (1.41, .022, BRASS, ALLOY),
                             (1.18, .007, BRASS, ALLOY), (.672, .008, COPPER, ALLOY),
                             (.331, .011, BRASS, ALLOY)):
            hoop((0, .069, 0), r, t, c, mat, 56, 6)
        for j in range(48):
            with place(B=yaw(tau*j/48)):
                box((0, .068, 1.289), (.009, .009, .153 if j % 4 == 0 else .061), BRASS, ALLOY, 0)
                if j % 4 == 0:
                    bolt((0, .061, 1.584), Y, .033)
                d = .38+.756*((j*37)%53)/53
                ell((0, .074, d), (.012, .009, .012) if j % 3 else (.029, .009, .029),
                    HONEY if j%5 else FIELDS[(j//5)%3], LIT, 7, 4)
        for j in range(3):
            with place(B=yaw(tau*j/3)):
                tube([(.531*cos(i*pi/12)+.21, .073, .399*sin(i*pi/12)+.34) for i in range(25)],
                     .006, BRASS, ALLOY, 6, closed=True)


def telescope_base():
    """Fixed levelling pedestal with a narrow footprint at the handrail."""
    turn(O, [(0, .247), (.016, .269), (.043, .271), (.069, .206), (.129, .165),
             (.197, .101), (.289, .101)], GUNMETAL, ALLOY, 24)
    turn(O, [(.168, .111), (.242, .117), (.264, .094), (.692, .075),
             (.734, .106), (.789, .127), (.833, .121)], PETROL, ENAMEL, 20)
    for y, radius in ((.06, .227), (.221, .113), (.278, .104), (.692, .096), (.772, .124)):
        hoop((0, y, 0), radius, .013, BRASS, ALLOY, 20, 6)
    for j in range(8):
        with place(B=yaw(tau*j/8)):
            bolt((0, .051, .217), Y, .018)
    rounded((0, .74, .117), (.215, .073, .141), DARK, ALLOY, .029, .011, 3)
    rounded((0, .779, .134), (.154, .014, .071), "6beccc", LIT, .019, .005, 3)
    for side in SIDES:
        box((side*.086, .776, .142), (.014, .026, .026), BRASS, ALLOY, .004)


def telescope_fork():
    """The tripod stays fixed while the yoke rotates in azimuth."""
    turn(O, [(-.374, .14), (-.357, .157), (-.312, .158), (-.291, .139)],
         COPPER, ALLOY, 20)
    for side in SIDES:
        tube([(0, -.301, 0), (.105*side, -.291, 0), (.153*side, -.25, 0),
              (.178*side, -.211, 0), (.178*side, .002, 0)],
             [.048, .041, .034, .034, .047], BRASS, ALLOY, 9)
        cyl((.115*side, 0, 0), (.212*side, 0, 0), .083, PETROL, ENAMEL, 14)
        cyl((.212*side, 0, 0), (.227*side, 0, 0), .064, BURNISHED, ALLOY, 16)
        bolt((.227*side, 0, 0), (side, 0, 0), .034, BRASS, 9)


def telescope_tube():
    """Local -Z is the optical axis. The eyecup ends at local z = .568."""
    with place(B=pitch(-pi/2)):
        turn(O, [(-.526, .048), (-.47, .063), (-.356, .067), (-.339, .098),
                 (-.29, .109), (-.21, .103), (.34, .116), (.388, .139),
                 (.528, .147), (.554, .156)], PETROL, ENAMEL, 24)
        turn(O, [(-.566, .043), (-.561, .074), (-.539, .082), (-.516, .076),
                 (-.494, .049)], RUBBER, ENAMEL, 20)
        turn(O, [(-.568, .039), (-.563, .039)], "387284", LIT, 20)
        turn(O, [(-.493, .047), (-.488, .057), (-.441, .063), (-.423, .059)],
             COPPER, ALLOY, 20)
        turn(O, [(-.294, .112), (-.271, .119), (-.221, .118), (-.196, .103)],
             BRASS, ALLOY, 24)
        turn(O, [(-.077, .111), (-.061, .127), (.047, .128), (.061, .106)],
             COPPER, ALLOY, 24)
        turn(O, [(.344, .124), (.369, .147), (.496, .161), (.513, .154)],
             SHELL, ENAMEL, 24)
        turn(O, [(.489, .152), (.503, .167), (.566, .17), (.604, .163),
                 (.607, .151), (.591, .14), (.532, .136)], BRASS, ALLOY, 24, False)
        turn(O, [(.56, .146), (.59, .141), (.604, .129)], DARK, ENAMEL, 24)
        turn(O, [(.601, .124), (.61, .111), (.619, .083), (.625, .039)], "225265", ENAMEL, 24)
        ell((0, .57, 0), (.13, .058, .13), "58d8ee", GLASS, 24, 9)
        for y, r in ((-.442, .068), (-.387, .069), (-.349, .097), (-.011, .127),
                     (.194, .117), (.322, .117), (.492, .159)):
            hoop((0, y, 0), r, .008, BRASS, ALLOY, 24, 6)
        for i in range(9):
            with place(B=yaw(.067*(i-4))):
                box((0, .091, .114), (.004, .033 if i%2 else .051, .009), BRASS, ALLOY, 0)
    for side in SIDES:
        cyl((side*.084, 0, .326), (side*.146, 0, .326), .015, BRASS, ALLOY, 8)
        cyl((side*.127, 0, .326), (side*.154, 0, .326), .039, COPPER, ALLOY, 12)
    # Finder scope shares the optical tube's elevation, with an offset eye.
    for z in (-.164, .22):
        cyl((0, .088, z), (0, .164, z), .021, BRASS, ALLOY, 8)
    cyl((0, .167, -.242), (0, .167, .298), .034, BURNISHED, ALLOY, 12)
    cyl((0, .167, -.275), (0, .167, -.206), .044, BRASS, ALLOY, 12)
    cyl((0, .167, .274), (0, .167, .326), .037, DARK, ENAMEL, 12)
