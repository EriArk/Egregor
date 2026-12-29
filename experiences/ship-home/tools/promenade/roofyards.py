# SPDX-License-Identifier: GPL-3.0-or-later
"""Less formal rooftop additions for the house across the street and
the plot where the household grows herbs. No second public entrance."""
from math import cos, pi, sin

from kit import (ALLOY, CORD, CORE, ENAMEL, GOLD, MIDDLE, NEAR, POT, SIDES, SKYLINE, WOOD, add,
                 cyl, ell, level, tube, turn)
from lofts import blossom_box, hatch
from pottery import (AQUA, BRONZE, HONEY, NIGHT, WALNUT, arc, batten, cabochon, cord, fold, leaf, roundel,
                     spar, spray, window)


def laundry(style):
    colour = {"terrace": "78994c", "estuary": "408977", "basin": "6986ac"}[style]
    height = {"terrace": 3.094, "estuary": 3.396, "basin": 2.981}[style]
    p = (-1.273, height, .721)
    q = (1.261, 3.124, .721)
    with level(CORE):
        for x, y, z in (p, q):
            spar((x, 1.732, z), (x, y+.128, z), .079)
            spar((x, y-.184, z), (x, 1.831, -.351), .066)
            ell((x, y+.123, z), (.069, .087, .069), HONEY, ALLOY, 6, 4)
        line = cord(p, q, .157, .011, WALNUT, 25)
        for j in range(6):
            a, b = line[1+j*4], line[4+j*4]
            fold(a, b, [.238, .386, .291, .363, .228, .41][j], scallop=.038)
        if style == "terrace":
            batten((-.451, 2.376, -.044), (1.147, .522, .983), "e6bb79", WOOD)
            batten((-.451, 2.658, -.044), (1.329, .091, 1.232), "95392a", ENAMEL)
            window((-.451, 2.409, .462), .846, .321, NIGHT)
        elif style == "estuary":
            tube(arc((-.31, 2.086, .157), .756, .692), .087, WALNUT, WOOD, 6)
            batten((-.31, 2.209, .134), (1.31, .461, .736), colour, ENAMEL)
        else:
            # Point the two open racks down into the original valley.
            for s in SIDES:
                spar((s*.234, 2.122, .124), (s*1.436, 2.562, .124), .136, NIGHT, ENAMEL, 1.002)
    if style == "estuary":
        for x in (-.65, .022):
            hatch((x, 2.246, .539), .138)
    with level(MIDDLE):
        for j in range(6):
            for idx in [1+j*4, 4+j*4]:
                batten(add(line[idx], (0, .014, .011)), (.032, .071, .041), GOLD, ALLOY)
        for x, y, z in (p, q):
            for off in (.033, -.078, -.641):
                cyl((x, y+off-.026, z), (x, y+off, z), .066, GOLD, ALLOY, 7)
            spray((x, y-.12, z+.041), -.706, colour)
    # A smaller washroom window on the private landing. The two trailing
    # plants root in its trough, even on houses with no front casement.
    with level(CORE):
        window((.739, .991, 1.318), .831, .482, NIGHT, 2)
        batten((.739, .584, 1.427), (1.028, .151, .286), colour, ENAMEL)
        if style == "basin":
            for s in SIDES:
                for z in (-.284, .527):
                    spar((s*.329, 1.807, z), (s*.329, 2.16, z), .058, BRONZE, ALLOY)
                    spar((s*1.277, 1.936, z), (s*1.277, 2.514, z), .054, BRONZE, ALLOY)
    with level(MIDDLE):
        batten((.739, .639, 1.442), (1.07, .039, .298), GOLD, ALLOY)
        for s in SIDES:
            x = .739 + s*.414
            spar((x, .403, 1.291), (x, .546, 1.513), .052, NIGHT, ENAMEL)
            cabochon((x, .571, 1.569), .037, HONEY, n=6)
        for j in range(7):
            x = .739 + (j-3)*.126
            leaf((x, .655, 1.492), (.064*(-1)**j, .086, .068), .046, "819a3b")
    with level(NEAR):
        for s in SIDES:
            spray((.739+s*.432, .645, 1.572), -.311, "809b3b", "ffbd8c")


def nursery(style):
    # The greenhouse vault may have a rounded ridge, flat top or butterfly
    # seams. The anchors penetrate the glass down to the corner rails.
    with level(CORE):
        for s in SIDES:
            x = 1.224*s
            for z in [-.706, .821]:
                spar((x, 1.775, z), (x, 2.684, z), .074, NIGHT, ENAMEL)
            batten((x, 2.661, .046), (.11, .096, 1.776), BRONZE, ALLOY)
        for z in [-.706, .821]:
            batten((0, 2.673, z), (2.763, .107, .091), NIGHT, ENAMEL)
    if style == "terrace":
        with level(CORE):
            for i in range(4):
                tube(arc((0, 2.652, -.72+i*.521), 1.244, .593, 10),
                     .033, "44694a", ENAMEL, 5)
            for i in range(7):
                t = .174+i*.462
                x, y = 1.245*cos(t), 2.659+.594*sin(t)
                spar((x, y, -.721), (x, y, .858), .052)
        # A few layers of broad foliage replace dozens of tiny leaves
        # once the harness is a couple of pixels tall against the sky.
        with level(SKYLINE):
            for j in range(7):
                a, b = j*pi/7, (j+1)*pi/7
                spar((1.24*cos(a), 2.641+.602*sin(a), .108),
                     (1.24*cos(b), 2.641+.602*sin(b), .108),
                     .218, "6f8f3b" if j%2 else "86a347", ENAMEL, 1.684)
        with level(MIDDLE):
            for i in range(7):
                t = .241+i*.439
                x, y = 1.222*cos(t), 2.655+.59*sin(t)
                spray((x, y, .851), -.264-.224*abs(sin(t)), "719839", "fff4c6")
                for j in range(4):
                    leaf((x, y, .753-j*.363), (.242, .015, .184), .149, "669352")
                    ell((x, y-.147, .756-j*.363), (.089, .136, .086), "ee9433", POT, 6, 4)
    elif style == "estuary":
        with level(CORE):
            for s in SIDES:
                x = .769*s
                batten((x, 2.695, .031), (.717, .103, 1.629), WALNUT)
                turn((x, 2.714, .049), [(0, .286), (.141, .339), (.488, .317),
                     (.578, .188), (.667, .116)], "387777", ENAMEL, 12)
                for y in (2.799, 3.158):
                    cyl((x, y, .054), (x, y+.051, .054), .354, GOLD, ALLOY, 10)
                turn((x, 3.357, .049), [(0, .101), (.186, .487), (.231, .496),
                     (.238, .413), (.074, .071)], "a0552e", ALLOY, 14)
        with level(MIDDLE):
            tube([(-.764, 3.038, .345), (-.764, 2.912, .636), (0, 2.823, .897),
                  (.764, 2.912, .636), (.764, 3.038, .345)], .042, GOLD, ALLOY, 7)
            for j in range(5):
                spray((j*.481-.942, 2.701, .883), -.389, "448366", "f4cc66")
    else:
        with level(CORE):
            for s in SIDES:
                spar((0, 2.698, .821), (s*1.262, 3.292, .821), .078, BRONZE, ALLOY)
                spar((s*1.212, 2.672, .821), (s*1.262, 3.292, .821), .068, BRONZE, ALLOY)
                for j in range(6):
                    z = .718-j*.253
                    spar((s*.049, 2.755, z), (s*1.327, 3.344, z), .081, "426c83" if j%2 else AQUA, CORD, .185)
                spar((s*1.311, 3.339, -.784), (s*1.311, 3.339, .88), .066, GOLD, ALLOY)
        with level(MIDDLE):
            for j in range(5):
                x = -.849+j*.426
                turn((x, 2.362, .894), [(0, .047), (.123, .089), (.24, .044),
                     (.312, .027)], "8de2d1", CORD, 7)
                roundel((x, 2.566, .942), .057, .01, GOLD, 8)
    for s in SIDES:
        with level(MIDDLE):
            spar((s*1.225, 1.934, .823), (s*1.225, 1.976, 1.411), .071, NIGHT, ENAMEL)
        blossom_box((s*1.186, 1.976, 1.457), .687, "f8a86c")
    if style == "terrace":
        with level(SKYLINE):
            # Seen end-on the fruit hangs *below* each of the arch ribs.
            # Keep the lower edge legible with a festoon of broad leaves.
            for i in range(7):
                t = .241+i*.439
                x, y = 1.222*cos(t), 2.655+.59*sin(t)
                batten((x, y-.157, .125), (.206, .26, 1.322), "b9582b", POT)
                batten((x, y-.159, .877), (.242, .42, .139), "77a54a", ENAMEL)
