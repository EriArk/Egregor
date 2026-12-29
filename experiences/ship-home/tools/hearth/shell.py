# SPDX-License-Identifier: GPL-3.0-or-later
"""Continuous floor and reveal depths. All joinery leans into the wall cavities."""
from math import cos, pi, sin

from studio import (ALLOY, BARK, BRASS, CANVAS, CHESTNUT, CREAM, DYE, ENAMEL, GOLD,
                    HONEY, INK, IRON, KNOTS, LIGHT, LIT, MALT, MAROON, MILK, MINT, O,
                    OAK, PANE, PILE, PLAIN, RED, SIDES, TEAL, WOOD, Y, bar, biconvex,
                    bob, box, choose, disc, face, fern, lantern, meshes, pitch, place,
                    potted, ring, rosette, rounded, rr, shade, slab, spindle, yaw)


def carpet(x, z, w, d, wide):
    y = .007
    mat = PILE if wide else KNOTS
    m = meshes[mat]
    m.quad(*[m.vertex((x+(u-.5)*w, y, z+(v-.5)*d), Y, MILK, u, v)
             for u, v in ((0, 0), (1, 0), (1, 1), (0, 1))])
    selvedge = w if wide else d
    with place((x, y, z), yaw(pi/2 if wide else 0)):
        edge = (d if wide else w)*.5
        for s in SIDES:
            for j in range(44):
                along = selvedge*(j-21.5)/44
                # Worn handles of the runner are warp threads, flush with the floor.
                box((s*(edge+.044), -.004, along), (rr(.078, .132), .007, .03),
                    CREAM if j%3 else HONEY, CANVAS, 0)


def boards():
    slab((0, -.144, 0), (9.01, .231, 8.3), BARK)
    for i in range(31):
        x = (i-15)*.287
        a = -4.081
        b = a+rr(.64, 2.67)
        while a < 4.076:
            if b>3.656:
                b = 4.082
            color = shade(choose(["a05737", "99523a", "89432e", "b0653b"]), rr(.878, 1.113))
            box((x, -.029, (b+a)/2), (.286, .058, b-a-.002), color, WOOD, .005)
            a, b = b, b+rr(1.9, 3.4)
    for s in SIDES:
        for k in (0, 1):
            slab((3.881*s, .001, -.833+.058*k), (1.013, .003, .024), BRASS, ALLOY)
        for z in (-2.18, 2.776):
            with place((3.666*s, .002, z), pitch(-pi/2)):
                ring(O, .223, .006, BRASS, n=24)
                rosette(O, .174, 9, OAK, WOOD)
    carpet(0, 1.952, 1.72, 3.37, False)
    carpet(0, -1.38, 5.35, 2.746, True)


def joinery(p, w, h):
    with place(p):
        slab((0, h/2, -.218), (w, h, .19), "e4ad77", PLAIN)
        box((0, .093, -.056), (w, .186, .112), CHESTNUT)
        box((0, .411, -.087), (w, .462, .061), MALT)
        count = max(1, round(w/.352))
        for i in range(count):
            box((w*((i+.5)/count-.5), .391, -.05), (w/count-.007, .414, .043),
                OAK if i%3 else MALT, WOOD, .012)
        for y, size, color in ((.633, .052, BRASS), (.681, .049, CHESTNUT)):
            box((0, y, -.061), (w, size, .12), color, WOOD, .012)


def glazed(p, w, h, slots):
    """Fluted panes flanked by pairs of hung-out quarter lights."""
    with place(p):
        face((0, 0, -.37), w, h, MILK, PANE)
        for s in SIDES:
            box((w*s*.5, 0, -.227), (.109, h+.092, .449), CHESTNUT)
            box((0, h*s*.5, -.224), (w+.186, .123, .44), MALT)
            box((0, h*s*.5+.039, -.039), (w+.212, .028, .066), BRASS)
        for i in range(slots+1):
            x = (i/slots-.5)*w
            box((x, 0, -.268), (.043, h, .111), TEAL, ENAMEL, .007)
        for j in SIDES:
            y = h*.292*j
            slab((0, y, -.278), (w, .028, .081), BRASS, ALLOY)
            for i in range(slots):
                x = w*((i+.5)/slots-.5)
                biconvex((x, y, -.223), w/slots*.34, .148, HONEY, LIT)
                for s in SIDES:
                    bar((x, y-.174*j, -.22), (x+s*w*.5/slots, y, -.22),
                        .021, .045, IRON, ALLOY)


def side(s):
    with place((s*4.40, 0, -2.245), yaw(-s*pi/2)):
        joinery((0, 0, 0), 2.633, .752)
        glazed((0, 1.81, 0), 2.619, 2.123, 5)
        slab((0, 3.968, -.251), (2.781, 2.231, .236), "eab989", PLAIN)
        # A real, inset sill. The low relief stays behind the wall plane.
        for j in range(3):
            x = s*(.389+.289*j)
            h = (.202, .364, .26)[j]
            fern(potted((x, .813, -.172), .107, h, (TEAL, MALT, MILK)[j]), h*.89)
    with place((s*4.40, 0, 0), yaw(-s*pi/2)):
        for centre, w in ((-3.832, .563), (-.664, .551), (.8, 2.441),
                          (2.25, .502), (3.75, .509)):
            joinery((centre*s, 0, -.009 if w>2 else 0.), w, 5.045)
        for z in (-3.636, -.797, 2.208, 3.731):
            box((s*z, 1.92, -.078), (.143, 3.84, .153), CHESTNUT)
            box((s*z, 1.92, -.027), (.047, 3.84, .048), OAK)
            for h in (.781, 2.923):
                box((s*z, h, -.093), (.191, .127, .18), GOLD, ALLOY)
        joinery((3*s, 0, 0), 1.074, .87)
        glazed((3*s, 1.88, 0), 1.064, 2.066, 3)
        slab((3*s, 3.94, -.243), (1.111, 2.082, .251), "eab989", PLAIN)
        box((0, 3.111, -.076), (8.15, .133, .142), MALT)
        box((0, 3.195, -.059), (8.15, .044, .113), GOLD, ALLOY)


def gallery():
    """Main glazed opening, from the low wainscot to the family-specific fanlight."""
    with place((0, 0, -4)):
        joinery(O, 8.9, .731)
        box((0, .723, -.283), (7.72, .137, .561), MALT)
        box((0, .738, -.066), (7.71, .083, .129), OAK)
        for s in SIDES:
            joinery((4.08*s, 0, -.014), .907, 5.056)
            box((3.676*s, 1.776, -.256), (.224, 2.193, .493), CHESTNUT)
            # Carved stone corbel and fluted column, outside the walking hull.
            spindle((3.945*s, .792, -.248), 2.79, .222, "dc995c", 12)
            for y in (.821, 3.34):
                box((3.947*s, y, -.261), (.53, .182, .513), CHESTNUT)
                box((3.947*s, y+.084, -.261), (.569, .044, .51), BRASS, ALLOY)
            with place((s*3.029, .797, -.227)):
                fern(potted(O, .161, .291, TEAL), .342)
        for x in (-2.34, -1.41, 1.41, 2.34):
            thick = .128 if abs(x)<2 else .054
            box((x, 1.632, -.333), (thick, 1.789, .202), MALT)
            box((x, 1.629, -.238), (thick*.35, 1.752, .05), GOLD, ALLOY)
            for y in (.887, 2.403):
                box((x, y, -.32), (thick+.079, .122, .241), CHESTNUT)
        for y, h, color in ((.982, .042, TEAL), (2.452, .091, BARK), (2.508, .027, GOLD)):
            box((0, y, -.318), (7.41, h, .181), color, WOOD, .009)
        # Brass vine transoms stay outside the conversation band.
        for i in range(20):
            x = (i-9.5)*.357
            for j in SIDES:
                bar((x, 2.291, -.276), (x+j*.178, 2.45, -.276),
                    .027, .054, GOLD if i%2 else MALT, ALLOY)
            biconvex((x, 2.391, -.237), .039, .071, HONEY if i%2 else MINT, LIT)


def gate():
    """Heavy double leaves below a wheel of warm porch light."""
    with place((0, 0, -.31)):
        slab((0, 1.35, -.102), (2.044, 2.72, .123), INK)
        for i in range(10):
            x = (i-4.5)*.19
            box((x, 1.276, -.011), (.185, 2.562, .094),
                shade(MILK, rr(.76, 1.)), DYE, .013)
        for s in SIDES:
            box((s*.961, 1.315, .062), (.181, 2.689, .413), CHESTNUT, WOOD, .028)
            box((s*.891, 1.284, .109), (.091, 2.617, .343), OAK)
            box((s*.049, 1.274, .056), (.086, 2.51, .066), CHESTNUT)
            box((s*.584, .406, .065), (.449, .379, .061), MALT)
            for y in (.179, .696, 1.462, 2.011):
                box((s*.455, y, .064), (.887, .103, .061), BARK)
                for t in (.194, .44, .724):
                    disc((t*s, y, .105), .026, BRASS, n=8)
            disc((.238*s, 1.067, .102), .134, INK, ENAMEL, depth=.052)
            ring((.238*s, 1.053, .174), .078, .018, BRASS)
            bob((.238*s, 1.127, .161), .034, GOLD)
            box((.466*s, 1.758, .063), (.626, .374, .081), CREAM, PANE)
            for i in range(3):
                for q in SIDES:
                    x = .464*s+(i-1)*.206
                    bar((x-.095, 1.758+q*.163, .117), (x+.095, 1.758-q*.163, .117),
                        .031, .061, GOLD, ALLOY)
        for j in range(16):
            bar((.958*cos(j*pi/16), 1.919+.645*sin(j*pi/16), .236),
                (.958*cos((j+1)*pi/16), 1.919+.645*sin((j+1)*pi/16), .236),
                .16, .116, MALT if j%2 else BRASS, WOOD, .009)
        disc((0, 2.189, .172), .282, INK, depth=.169)
        ring((0, 2.189, .18), .252, .017, GOLD)
        rosette((0, 2.189, .185), .221, 8, "ffda7e", LIGHT)
        box((0, 2.623, .029), (2.067, .122, .456), CHESTNUT)


def press(left):
    """Open airing presses with folded throws and keepsakes, recessed at the entrance."""
    w = 2.443
    slab((0, 1.729, -.596), (w, 2.347, .153), BARK)
    for s in SIDES:
        box((w*.5*s, 1.804, -.271), (.108, 2.191, .518), MALT)
    for i in range(4):
        y = .784+.62*i
        box((0, y, -.273), (w, .073, .524), MALT)
        box((0, y, -.045), (w, .032, .058), BRASS, ALLOY)
    for j in range(3):
        y = .822+.62*j
        side = (-1 if j%2 else 1) * (-1 if left else 1)
        for i in range(3):
            col = choose([OAK, INK, TEAL, RED, CREAM])
            x = side*(.446+i*.264)
            if (j+i)%3:
                h = rr(.248, .436)
                potted((x, y, -.281), .122, h, col)
            else:
                for q in range(3):
                    box((x+.072*(q-1), y+.18, -.212), (.064, .36+rr(-.062, 0), .261), col, CANVAS, .008)
                    slab((x+.072*(q-1), y+.114, -.077), (.064, .034, .013), GOLD, ALLOY)
        if j==1:
            with place((-.59*side, y, -.261)):
                lantern(O, .195, "estuary")
        else:
            for i in range(3+j%2):
                x = side*rr(-.751, -.601)
                col = (MAROON, HONEY, TEAL, MALT)[i]
                rounded((x, y+.065+.128*i, -.257), (rr(.687, .872), .127, .46), col, CANVAS, .092, .038, 2)
                for s in SIDES:
                    box((x+s*.232, y+.068+.128*i, -.03), (.041, .089, .015), CREAM, CANVAS, .006)
    for s in SIDES:
        box((.337*s, 1.706, -.282), (.059, 1.839, .473), CHESTNUT)


def entrance():
    with place((0, 0, 4), yaw(pi)):
        gate()
        slab((0, 3.739, -.236), (9.404, 2.234, .295), "e1ae77", PLAIN)
        for s in SIDES:
            joinery((s*1.248, 0, 0), .479, 2.719)
            joinery((s*4.277, 0, 0), .81, 2.722)
            joinery((s*2.694, 0, 0), 2.526, .815)
            with place((s*2.694, 0, 0)):
                press(s<0)
            box((s*1.226, 1.795, -.065), (.341, 1.891, .126), MALT)
            for i in range(5):
                rosette((s*1.226, 1.023+i*.337, -.024), .124, 6, CREAM if i%2 else GOLD)
        box((0, 2.737, -.117), (9.016, .17, .214), BARK)
        box((0, 2.837, -.096), (9.042, .047, .186), BRASS, ALLOY)


def casing():
    # Outer casing behind the open presses and glazing. Solid jambs continue
    # right into the two returns where the wainscot thins above hand height.
    slab((0, -.216, 0), (10.192, .175, 10.224), BARK)
    slab((0, 5.127, 0), (10.192, .165, 10.224), CHESTNUT)
    slab((0, 2.47, 4.93), (10.164, 5.456, .193), BARK)
    for s in SIDES:
        slab((s*4.979, 2.47, 0), (.232, 5.456, 10.187), TEAL)
        for t in SIDES:
            with place((s*4.508, 0, t*4.104)):
                box((0, 2.226, 0), (.212, 4.536, .229), CHESTNUT)
                box((-.075*s, 2.023, -.071*t), (.059, 4.097, .074), MALT)
                for y in (.709, 2.931):
                    box((0, y, 0), (.231, .105, .242), BRASS, ALLOY)
