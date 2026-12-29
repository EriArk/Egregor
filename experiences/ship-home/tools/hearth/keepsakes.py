# SPDX-License-Identifier: GPL-3.0-or-later
"""A tool hung by the door and its small brass impressions over both counters."""
from math import cos, pi, sin, tau

from studio import (ALLOY, BARK, BRASS, CHESTNUT, COPPER, CREAM, GOLD, HONEY, INK,
                    MAROON, MILK, MINT, O, OAK, RED, SIDES, TEAL, TRADE, WOOD, bar,
                    biconvex, disc, place, ring, roll, rosette, tube, yaw)

TRADES = ("fishery", "nursery", "range", "lodge", "mine", "council", "homes",
          "exchange", "research", "loom", "glass", "coolant")


def heirloom(trade, r):
    """Scale a shallow repoussé to its panel, always face local +Z."""
    def pt(x, y, z=.0):
        return (x*r, y*r, z*r)

    def stroke(x, y, u, v, color=GOLD, w=.085, z=.038):
        bar(pt(x, y, z), pt(u, v, z), w*r, r*.061, color, ALLOY, r*.019)

    def blade(x, y, w, h, color, a=0., z=.083):
        with place(pt(x, y, z), roll(a)):
            biconvex(O, w*r, h*r, color)

    def circle(x, y, rad, color=CREAM, z=.051):
        ring(pt(x, y, z), rad*r, r*.043, color, ALLOY, 14)

    def stud(x, y, rad, color=HONEY, z=.123):
        disc(pt(x, y, z), rad*r, color, ALLOY, .057*r, 10)

    if trade=="fishery":
        # A braided net-mender's needle carrying an eye, cord and cork.
        stroke(-.54, 0, .438, 0, BRASS, .128)
        blade(.142, 0, .31, .551, MINT, -pi/2)
        stroke(-.322, .013, -.637, .296)
        stroke(-.322, -.013, -.637, -.296)
        stud(.432, .052, .081, INK, .203)
        for j in (-1, 0, 1):
            stroke(.107*j-.106, .133, .107*j-.019, -.144, GOLD, .052, .197)
        stroke(-.37, -.394, .499, -.394, CREAM, .064)
    elif trade=="nursery":
        # A clipped branch, bud and healer's flower.
        stroke(-.293, -.641, .097, .077)
        for s in SIDES:
            blade(s*.263-.019, -.243, .161, .338, MINT, -.87*s)
        rosette(pt(.124, .237, .111), .446*r, 7, HONEY)
    elif trade=="range":
        # Sheep shears, the loop spring left open at the handle.
        for s in SIDES:
            circle(s*.219, -.373, .186, GOLD)
            stroke(s*.112, -.237, -s*.333, .622, CREAM)
            blade(s*.195, .361, .107, .302, MINT, -.447*s)
        stud(0, .049, .103)
    elif trade=="lodge":
        # Matched antler tines.
        for s in SIDES:
            stroke(0, -.471, s*.491, -.026)
            stroke(s*.491, -.026, s*.571, .35)
            stroke(s*.291, -.199, s*.284, .257)
            stroke(s*.303, .085, s*.119, .347)
            blade(.542*s, .433, .067, .174, CREAM, .158*s)
        blade(0, -.417, .143, .249, HONEY)
    elif trade=="mine":
        # Curved pick over a cut seam.
        stroke(-.426, -.546, .231, .274, OAK, .139)
        stroke(-.217, .523, .306, .197, CREAM, .183, .082)
        stroke(.306, .197, .556, -.219, GOLD, .121, .079)
        stud(.174, .302, .087, COPPER)
        for s in SIDES:
            blade(s*.139+.188, -.427+.041*s, .114, .196, MINT, -.409*s)
    elif trade=="council":
        # Tied scroll, seal and quill.
        stroke(.035, -.39, .035, .441, HONEY, .576)
        for s in SIDES:
            stroke(-.283, .426*s, .351, .426*s, CREAM, .109, .081)
        stroke(-.215, -.123, .3, -.123, RED, .085, .093)
        stud(.171, -.144, .127, MAROON, .18)
        blade(-.33, .247, .132, .367, MINT, .57, .125)
        stroke(-.489, .479, -.051, -.27, INK, .039, .174)
    elif trade=="homes":
        # Long-handled shovel and a scored sun, the local bakehouse stamp.
        stroke(-.367, -.546, .192, .286, OAK, .122)
        stud(.119, .133, .479, COPPER, .078)
        rosette(pt(.119, .133, .092), .379*r, 8, CREAM)
    elif trade=="exchange":
        # Hanging scales with pivoting yoke.
        stroke(0, -.482, 0, .587, CREAM, .122)
        stroke(-.522, .327, .522, .327)
        stroke(-.292, -.482, .292, -.482)
        for s in SIDES:
            for t in SIDES:
                stroke(.448*s, .312, .448*s+t*.196, -.151, BRASS, .043)
            blade(.448*s, -.227, .104, .252, MINT, pi/2)
        stud(0, .326, .104)
    elif trade=="research":
        # Surveyor's sphere with two intersecting orbits.
        circle(0, 0, .528)
        for s in SIDES:
            with place(B=roll(.637*s)):
                tube([pt(.171*cos(a*tau/18), .673*sin(a*tau/18), .032*s)
                      for a in range(19)], .031*r, GOLD, ALLOY, 5)
            stud(.435*s, .313*s, .092)
        stud(0, 0, .137, MINT)
    elif trade=="loom":
        # A shuttle in the warp.
        for i in range(-3, 4):
            stroke(.117*i, -.434, .117*i, .434, CREAM, .036)
        for s in SIDES:
            stroke(-.422, .478*s, .422, .478*s, OAK, .105)
        blade(0, 0, .179, .732, GOLD, -1.294)
        blade(0, 0, .079, .43, TEAL, -1.294, .161)
    elif trade=="glass":
        # A cut triplet clipped in its copper crown.
        for i in (-1, 0, 1):
            blade(i*.319, .042, .166, .643-.193*abs(i), MINT, -.361*i, .072)
        stroke(-.321, -.278, .321, -.278, GOLD, .118, .146)
        stud(0, -.307, .112, RED, .207)
    elif trade=="coolant":
        # Evaporator coil and the fan.
        circle(0, 0, .637, BRASS)
        for i in range(5):
            with place(B=roll(i*tau/5)):
                blade(.066, .338, .122, .241, MINT, .469)
        stud(0, 0, .143)
    else:
        raise ValueError(trade)


def trade(craft):
    for s in SIDES:
        with place((4.4*s, 0, .8), yaw(-s*pi/2)):
            with place((0, 2.506, .367)):
                heirloom(craft, .261)
        with place((s*4.508, 1.847, 3.), yaw(-s*pi/2)):
            # Hung on an iron loop in front of the tall pane by the door.
            for j in SIDES:
                bar((j*.34, .346, .006), (0, .949, .006), .029, .029, BARK, WOOD)
            disc((0, 0, .003), .466, CHESTNUT, WOOD, .091, 12)
            disc((0, 0, .009), .407, MILK, TRADE, .011, 12)
            ring((0, 0, .015), .41, .019, GOLD, ALLOY, 12)
            heirloom(craft, .412)
