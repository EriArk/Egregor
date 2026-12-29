# SPDX-License-Identifier: GPL-3.0-or-later
"""Gathered screens, bunched sailcloth and the small ritual of hanging ribbons."""
from math import cos, pi, sin, tau

from studio import (ALLOY, BRASS, CANVAS, CREAM, DYE, FABRIC, FESTOON, GOLD, HONEY,
                    LIGHT, LIT, MALT, MILK, MINT, O, OAK, SIDES, TEAL, TRADE, WOOD, add,
                    biconvex, bob, box, cyl, ell, meshes, mix, norm, place, polygon,
                    roll, rosette, shade, strand, tube, turn, yaw)


def scallop(a, b, height, bow, mat, n=23):
    # Draped return over a rod, with a graduated, rolled bottom seam.
    m = meshes[mat]
    upper = strand(a, b, bow, n)
    seams = []
    rows = []
    for j in range(8):
        row = []
        f = j/7
        for i, p in enumerate(upper):
            t = i/n
            wave = sin(t*tau*5)
            fall = height*(.58+.42*sin(t*pi)+.052*wave)
            q = add(p, (0, -f*fall, .077*sin(f*pi)+.04*wave*(.54+.46*f)))
            nrm = norm((-.867*cos(t*tau*5), .29*cos(f*pi), 1))
            row.append(m.vertex(q, nrm, shade(MILK, .851+.149*wave), 2*t, f))
            if j==7:
                seams.append(q)
        if rows:
            m.connect(rows, row)
        rows = row
    tube(seams, .018, HONEY, CANVAS, 5)
    for i in range(1, len(seams), 3):
        x, y, z = seams[i]
        turn((x, y-.078, z), [(0, .031), (.054, .017), (.074, .022)], GOLD, CANVAS, 5)


def drape(side, length, spread, high, pleats, mat):
    """Bunched curtains, trimmed hem and a weighted tassel at the gathering."""
    row, edge, sash = [], [], []
    m = meshes[mat]
    for j in range(16):
        f = j/15
        g = abs(f-.667)/.667
        w = spread*(.218+.782*g)
        r = []
        for i in range(5*pleats+1):
            t = i/(5*pleats)
            wave = sin(pleats*t*tau)
            p = ((3.539-w*t)*side, high-f*length+.052*f*wave,
                 -4.102+.061*wave*(.669+.331*g))
            normal = norm((side*1.07*cos(pleats*t*tau), .161*wave, 1))
            r.append(m.vertex(p, normal, shade(MILK, .879+.115*wave), t, f*2))
            if j==10:
                sash.append(add(p, (0, 0, .014)))
            if i==5*pleats:
                edge.append(p)
        if row:
            m.connect(row, r)
        row = r
    tube(edge, .017, GOLD, CANVAS, 5)
    tube(sash, .036, BRASS, CANVAS, 6)
    p = add(sash[-1], (-side*.111, -.158, .004))
    tube([sash[-1], add(p, (.049*side, .119, 0)), p], .014, CREAM, CANVAS, 5)
    turn(add(p, (0, -.153, 0)), [(0, .048), (.119, .022), (.152, .029)], HONEY, CANVAS, 7)
    bob(p, .042, BRASS)


def screens(layout):
    if layout=="gallery":
        # A great draw rope across the upper arcade and three folded valances.
        a = (-3.667, 3.622, -4.144)
        b = (3.667, 3.622, -4.144)
        tube([a, b], .045, MALT, WOOD, 7)
        for i in range(3):
            scallop(mix(a, b, i/3), mix(a, b, (i+1)/3), .317, .23, FABRIC, 30)
        for s in SIDES:
            drape(s, 2.738, .941, 3.585, 5, TRADE)
    elif layout=="mews":
        # Two narrow blinds. The centre remains a clear patch of sky.
        for s in SIDES:
            drape(s, 2.103, 1.13, 3.203, 6, FABRIC)
            a = (1.374*s, 3.3, -4.146)
            b = (3.662*s, 3.3, -4.146)
            cyl(a, b, .043, BRASS, ALLOY, 6)
            scallop(a, b, .264, .223, TRADE)
            # Tied slats, rolled up on the small side lights.
            with place((4.504*s, 2.693, -2.245), yaw(-s*pi/2)):
                for j in range(7):
                    box((0, -.081*j, 0), (2.52, .065, .037), OAK, WOOD, .007)
                for q in SIDES:
                    tube([(q*.943, .19, .044), (q*.943, -.554, .044)], .021, CREAM, CANVAS, 5)
    else:
        # Asymmetric tall screen on the outside bend, swept to the left.
        drape(-1, 2.803, 1.514, 3.674, 7, TRADE)
        drape(1, 1.81, .611, 3.003, 4, FABRIC)
        a = (-3.687, 3.74, -4.154)
        b = (3.662, 3.067, -4.154)
        cyl(a, b, .047, BRASS, ALLOY, 7)
        for i in range(4):
            scallop(mix(a, b, i/4), mix(a, b, (i+1)/4), .23, .294, FABRIC if i%2 else TRADE)
    for s in SIDES:
        # Fabric partition between the service counter and the walk-around bay.
        with place((s*4.496, 2.78, -1.128), yaw(-s*pi/2)):
            width = .741 if layout=="gallery" else .459
            n = 4 if layout!="elbow" or s==1 else 8
            for i in range(n):
                x = -s*width*((i+.5)/n-.5)
                h = 1.273+.392*sin(pi*(i+.5)/n)
                box((x, -.5*h, .032*sin(2.*i)), (width/n-.004, h, .03), MILK,
                    DYE if i%2 else TRADE, .006)
                box((x, .062-h, .038*sin(2.*i)), (width/n, .045, .039), GOLD, ALLOY, .009)


def ribbons():
    # Entering preparations drapes the high timbers. Nothing hangs into a lane.
    for s in SIDES:
        a = (3.65*s, 3.299, -3.912)
        b = (3.523*s, 3.627, .718)
        c = (3.728*s, 3.237, 3.606)
        for end in (a, b, c):
            tube([end, (4.458*s, end[1]-.059, end[2])], .024, BRASS, ALLOY, 6)
            bob(end, .052, GOLD)
        for head, tail in ((a, b), (b, c)):
            thread = strand(head, tail, .39, 22)
            tube(thread, .017, HONEY, CANVAS, 5)
            for j in range(1, 22, 2):
                x, y, z = thread[j]
                height = .244 if j%4==1 else .168
                with place((x, y, z), yaw(-s*pi*.41)):
                    t = (z-tail[2])/(head[2]-tail[2])
                    w = .03*abs(z-head[2])/max(t, .74)
                    mat = FESTOON if j%4==1 else TRADE
                    polygon([(-.083-w*.21, .001, 0), (0, -height, .036), (.083+w*.21, .006, 0)], MILK, mat)
                    bob((0, -.059, .012), .024, GOLD, ALLOY)


def wreaths():
    # The first shared meal leaves a flower chain over the two return arches.
    for s in SIDES:
        with place((s*4.475, 2.69, -2.24), yaw(-s*pi/2)):
            path = strand((-1.24, .165, 0), (1.24, .165, 0), .403, 26)
            tube(path, .035, TEAL, CANVAS, 6)
            for i in range(1, 26):
                with place(add(path[i], (0, 0, .017)), roll(.693*i)):
                    if i%4==1:
                        rosette(O, .125, 7, CREAM if i%8==1 else MILK, LIT if i%8==1 else TRADE)
                    else:
                        biconvex((0, .054, 0), .042, .119, MINT, CANVAS)
            for x in (-.9, 0, .9):
                q = path[round((x+1.24)*26/2.48)]
                tube([q, add(q, (0, -.157, 0))], .011, GOLD, ALLOY, 5)
                ell(add(q, (0, -.211, 0)), (.052, .093, .052), HONEY, LIGHT, 8, 4)
