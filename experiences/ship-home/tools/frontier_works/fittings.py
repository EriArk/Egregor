# SPDX-License-Identifier: GPL-3.0-or-later
"""Mounts for the surveyed 3.44 × 2.40 m mill, facing the street along +Z."""
from math import cos, pi, sin, tau

import kit as k
from outer import sections as lamp

# Each palette belongs to one real shore. The last field selects how local
# carpenters keep the four columns rigid without blocking the old machinery.
SHORES = {
    "fen":     ("174953", "89e6c3", "e98747", "rope"),
    "reed":    ("196264", "bfe387", "e66334", "rope"),
    "prism":   ("354b79", "aaf8fb", "9569c0", "fin"),
    "ember":   ("344559", "ffad53", "ba4030", "fin"),
    "steppe":  ("644134", "ffcf70", "267979", "cloth"),
    "orchard": ("216554", "d6f781", "da5634", "cloth"),
    "autumn":  ("764238", "ffbf59", "c7482c", "cloth"),
}


def band(y, r, color=lamp.BRASS, h=.044, count=16, mat=k.ALLOY):
    """A rolled lip with dark underside, brushed edge and horizontal top."""
    k.turn(k.O, [(y-h*.5, r*.954, .66), (y-h*.24, r),
                 (y+h*.3, r, 1.07), (y+h*.5, r*.958)], color, mat, count, False)


def window(p, r, glow=lamp.HONEY):
    with k.place(p, k.pitch(pi/2)):
        # Retain the interior light from the quay, then resolve the fine
        # brass lip and individual mullions on the walk to the door.
        with k.level(k.NEAR):
            k.turn(k.O, [(-.03, r), (.046, r), (.06, .86*r)], lamp.BRASS, k.ALLOY, 12)
        k.cyl((0, .058, 0), (0, .064, 0), r*.82, glow, k.LIGHT, 12)
        with k.level(k.NEAR):
            for a in (0, pi/2):
                with k.place(B=k.yaw(a)):
                    k.plank((0, .072, 0), (1.68*r, .024, .021), lamp.DARK, k.ENAMEL, 0)


def bead(p, r, col=lamp.HONEY):
    with k.place(p):
        k.turn(k.O, [(-r, .37*r), (-.56*r, .79*r), (.51*r, .79*r), (r, .33*r)],
               col, k.LIGHT, 7)
        for s in k.SIDES:
            k.cyl((0, s*r*.66, 0), (0, s*r*.94, 0), r*.76, lamp.BRASS, k.ALLOY, 7)


def saddle(biome):
    """Local y=0 sinks into the roof at 1.99. Leave an open channel
    between the knuckles for the stock flues, scopes, armillary or reels."""
    trim, light, paint, join = SHORES[biome]
    for s in k.SIDES:
        x = 1.218*s
        for z in (-.78, .78):
            with k.place((x, 0, z)):
                with k.level(k.CORE):
                    k.turn(k.O, [(0, .156), (.416, .146), (.534, .1),
                                 (2.09, .093), (2.21, .15)], trim, k.ENAMEL, 8)
                with k.level(k.NEAR):
                    for y, r in ((.444, .155), (.583, .119), (1.435, .119), (2.066, .141)):
                        k.cyl((0, y, 0), (0, y+.057, 0), r, lamp.BRASS, k.ALLOY, 8)
                with k.level(k.MIDDLE):
                    k.cyl((0, .64, 0), (0, .906, 0), .105, paint, k.ENAMEL, 8)
                # Curved iron knees, clear of the largest bench at every
                # intermediate height. The bronze return carries compression
                # out to each of the four columns under the new deck.
                with k.level(k.CORE):
                    k.beam((0, 1.341, 0), (-s*.467, 2.199, 0), .125, .117, trim, k.ENAMEL, 0)
                with k.level(k.MIDDLE):
                    k.tube([(-s*.506*(1.-cos(j*pi/10)), 1.42+.773*sin(j*pi/10), z*.091)
                            for j in range(6)], .037, lamp.BRASS, k.ALLOY, 5)
                with k.level(k.NEAR):
                    for i in (s, 0 if z>0 else 2):
                        with k.place(B=k.yaw(pi*i/2)):
                            k.cyl((.09, .96, 0), (.085, 1.404, 0), .019, lamp.BRASS, k.ALLOY, 5)
                            lamp.bolt((0, .737, .106), k.Z, .041)
        # An insulated service riser joins the original roof to the plant.
        # The rear elbow and collars line up with the aft pair of pillars.
        with k.place((s*1.102, 0, -.416)):
            with k.level(k.CORE):
                k.tube([(0, 0, -.018), (0, .721, -.018), (0, .993, .193),
                        (0, 1.787, .193), (0, 2.056, .039), (0, 2.215, .039)],
                       .079, lamp.COPPER, k.ALLOY, 7)
            with k.level(k.MIDDLE):
                k.turn((0, 0, .193), [(1.032, .104), (1.152, .129), (1.573, .123),
                                      (1.677, .094)], trim, k.ENAMEL, 8)
            with k.level(k.NEAR):
                for y, dz, r in ((.526, -.018, .106), (1.196, .193, .139), (1.55, .193, .139)):
                    k.cyl((0, y, dz), (0, y+.052, dz), r, lamp.BRASS, k.ALLOY, 8)
            with k.level(k.MIDDLE):
                k.plank((0, 1.392, .319), (.061, .255, .012), light, k.LIGHT, 0)
        with k.place((x, 0, 0), k.yaw(s*pi/2)):
            with k.level(k.CORE):
                k.plank((0, 2.127, 0), (1.95, .146, .238), k.OAK, k.WOOD, 0)
                for side in k.SIDES:
                    k.beam((side*.756, 1.466, 0), (side*.238, 2.094, 0),
                           .085, .112, trim, k.ENAMEL, 0)
            with k.level(k.NEAR):
                for side in k.SIDES:
                    k.tube([(side*(.231+.514*cos(pi*j/12)), 1.428+.579*sin(pi*j/12), .071)
                            for j in range(7)], .033, lamp.BRASS, k.ALLOY, 5)
            with k.level(k.MIDDLE):
                k.plank((0, 2.113, .122), (1.954, .034, .027), lamp.BRASS, k.ALLOY, 0)
                bead((0, 1.909, .175), .127, light)
                k.beam((0, 2.12, .079), (0, 2.014, .175), .054, .048, lamp.COPPER, k.ALLOY)
            with k.level(k.NEAR):
                for side in k.SIDES:
                    for j in range(3):
                        lamp.bolt((side*(.226+.29*j), 2.157, .12), k.Z, .026)
            if join == "rope":
                # A cork line and loose knots between the weather side piles.
                with k.level(k.MIDDLE):
                    def line(t):
                        return (.78*t, 1.147+.277*t*t, .097)
                    k.tube([line(j/8) for j in range(-8, 9)], .023, k.HEMP, k.WOOD, 5)
                    for j in range(-3, 4):
                        with k.level(k.NEAR if j%3 else k.MIDDLE), k.place(line(j*.24), k.roll(j*.12)):
                            k.ell(k.O, (.069, .104, .069), paint if j%2 else k.IVORY, k.POT, 7, 4)
            elif join == "fin":
                # Open pressure fins in the hot or mineral-rich basins.
                with k.level(k.DISTANT):
                    k.plank((0, 1.414, .139), (1.342, .362, .18), trim, k.ENAMEL, 0)
                with k.level(k.NEAR):
                    for j in range(-3, 4):
                        h = .275+.057*abs(j)
                        with k.place((.176*j, 1.397, .151), k.pitch(-.6)):
                            k.plank(k.O, (.131, h, .083), trim if j%2 else paint, k.ENAMEL)
                            k.plank((0, h*.5, 0), (.118, .038, .139), lamp.BRASS, k.ALLOY, 0)
                    k.cyl((-.77, 1.453, .126), (.77, 1.453, .126), .038, lamp.BRASS, k.ALLOY, 7)
                    k.plank((0, 1.431, .139), (1.326, .291, .061), trim, k.ENAMEL, 0)
            else:
                # Three tails caught under a rolled awning, clear of the flues.
                with k.level(k.MIDDLE):
                    k.cyl((-.78, 1.45, 0), (.78, 1.45, 0), .039, lamp.BRASS, k.ALLOY, 8)
                    for j in range(-1, 2):
                        with k.place((j*.366, 1.45, 0)):
                            h = .554-.164*abs(j)
                            for a, b, col in ((0., .7, paint if j else trim), (.7, .81, light),
                                              (.81, 1., paint if j else trim)):
                                def edge(t, u):
                                    return (u*(.176-.07*t), -h*t, .19*t*t)
                                k.quad(edge(a, -1), edge(a, 1), edge(b, 1), edge(b, -1),
                                       k.norm((0, .33*b, 1)), col, k.CANVAS)


def landing(trim, rail=False):
    """An iron skirt sweeps the four feet into the new load-bearing deck."""
    with k.level(k.CORE):
        lamp.loft(1.089, .559, [(0, .32, .51), (.092, .451), (.144, .449)],
                  trim, k.ENAMEL, 3, True)
    with k.level(k.MIDDLE):
        lamp.loft(1.089, .559, [(.055, .421), (.066, .445), (.091, .467), (.101, .455)],
                  lamp.BRASS, k.ALLOY, 4)
        lamp.loft(1.089, .559, [(.139, .448), (.163, .417)], k.OAK, k.WOOD, 4, True)
    for side in k.SIDES:
        with k.place(B=k.yaw(0 if side > 0 else pi)):
            with k.level(k.NEAR):
                for s in k.SIDES:
                    k.beam((s*.714, .071, .794), (s*1.226, .071, .794), .146, .146,
                           lamp.BURNISHED, k.ALLOY, 0)
                    k.plank((s*1.23, .045, .799), (.277, .092, .303), lamp.DARK, k.ALLOY)
                    k.plank((s*.922, .109, 1.013), (.355, .037, .023), lamp.HONEY, k.LIGHT, 0)
                # The underside is often the closest face to a walker.
                # Twin inlaid runners frame the drive and tie the side caps.
                k.plank((0, -.004, .753), (2.368, .037, .103), k.OAK, k.WOOD, 0)
                k.plank((0, -.024, .753), (1.662, .022, .036), lamp.BRASS, k.ALLOY, 0)
                for j in range(-2, 3):
                    k.plank((.472*j, -.012, .371), (.06, .027, .748), lamp.BURNISHED, k.ALLOY, 0)
                for j in range(-5, 6):
                    lamp.bolt((.126*j, .116, 1.009), k.Z, .018)
            if rail:
                with k.level(k.MIDDLE):
                    for x in (1.294, 1.422):
                        k.cyl((x, .139, .739), (x, .512, .739), .028, lamp.COPPER, k.ALLOY, 6)
                    k.tube([(1.299, .518, .743), (1.431, .518, .738), (1.465, .518, .525),
                            (1.465, .518, -.681), (1.341, .518, -.806)],
                           .031, lamp.BRASS, k.ALLOY, 6)
                    k.cyl((1.34, .143, -.802), (1.34, .52, -.802), .029, lamp.COPPER, k.ALLOY, 6)
