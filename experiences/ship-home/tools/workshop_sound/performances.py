# SPDX-License-Identifier: GPL-3.0-or-later
"""Five performances per trade. All times are seconds from the gesture."""
import numpy as np

from materials import TAU, gate, seconds


def counter_bell(b):
    # The hand stays on the little brass bell during the worker's reply.
    # The felt foot and spring transmit a short clack into the counter.
    b.tap(.013, 'pad', .245, 1.52, .71, .14)
    b.tap(.052, 'brass', .151, 1.04, .76, .13)
    b.tap(.064, 'brass', .074, 1.055, .51, .1)
    b.tap(.135, 'reed', .107, .953, .49)


def bellows(b, at, length, strength, vent):
    # Leather opens, the valve floats, then the nozzle takes the pressure.
    b.stroke(at, .42 * length, .13 * strength, (131, 890), 106, 'pad', ridges=6)
    b.tap(at + .34 * length, 'reed', .31 * strength, .68, .75)
    b.stroke(at + .27 * length, .73 * length, .25 * strength, (vent, vent * 3.2),
             0, None, rise=.32, release=.37)
    b.stroke(at + .42 * length, .47 * length, .11 * strength, (1320, 6910), 0, None)


def mine(b, part):
    if part == 'work':  # Contact at the bottom of the real hammer stroke.
        b.tap(.011, 'iron', .73, .93, 1.31, .46)
        b.tap(.014, 'oak', .97, .81, 1.14, .16)
        b.tap(.039, 'brass', .194, 1.61, .48)
        b.scatter(.067, .31, 15, .19, 'reed', 1.43)
        b.stroke(.219, .59, .159, (257, 1621), 135, 'iron', ridges=9)
        b.stroke(.59, .56, .133, (142, 970), 134, 'oak', life=.011)
        b.tap(.886, 'iron', .24, 1.31, .43)
    elif part == 'turn':
        bellows(b, .073, 1.31, 1., 181)
        bellows(b, 1.28, 1.25, .74, 224)
        b.scatter(1.52, .84, 17, .19, 'reed', 1.76)
    elif part == 'detail':  # A file only bites on the push.
        for at, length, weight in [(.04, .44, 1.), (.68, .41, .86), (1.26, .57, .72)]:
            b.stroke(at, length, .28 * weight, (744, 4810), 610, 'iron', ridges=71)
            b.stroke(at + length - .04, .18, .085, (245, 2810), 230, 'iron')
    elif part == 'desk':
        b.stroke(.017, .39, .18, (225, 1250), 126, 'oak', ridges=9)
        b.tap(.32, 'iron', .37, .77, .52)
        b.tap(.323, 'oak', .67)
        b.tap(.402, 'iron', .18, 1.58, .38)
    else:  # Punch a maker's mark, lift the die and quench its tip.
        b.tap(.035, 'brass', .31, 1.11)
        b.stroke(.047, .21, .105, (250, 2190), 85, 'iron')
        b.tap(.277, 'oak', 1.18, .83)
        b.tap(.279, 'iron', .73, 1.17, 1.42)
        b.stroke(.52, .73, .175, (1680, 7670), 420, None, rise=.08, release=.23)
        b.drops(.54, .47, 31, .17, 813)


def paper(b, at, length, strength):
    b.stroke(at, length, .135 * strength, (780, 6120), 286, 'reed', life=.004)
    b.stroke(at + length * .14, length * .52, .13 * strength, (218, 1190), 74, 'pad')
    b.scatter(at + .29 * length, .5 * length, 13, .095 * strength, 'reed', 2.14)


def council(b, part):
    if part == 'work':  # Winding a brass orrery with a loose escapement.
        b.tap(.045, 'brass', .36, 1.63, .55)
        b.wheel(.21, .94, .121, 2.72, 11, 'brass')
        b.stroke(.538, 1.35, .139, (136, 744), 164, 'shell', ridges=21)
        for i, at in enumerate((.959, 1.219, 1.471, 1.699, 1.913)):
            b.tap(at, 'brass', .31 - .037 * i, 1.21 - .13 * (i % 2), .53)
            b.tap(at + .017, 'reed', .17, 1.03, .41)
    elif part == 'turn':  # Unroll the chart. The stiff edge springs back.
        b.tap(.08, 'oak', .55, 1.21)
        paper(b, .14, 1.09, 1.)
        b.stroke(.23, .79, .103, (136, 510), 142, 'oak', ridges=6)
        for at, weight in [(1.26, .71), (1.43, .49), (1.54, .24)]:
            paper(b, at, .164, weight)
        b.tap(1.84, 'oak', .48)
        b.tap(1.85, 'brass', .17, .89, .63)
    elif part == 'detail':  # Quill pressure and a pause between lines.
        for start, widths in [(.07, [.126, .083, .189, .116, .074]), (1.23, [.24, .086, .18, .076])]:
            for width in widths:
                b.stroke(start, width, .13 + .53 * width, (1240, 5790), 530, 'reed',
                         life=.0029, ridges=11, release=.34)
                start += width + b.rng.uniform(.019, .061)
        b.tap(2.18, 'reed', .31, 1.31, .71)
        b.tap(2.194, 'cup', .16, 1.34, .58)
    elif part == 'desk':
        paper(b, .014, .42, 1.)
        b.tap(.376, 'oak', .39, 1.7, .58)
        b.stroke(.37, .19, .09, (940, 3650), 214, 'pad')
    else:
        paper(b, .022, .27, .62)
        b.tap(.28, 'brass', .38, .7, .5)
        b.tap(.332, 'pad', .9, 1.43)
        b.tap(.338, 'oak', .98, 1.06, 1.27)
        b.stroke(.56, .228, .113, (450, 3390), 93, 'reed', rise=.54, release=.65)
        b.tap(.739, 'brass', .226, .93, .41)
        paper(b, .758, .37, .73)


def shears(b, at, size, weight):
    b.tap(at, 'brass', .29 * weight, 1.18 * size, .32)
    b.stroke(at + .012, .185, .16 * weight, (1830, 7700), 330, 'iron', rise=.37, release=.81)
    b.tap(at + .17, 'iron', .45 * weight, 1.65 * size, .3, .46)
    b.tap(at + .19, 'brass', .13 * weight, 2.06 * size, .27)


def nursery(b, part):
    if part == 'work':
        for at, level in [(.078, .73), (.63, 1.), (1.23, .84)]:
            b.stroke(at, .247, .149 * level, (145, 673), 73, 'pad', ridges=4)
            b.tap(at, 'reed', .31 * level, .87, .7)
            b.stroke(at + .02, .38, .144 * level, (1280, 5930), 0, None, rise=.08, release=.29)
            b.drops(at + .19, .43, 14, .123 * level, 1416)
        b.drops(1.76, .64, 5, .24, 660)
    elif part == 'turn':  # Dry seeds travel down a fluted scoop into a pot.
        b.tap(.112, 'cup', .34, .78, .74)
        b.stroke(.201, .94, .113, (331, 2160), 101, 'cup', ridges=8)
        b.scatter(.38, 1.08, 95, .165, 'reed', 1.36, bounce=True)
        b.scatter(.41, 1.13, 38, .13, 'cup', 1.05)
        b.tap(1.68, 'cup', .45, .76)
        b.tap(1.722, 'oak', .35, 1.31)
    elif part == 'detail':
        b.stroke(.043, .84, .15, (830, 5140), 129, 'pad', life=.006)
        shears(b, .58, 1.23, .86)
        b.stroke(.82, .65, .14, (710, 3810), 151, 'reed')
        shears(b, 1.13, 1.26, .75)
        b.scatter(1.36, .33, 7, .11, 'reed', .81)
    elif part == 'desk':
        paper(b, .021, .41, .94)
        b.scatter(.145, .37, 21, .17, 'reed', 1.97, bounce=True)
        b.tap(.507, 'pad', .32, 1.74)
    else:  # Pot in the tray, one last scoop and a wet leaf.
        b.tap(.067, 'cup', .5, .93)
        b.tap(.073, 'oak', .72)
        b.stroke(.192, .67, .19, (263, 1890), 113, 'cup')
        b.scatter(.29, .56, 18, .117, 'reed', 1.32)
        b.tap(.819, 'cup', .29, 1.32, .81)
        b.stroke(.84, .43, .107, (716, 4170), 118, 'pad')
        b.drops(1.04, .22, 3, .28, 893)


def research(b, part):
    if part == 'work':  # One indexed specimen slides under the objective.
        b.wheel(.016, .596, .117, 2.74, 17, 'brass')
        b.stroke(.031, .642, .119, (131, 719), 154, 'shell', ridges=12)
        b.tap(.611, 'brass', .336, 1.07, .49)
        b.tap(.617, 'oak', .304, 1.17, .56)
        b.tap(.633, 'glass', .191, 1.34, .52)
        b.tap(.702, 'glass', .101, 1.32, .41)
        b.drops(.647, .251, 5, .207, 778)
    elif part == 'turn':
        b.tap(.153, 'glass', .25, 1.18, .68)
        b.stroke(.33, 1.3, .084, (490, 3700), 178, None)
        b.drops(.36, 1.07, 67, .31, 693)
        b.drops(.47, 1.02, 14, .49, 341)
        b.drops(1.58, .61, 3, .32, 1276)
        b.tap(2.21, 'glass', .22, 1.22, .68)
    elif part == 'detail':
        for at, speed in [(.07, .45), (.49, .34), (.81, .31), (1.09, .347), (1.42, .53)]:
            b.stroke(at, speed, .13, (241, 1380), 240, 'glass', ridges=4)
            b.tap(at + .63 * speed, 'glass', .25, 1.43, .52)
        b.drops(1.89, .28, 3, .28, 782)
    elif part == 'desk':
        b.stroke(.018, .26, .162, (195, 1100), 116, 'oak', ridges=3)
        b.tap(.218, 'reed', .29, 1.51)
        b.tap(.224, 'glass', .24, 1.41, .72)
        b.drops(.27, .19, 4, .177, 810)
    else:  # Press a stopper through the neck, seat the vial in cork.
        b.drops(.012, .21, 5, .213, 576)
        b.stroke(.14, .38, .153, (304, 1120), 84, 'shell', ridges=7)
        b.tap(.463, 'pad', .66, 1.76)
        b.tap(.466, 'glass', .21, .81, .57)
        b.stroke(.59, .37, .098, (480, 1760), 78, 'reed')
        b.tap(.877, 'oak', .62, 1.17, .68)
        b.tap(.88, 'glass', .33, 1.11, .96)


def exchange(b, part):
    if part == 'work':
        b.tap(.084, 'iron', .37, .66, .39)
        b.wheel(.138, 2.07, .145, 5.33, 18, 'iron', release=.41)
        b.tap(2.102, 'brass', .35, .723)
        b.tap(2.23, 'oak', .24, 1.14)
    elif part == 'turn':  # Partitions of a sliding drawer fill with washers.
        b.stroke(.051, .68, .241, (164, 819), 207, 'oak', ridges=15)
        b.scatter(.432, .47, 19, .22, 'brass', 1.41, bounce=True)
        b.tap(.653, 'oak', .81, .89)
        b.stroke(1.07, .729, .145, (690, 3980), 85, 'iron')
        b.scatter(1.21, .68, 13, .26, 'iron', 1.73)
        b.tap(2.01, 'brass', .37, 1.28)
    elif part == 'detail':
        for start, weight, teeth in [(.043, .7, 11), (.612, 1., 8), (1.13, .81, 6)]:
            b.wheel(start, .342, .094 * weight, 3.63, teeth, 'brass')
            b.tap(start + .31, 'iron', .43 * weight, .88, .48)
            b.stroke(start + .33, .22, .114 * weight, (184, 1030), 102, 'pad')
    elif part == 'desk':
        b.wheel(.014, .41, .139, 4.9, 12, 'brass')
        b.tap(.374, 'iron', .48, 1.48, .53)
        b.tap(.402, 'oak', .52, 1.09)
        b.tap(.447, 'iron', .16, 1.47, .37)
    else:
        b.tap(.037, 'iron', .48, 1.42, .84)
        b.wheel(.127, .76, .159, 4.1, 14, 'iron')
        b.tap(.857, 'oak', .86, .93)
        b.tap(.876, 'brass', .54, .73, .95)
        b.tap(1.012, 'brass', .213, .89, .34)


def fishery(b, part):
    if part == 'work':
        b.tap(.11, 'iron', .36, 1.08, .78)
        b.stroke(.228, 1.13, .18, (247, 1920), 164, 'shell', ridges=7)
        for at, height in [(.37, 1.23), (.594, 1.57), (.683, 1.31), (1.027, 1.4), (1.185, 1.57)]:
            b.tap(at, 'iron', .258, height, .69)
            b.tap(at + .046, 'iron', .117, height * .99, .47)
        b.tap(1.47, 'oak', .72, .8)
        b.drops(1.63, .68, 4, .32, 524)
    elif part == 'turn':  # Wet cuts, a turn of the blade, a board wiped clear.
        for at, level in [(.065, .71), (.547, 1.), (.96, .84)]:
            b.stroke(at, .292, .18 * level, (396, 3460), 112, 'pad', ridges=8)
            b.tap(at + .217, 'oak', .88 * level, 1.17, .71, .37)
            b.tap(at + .22, 'iron', .196 * level, 1.46, .34)
            b.drops(at + .21, .129, 4, .145, 1217)
        b.stroke(1.47, .67, .165, (164, 3120), 263, 'oak', rise=.11, release=.72)
    elif part == 'detail':  # Resin, a damp chip and the smoker lid.
        b.stroke(.026, 2.48, .163, (93, 420), 0, None, rise=.17, release=.72)
        b.scatter(.12, 2.07, 49, .235, 'reed', 1.31)
        b.stroke(.824, 1.39, .123, (2130, 7740), 621, None, rise=.027, release=.16, life=.003)
        b.tap(2.264, 'shell', .43, .817, .65)
        b.tap(2.318, 'iron', .25, 1.46, .41)
    elif part == 'desk':
        b.stroke(.017, .48, .197, (215, 1720), 141, 'oak', ridges=7)
        b.drops(.21, .371, 8, .21, 757)
        b.tap(.405, 'pad', .66, 1.14)
        b.tap(.408, 'oak', .43, 1.23, .81)
    else:
        b.drops(.023, .343, 7, .295, 697)
        b.stroke(.083, .657, .149, (371, 1910), 151, 'shell', ridges=9)
        b.tap(.677, 'iron', .47, 1.34, .96)
        b.tap(.689, 'oak', .73, .72, .94)
        b.tap(.834, 'iron', .263, 1.31, .84)
        b.drops(.871, .43, 3, .24, 541)


def fabric(b, at, length, strength, fleece=False):
    # The low layer follows the fold. Exposed nap brushes over itself later.
    b.stroke(at, length, .21 * strength, (148, 863), 169, 'pad', life=.012, release=.44)
    lo, hi = (473, 2390) if fleece else (810, 4370)
    b.stroke(at + .16 * length, .84 * length, .147 * strength, (lo, hi), 412,
             None, life=.005, ridges=0 if fleece else 14)


def range_wool(b, part):
    if part == 'work':  # Weighted treadle and spindle. The thread catches.
        b.tap(.046, 'oak', .57, .77, .73)
        b.wheel(.073, 2.55, .122, 3.66, 3, 'reed', release=.54)
        b.stroke(.42, 1.35, .074, (731, 3810), 249, None, ridges=17)
        b.tap(1.73, 'reed', .25, 1.25, .6)
        b.tap(2.42, 'oak', .41, .82, .61)
    elif part == 'turn':
        fabric(b, .04, .72, 1., True)
        fabric(b, .62, .55, .76, True)
        for start in (1.13, 1.72):
            fabric(b, start, .63, .77, True)
            b.stroke(start + .14, .37, .197, (720, 4710), 718, 'reed', life=.0038)
    elif part == 'detail':
        fabric(b, .019, 1.75, .53, True)
        for at in [.21, .65, 1.101, 1.63]:
            shears(b, at, .79, b.rng.uniform(.71, .96))
        b.tap(1.962, 'pad', .43, .74)
    elif part == 'desk':
        fabric(b, .013, .58, .96, True)
        b.tap(.17, 'pad', .51, 1.16)
        b.tap(.42, 'reed', .16, .72, .44)
    else:  # One cut. Fold the fleece and tuck the edge under the bundle.
        fabric(b, .018, .51, .62, True)
        shears(b, .11, .76, .85)
        fabric(b, .449, .334, .93, True)
        b.tap(.707, 'pad', .96, .86, 1.46)
        b.tap(.713, 'oak', .29, 1.18)
        fabric(b, .734, .51, .78, True)


def strap(b, at, length, strength):
    b.stroke(at, length, .191 * strength, (235, 1860), 97, 'pad', life=.013, ridges=9)
    b.stroke(at + length * .31, length * .6, .105 * strength, (673, 2940),
             43, 'reed', life=.012, ridges=4)


def lodge(b, part):
    if part == 'work':
        fabric(b, .082, 1.03, .83)
        b.tap(.312, 'brass', .23, 1.23, .57)
        b.tap(.349, 'glass', .131, .73, .84)
        b.tap(.386, 'brass', .14, 1.24, .38)
        b.tap(.859, 'pad', .74, .77)
        b.tap(.87, 'oak', .49, .84)
        fabric(b, 1.04, .57, .61)
        strap(b, 1.61, .74, .91)
        b.tap(2.25, 'brass', .29, .94)
    elif part == 'turn':  # Draw a waxed thread through three punched holes.
        for at, length in [(.04, .61), (.83, .47), (1.47, .71)]:
            b.tap(at, 'reed', .47, .826, .63)
            b.stroke(at + .069, length, .142, (532, 2990), 371, 'pad', ridges=23)
            strap(b, at + length * .36, length * .59, .87)
            b.tap(at + length, 'pad', .42)
    elif part == 'detail':
        strap(b, .043, .45, .79)
        for at, level in [(.46, .55), (.87, 1.), (1.266, .88)]:
            b.tap(at, 'reed', .31 * level, .79)
            b.tap(at + .006, 'pad', .85 * level, 1.33, 1.37)
            b.tap(at + .007, 'brass', .22 * level, .88, .38)
        fabric(b, 1.358, .63, .7)
    elif part == 'desk':
        fabric(b, .016, .51, 1.)
        b.tap(.312, 'pad', .77)
        b.tap(.331, 'brass', .32, 1.27, .67)
        b.tap(.412, 'brass', .163, 1.34, .46)
    else:
        strap(b, .017, .69, 1.)
        b.tap(.487, 'brass', .23, .78, .53)
        b.tap(.644, 'pad', .72, 1.35)
        b.tap(.658, 'brass', .59, 1.21, 1.2)
        b.tap(.701, 'brass', .217, 1.31, .78)
        fabric(b, .72, .491, .73)


def homes(b, part):
    if part == 'work':
        b.tap(.084, 'iron', .26, .71, .49)
        b.stroke(.163, .931, .18, (218, 1231), 242, 'oak', ridges=15)
        b.stroke(.49, 1.53, .139, (86, 310), 0, None)
        b.scatter(.687, 1.31, 27, .158, 'reed', 1.53)
        b.tap(1.926, 'shell', .47, .78, .86)
        b.tap(1.97, 'iron', .29, .887, .69)
    elif part == 'turn':  # Dough sticks and stretches before it comes away.
        for at, weight in [(.053, .86), (.817, 1.), (1.508, .72)]:
            b.stroke(at, .39, .153 * weight, (193, 1380), 72, 'pad',
                     release=.76, rise=.39, life=.009, pressure=1.8)
            b.scatter(at + .26, .11, 9, .129 * weight, 'reed', .75)
            b.tap(at + .414, 'pad', .93 * weight, .88, 1.37, .49)
            b.tap(at + .421, 'oak', .47 * weight, .81, .74)
            b.stroke(at + .43, .25, .128 * weight, (106, 794), 173, 'pad')
    elif part == 'detail':  # Sift flour. The sieve touches the bowl on each return.
        for at, weight in [(.041, .86), (.471, 1.), (.917, .75), (1.382, .61)]:
            b.stroke(at, .386, .171 * weight, (1190, 6910), 687, 'reed', ridges=12)
            b.stroke(at + .08, .511, .113 * weight, (458, 1720), 517, None)
            b.tap(at + .31, 'cup', .218 * weight, .81, .46)
        b.tap(1.942, 'reed', .29, .79)
    elif part == 'desk':
        b.tap(.026, 'oak', .56, 1.23, .7)
        b.stroke(.054, .478, .231, (198, 1370), 173, 'oak', ridges=13)
        b.scatter(.144, .431, 21, .131, 'reed', 1.72)
    else:  # Paper, breaking crust, the soft loaf underneath.
        paper(b, .014, .43, .73)
        b.stroke(.247, .47, .117, (210, 1410), 119, 'pad', life=.014)
        b.scatter(.276, .43, 29, .267, 'reed', 1.38)
        b.scatter(.41, .52, 15, .145, 'reed', 2.04, bounce=True)
        b.tap(.86, 'pad', .73, .88, 1.45)
        b.tap(.869, 'oak', .37, 1.23)
        paper(b, .89, .41, .59)


def shuttle(b, at, length, strength):
    b.tap(at, 'reed', .43 * strength, .81)
    b.stroke(at + .017, length * .53, .19 * strength, (427, 2410), 411, 'reed', ridges=39)
    b.tap(at + .49 * length, 'reed', .49 * strength, 1.24)
    b.tap(at + .53 * length, 'oak', .41 * strength, 1.32)
    b.stroke(at + .56 * length, .34 * length, .144 * strength, (170, 910), 88, 'oak', ridges=5)
    b.tap(at + .85 * length, 'oak', .74 * strength, .923)
    b.tap(at + .881 * length, 'reed', .27 * strength, .71)


def loom(b, part):
    if part == 'work':  # At the end of a pass the shuttle seats, then the reed beats up.
        b.tap(.016, 'reed', .57, 1.24)
        b.tap(.044, 'oak', .41, 1.32)
        b.stroke(.076, .331, .141, (170, 910), 88, 'oak', ridges=5)
        b.tap(.341, 'oak', .71, .923)
        b.tap(.378, 'reed', .31, .71)
        b.stroke(.387, .713, .19, (427, 2410), 411, 'reed', ridges=51)
        fabric(b, .621, .461, .36)
    elif part == 'turn':
        b.wheel(.052, 1.18, .151, 2.21, 9, 'reed')
        fabric(b, .38, .94, .71)
        b.tap(1.24, 'reed', .51, .72)
        b.tap(1.297, 'oak', .32, 1.38)
        fabric(b, 1.471, .81, .81)
    elif part == 'detail':
        # Sweep along a fan of unequally stretched warp threads.
        for start, duration, direction in [(.126, .68, 1), (1.08, .84, -1)]:
            b.stroke(start, duration, .103, (671, 2890), 183, None, ridges=32)
            for u in np.linspace(.02, .98, 35):
                tension = b.rng.uniform(.77, 1.33) + direction * (.14 * u - .07)
                b.tap(start + duration * u, 'reed', .139, .89 * tension, 1.43, .075)
    elif part == 'desk':
        b.stroke(.016, .387, .213, (617, 3360), 379, 'reed', ridges=25)
        b.tap(.377, 'reed', .57, 1.09)
        b.tap(.383, 'oak', .39, 1.29)
        fabric(b, .389, .23, .53)
    else:
        shuttle(b, .028, .74, 1.)
        b.wheel(.736, .398, .102, 1.98, 9, 'reed')
        b.tap(1.129, 'reed', .31, .78)
        fabric(b, 1.116, .357, .68)


def glass(b, part):
    if part == 'work':  # Hanging facets answer the wet grinding stone beneath them.
        b.wheel(.126, 1.94, .083, 2.63, 3, 'reed')
        b.stroke(.28, 1.42, .181, (598, 3890), 673, 'glass', life=.0034, ridges=71)
        b.drops(.42, 1.32, 17, .143, 1183)
        b.tap(1.643, 'glass', .229, 1.04, 1.18, .09)
        b.tap(1.719, 'glass', .139, 1.063, 1.36, .08)
        b.tap(1.991, 'brass', .142, .84, .51)
    elif part == 'turn':  # Breath and a shifting volume of air in the gather.
        t = seconds(1.97)
        u = t / t[-1]
        voice = np.zeros_like(t)
        for hz, level in [(239, .12), (413, .071), (841, .051)]:
            formant = TAU * hz * (t + .17 * (1 - np.exp(-t / .88)))
            voice += level * (np.sin(formant) * b.noise(t, 0, 17) + np.cos(formant) * b.noise(t, 0, 23))
        b.put(.103, voice * gate(u, .33, .56))
        b.stroke(.049, 1.97, .122, (820, 4510), 0, None, rise=.29, release=.61)
        b.tap(1.978, 'oak', .44, .93, .77)
        b.tap(1.992, 'iron', .29, .7, .54)
    elif part == 'detail':  # Chamois alternately grips and releases a damp rim.
        for at, length, level in [(.031, .811, .91), (.931, .63, .71), (1.691, .61, .84)]:
            fabric(b, at, length, .47 * level, True)
            b.stroke(at + .103, .76 * length, .139 * level, (613, 2720), 155, 'glass', ridges=12)
        b.tap(2.17, 'glass', .171, 1.29, .89)
    elif part == 'desk':
        fabric(b, .014, .31, .88, True)
        b.tap(.199, 'glass', .23, 1.47, .72)
        b.tap(.205, 'oak', .39, 1.43, .54)
        b.stroke(.29, .244, .082, (607, 2730), 176, 'glass')
    else:  # A collar turns onto glass, then the fingers let the rim ring.
        b.tap(.026, 'brass', .28, 1.34, .68)
        b.stroke(.091, .54, .16, (468, 2740), 128, 'glass', ridges=11)
        b.tap(.552, 'brass', .31, 1.38, .44)
        b.tap(.592, 'oak', .52, .94, .77)
        b.tap(.609, 'glass', .339, 1.01, 1.24, .09)
        fabric(b, .71, .59, .39, True)


def coolant(b, part):
    if part == 'work':
        b.tap(.097, 'shell', .37, .69)
        b.wheel(.154, 2.4, .114, 4.88, 4, 'iron')
        for at, level in [(.338, .67), (.754, .87), (1.157, 1.), (1.581, .88), (2.138, .54)]:
            b.stroke(at, .32, .18 * level, (109, 416), 0, 'shell')
            b.tap(at + .271, 'shell', .35 * level, .81, .58)
        b.stroke(2.23, .64, .093, (1330, 4870), 0, None, rise=.041, release=.17)
    elif part == 'turn':  # Slush follows a valve opening into a long pipe.
        b.tap(.062, 'iron', .47, .91, .46)
        b.stroke(.136, .43, .124, (347, 1290), 162, 'shell', ridges=11)
        b.stroke(.444, 1.49, .177, (142, 392), 0, 'shell')
        b.drops(.481, 1.34, 53, .229, 451)
        b.scatter(.913, .91, 17, .134, 'glass', 1.78)
        b.tap(1.973, 'iron', .35, .81, .59)
    elif part == 'detail':
        b.stroke(.021, .81, .159, (459, 4060), 261, 'shell', ridges=8)
        b.scatter(.109, .78, 23, .177, 'glass', 1.91)
        b.tap(.81, 'cup', .39, .71, .53)
        b.stroke(.847, .89, .162, (174, 935), 151, 'shell')
        b.scatter(1.15, .816, 16, .186, 'cup', 1.23, bounce=True)
    elif part == 'desk':
        b.stroke(.015, .23, .171, (273, 1540), 221, 'shell', ridges=7)
        b.tap(.181, 'shell', .61, .87)
        b.tap(.232, 'brass', .26, .73, .69)
        b.stroke(.241, .37, .116, (1234, 5710), 0, None, rise=.09, release=.23)
    else:
        b.wheel(.012, .417, .122, 1.83, 11, 'iron')
        b.stroke(.14, .86, .176, (181, 619), 0, 'shell', rise=.16, release=.51)
        b.stroke(.207, .71, .144, (1450, 6490), 0, None, rise=.069, release=.26)
        b.tap(.886, 'shell', .68, .793)
        b.tap(.914, 'iron', .39, 1.23, .74)
        b.scatter(.972, .367, 5, .166, 'glass', 1.97)


# The three work phrases share one spatial player. The two desk responses share another.
PARTS = ('work', 'turn', 'detail', 'desk', 'order')
SCORE = {
    'mine':     (mine,       (1.43, 2.77, 2.24, .83, 1.46)),
    'council':  (council,    (2.26, 2.23, 2.54, .71, 1.35)),
    'nursery':  (nursery,    (2.61, 2.22, 1.92, .74, 1.52)),
    'research': (research,   (1.21, 2.96, 2.43, .92, 1.81)),
    'exchange': (exchange,   (2.68, 2.44, 1.93, .77, 1.39)),
    'fishery':  (fishery,    (2.56, 2.36, 2.78, .79, 1.58)),
    'range':    (range_wool, (2.92, 2.53, 2.28, .79, 1.47)),
    'lodge':    (lodge,      (2.66, 2.48, 2.21, .76, 1.41)),
    'homes':    (homes,      (2.44, 2.41, 2.24, .78, 1.52)),
    'loom':     (loom,       (1.34, 2.53, 2.21, .79, 1.68)),
    'glass':    (glass,      (2.86, 2.57, 3.04, .96, 1.91)),
    'coolant':  (coolant,    (3.13, 2.45, 2.29, .78, 1.77)),
}
