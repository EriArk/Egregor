# SPDX-License-Identifier: GPL-3.0-or-later
"""Three building traditions with the same clear floor and service openings."""
from math import cos, pi, sin, tau

from studio import (ALLOY, BARK, BRASS, CHESTNUT, COPPER, CREAM, DYE, ENAMEL, GOLD, INK,
                    IRON, LIT, MALT, MINT, O, OAK, PLAIN, SIDES, TEAL, WOOD, add, bar,
                    biconvex, box, cyl, disc, ell, hoop, lantern, norm, place, polygon,
                    ring, roll, rosette, rr, shade, slab, tube, turn, yaw)

# Key stations of the soffit, measured from the ridge to the wall. Shorter
# secondary ribs and braces leave the vault open above the two serving bays.
RIDGE = {
    "terrace": [(4.63*sin(i*pi/20), 3.23+1.52*cos(i*pi/20)) for i in range(11)],
    "estuary": [(0, 4.878), (.62, 4.538), (1.47, 4.43), (2.28, 4.302),
                (2.945, 4.16), (3.63, 3.964), (4.16, 3.676), (4.61, 3.342)],
    "basin": [(0, 4.648), (1.457, 4.648), (2.108, 4.328), (3.21, 4.328),
              (4.04, 3.7), (4.633, 3.424)],
}
TRIM = {
    "terrace": ("eab685", "c47749", "b65432", "ffc375"),
    "estuary": ("638b84", "37676c", "286069", "70c8bc"),
    "basin": ("7e70a1", "56517a", "39416d", "cec8ff"),
}


def ribs(style):
    light, dark, frame, pale = TRIM[style]
    curve = RIDGE[style]
    for s in SIDES:
        for i in range(1, len(curve)):
            u, a = curve[i-1]
            v, b = curve[i]
            n = norm((s*(b-a), u-v, 0))
            for k in range(5):
                z = -4.35+k*1.744
                # Each coffer is a true strip of the roof, including the facets.
                color = shade(light if (k+i)%2 else dark, rr(.941, 1.024))
                polygon([(s*u, a, z), (s*v, b, z), (s*v, b, z+1.745),
                         (s*u, a, z+1.745)], color, PLAIN, n)
            if i>1:
                slab((s*u, a-.024, 0), (.072, .067, 8.77), BARK)
                slab((s*u, a-.061, 0), (.024, .038, 8.768), pale, ALLOY)
        for z in (-3.855, -2.517, -.306, 1.74, 3.741):
            half = [(x*s, y-.115, z) for x, y in curve]
            if style == "terrace":
                for j, (a, b) in enumerate(zip(half, half[1:])):
                    bar(a, b, .182, .201, frame if j%2 else OAK, WOOD, .016)
                tube([add(p, (0, -.092, 0)) for p in half], .042, CHESTNUT, WOOD, 7)
            elif style == "estuary":
                # Keel and paired bent gunwales, strapped below each fork.
                tube(half, [.11, .087, .081, .091, .098, .118, .136, .161], BARK, WOOD, 8)
                tube([add(p, (0, -.137, 0)) for p in half], .039, OAK, WOOD, 6)
                for u in (1, 4, 6):
                    block = add(half[u], (0, -.051, 0))
                    box(block, (.092, .298, .238), BRASS, ALLOY)
            else:
                for j, (a, b) in enumerate(zip(half, half[1:])):
                    bar(a, b, .224, .281, INK, ALLOY)
                    bar(add(a, (0, -.114, 0)), add(b, (0, -.114, 0)), .063, .289,
                        pale if j==1 or j==3 else GOLD, LIT if j==1 else ALLOY)
                    if j:
                        box(a, (.138, .326, .33), COPPER, ALLOY, .036)
        if style == "estuary":
            for z in (-2.517, 1.74):
                for t in SIDES:
                    tube([(4.383*s, 3.18, z), (4.01*s, 3.56, z+t*.095),
                          (3.54*s, 3.859, z+t*.406), (2.29*s, 4.205, z+t*.936)],
                         [.112, .111, .082, .036], MALT, WOOD, 8)
    box((0, curve[0][1]-.149, 0), (.293, .197, 8.643), CHESTNUT)
    box((0, curve[0][1]-.232, 0), (.147, .089, 8.635), GOLD, ALLOY)


def arch(style, x, span, rise):
    """Full arch including the spandrel, fanlight and its local glazing bars."""
    light, dark, frame, pale = TRIM[style]
    if style == "terrace":
        pts = [(-cos(j*pi/18), sin(j*pi/18)) for j in range(19)]
    elif style == "estuary":
        half = [(sin(j*pi/14), .73*cos(j*pi/14)+.27*(1-j/7)**2) for j in range(8)]
        pts = [(-u, h) for u, h in half[:0:-1]]+half
    else:
        pts = [(-1, 0), (-.83, .532), (-.45, .969), (0, 1.),
               (.45, .969), (.83, .532), (1, 0)]
    with place((x, 2.519, -4.245)):
        p = [(u*span, h*rise, 0) for u, h in pts]
        for i, (a, b) in enumerate(zip(p, p[1:])):
            polygon([a, b, (b[0], 2.53, 0), (a[0], 2.53, 0)],
                    shade(light if style=="terrace" else dark, rr(.92, 1.04)), PLAIN)
            stone = frame if i%2 else dark
            bar(a, b, .175, .318, stone if style=="terrace" else BARK, WOOD, .012)
            bar(add(a, (0, 0, .17)), add(b, (0, 0, .17)), .071, .043,
                GOLD if style!="estuary" else OAK, ALLOY)
        tube([add(q, (0, -.087, .068)) for q in p], .031, BRASS, ALLOY, 6)
        if style=="terrace":
            # Limewashed radiating lunette with a central shell boss.
            for j in range(2, 18, 2):
                u = p[j]
                bar((0, 0, -.061), (u[0], u[1], -.061), .061, .073, MALT, WOOD, .009)
                biconvex((u[0]*.79, u[1]*.79, -.03), .087, .148, CREAM, LIT)
            tube([(q[0]*.43, q[1]*.43, -.014) for q in p], .037, COPPER, ALLOY, 6)
            disc((0, .174, .01), .226, TEAL, depth=.14)
            rosette((0, .174, .022), .186, 9)
        elif style=="estuary":
            for sign in SIDES:
                tube([(sign*.827*span, .015, 0), (sign*.52*span, .342*rise, 0),
                      (sign*.148*span, .567*rise, 0), (0, rise, 0)], .042, OAK, WOOD, 7)
            ring((0, .372*rise, .02), .244*rise, .036, GOLD)
            biconvex((0, .372*rise, .067), .091, rise*.187, MINT, LIT)
        else:
            for k in (.47, .77):
                for j in range(len(p)-1):
                    a, b = p[j:j+2]
                    bar((k*a[0], k*a[1], 0), (k*b[0], k*b[1], 0),
                        .038, .075, BRASS, ALLOY)
            for j in range(1, 6):
                a = p[j]
                bar((0, 0, -.015), (a[0], a[1], -.015), .068, .067, IRON, ALLOY)
                with place((a[0]*.772, a[1]*.772, .043), roll(-.49*(j-3))):
                    biconvex(O, .124, .181, MINT, LIT)
        t = (0, rise+.023, .195)
        disc(t, .133, INK, ENAMEL, .078, 10)
        rosette(add(t, (0, 0, .008)), .111, 7, GOLD)


def transom(style):
    if style=="terrace":
        arch(style, 0, 3.706, 1.41)
    elif style=="estuary":
        arch(style, 0, 1.41, 1.626)
        for s in SIDES:
            arch(style, 2.558*s, 1.15, 1.031)
    else:
        arch(style, 0, 2.34, 1.458)
        for s in SIDES:
            arch(style, 3.023*s, .687, .689)
    # Raised terminal blocks frame a contrasting painted fascia above the windows.
    for s in SIDES:
        with place((3.8*s, 2.486, -4.123)):
            box(O, (.603, .391, .192), BARK)
            box((0, .143, .033), (.719, .074, .159), COPPER, ALLOY)
            rosette((0, -.028, .099), .14, 8, GOLD)


def range_hood(style, s):
    """Flues and the pantry overmantel, carved in matching local construction."""
    _, dark, frame, pale = TRIM[style]
    with place((4.4*s, 0, .8), yaw(-s*pi/2)):
        box((0, 2.244, .194), (2.39, .102, .432), BARK)
        box((0, 2.22, .367), (2.373, .058, .08), BRASS, ALLOY)
        if style=="estuary":
            # Swept copper canopy held by two ship knees.
            for q in SIDES:
                curve = [(0, 2.873, .275), (q*.368, 2.714, .275),
                         (q*.697, 2.576, .275), (q*1.142, 2.516, .275)]
                for a, b in zip(curve, curve[1:]):
                    polygon([a, b, (b[0], 2.276, .275), (a[0], 2.276, .275)], frame, DYE)
                tube(curve, .081, COPPER, ALLOY, 8)
                tube([(q*.638, 2.31, .248), (q*.762, 2.608, .248),
                      (q*.818, 3.288, .248), (q*.982, 3.58, .248)], .064, BRASS, ALLOY, 7)
                for j in range(4):
                    biconvex((q*(.538+j*.15), 2.392, .299), .044, .097, pale)
        elif style=="terrace":
            for k, (w, h) in enumerate(((2.188, .136), (1.896, .181), (1.515, .155), (1.17, .163))):
                y = (2.337, 2.488, 2.649, 2.801)[k]
                box((0, y, .124), (w, h, .321), shade(frame, 1.+.092*k), PLAIN)
                box((0, y-h*.43, .185), (w+.074, .032, .294), pale, ENAMEL)
            for j in SIDES:
                for i in range(3):
                    turn((j*(.595+.156*i), 2.34, .343), [(0, .054), (.057, .068),
                         (.119, .039), (.162, .015)], GOLD, ALLOY, 8)
        else:
            for j in range(-5, 6):
                x = .193*j
                h = .252+.539*(1-abs(j)/5)**1.41
                box((x, 2.269+h*.5, .128), (.184, h, .306), frame, ENAMEL)
                box((x, 2.27+h, .169), (.196, .06, .351), GOLD, ALLOY)
                biconvex((x, 2.307+h*.55, .294), .041, h*.28, pale, LIT)
        if s<0:
            box((0, 3.128, .106), (.689, 1.21, .249), dark, PLAIN, .032)
            for j in SIDES:
                cyl((.181*j, 2.66, .198), (.181*j, 3.91, .198), .147, COPPER, ALLOY, 12)
                for y in (2.931, 3.329):
                    turn((.181*j, y, .198), [(0, .164), (.091, .164)], BRASS, ALLOY, 12)
        for q in SIDES:
            box((q*.966, 1.968, .339), (.156, .08, .159), BRASS, ALLOY)
            lantern((q*.966, 1.996, .373), .087, style)
        # Hold the trade's centrepiece against a dark enamel medallion.
        disc((0, 2.506, .364), .256, INK, ENAMEL, .157, 24)
        ring((0, 2.506, .371), .243, .021, BRASS)


def crown(style):
    """Open-centred hanging wheel over the table and matching entry light."""
    for z, floor, k in ((-1.38, 2.534, .194), (2.26, 2.72, .154)):
        with place((0, floor, z)):
            h = RIDGE[style][0][1]-floor-.192
            cyl((0, k*2, 0), (0, h, 0), .034, BRASS, ALLOY, 8)
            turn((0, h-.19, 0), [(0, .057), (.137, .228), (.23, .229)], MALT, WOOD, 10)
            lantern(O, k, style)
            if z>0:
                continue
            n = {"estuary": 6, "terrace": 5, "basin": 4}[style]
            hoop((0, .368, 0), .469, .035, BRASS, ALLOY, 18, 7)
            hoop((0, .436, 0), .469, .019, OAK, WOOD, 18, 6)
            for j in range(n):
                with place(B=yaw(tau*(j+.5)/n)):
                    tube([(0, .444, .48), (0, .59, .443), (0, .891, .135), (0, 1.09, .038)],
                         .019, COPPER, ALLOY, 6)
                    cyl((0, .226, .473), (0, .467, .473), .021, BRASS, ALLOY, 7)
                    lantern((0, .058, .473), .083, style)
                    ell((0, .024, .473), (.039, .069, .039), MINT, LIT, 8, 4)


def vault(style):
    ribs(style)
    transom(style)
    for s in SIDES:
        range_hood(style, s)
    crown(style)
