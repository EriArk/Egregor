# SPDX-License-Identifier: GPL-3.0-or-later
"""Ornaments grown by the mantle. Each species has its own growth geometry."""
from math import sin, cos, sqrt, pi, tau
from sculpt import (X, Y, Z, NACRE, TRIM, LIGHT, SPARK, SILK, GROOVE, GLASS, JEWEL,
                    add, mul, mix, rgb, wash, bend)

CREAM, LEMON, HONEY = 'fff4c9', 'ffec75', 'ffad34'


def orchard(m):
    # A flattened nautiloid. Trace the coiled suture along each cheek
    # of the shell, then run a few hooked growth rings across the dorsum.
    def orb(t, a):
        phi = (t-.5)*(pi-.005)
        r = cos(phi)*(1.+.026*cos(a*14+2*cos(phi)))
        return (143*sin(phi), 204+151*r*sin(a), -52+149*r*cos(a))

    def paint(t, a):
        rib = .5+.5*cos(a*14+2*sin(pi*t))
        return mix(rgb('a82545'), rgb('ff6037'), .46*rib+.25+.22*sin(a))

    m.grid(20, 56, orb, paint, NACRE, 2, keep=(8, 24), flip=True)
    for i, s in enumerate((-1, 1)):
        def scroll(t):
            r = .035+.918*t**1.24
            a = 1.94*tau*t+.32
            return (s*143*sqrt(1.-r*r), 204+151*r*sin(a), -52+149*r*cos(a))

        m.sweep(scroll, lambda t: (4.5+7*t)*min(1., .05+19.*(1.-t)),
                wash(CREAM, LEMON, HONEY, CREAM), GROOVE,
                2, (56, 7), axis=X, keep=(28, 4))
        m.pearl(scroll(.0), 10, CREAM, JEWEL, 2, 2)
        for t in [.77, .801, .832, .863]:
            x, y, z = scroll(t)
            m.pearl((x+s*8, y+12, z), 5.5, CREAM, JEWEL, 2)

        m.pivots[18+i] = (s*12, 341, -54)
        stem = [(s*6, 319, -47), (s*30, 370, -53), (s*82, 397, -71),
                (s*120, 420-i*38, -91+i*92)]
        m.leaf(stem, 37, ['11624f','129458','78dc7d','d8ef71'], 18+i,
               axis=(0, 1, .66), thick=.25, vein='dedf68', shape=(12, 10))
    for k in range(5):
        a = .30+k*.448

        def band(t):
            return orb(.253+.494*t, a+.126*sin(pi*t))

        m.sweep(band, lambda t: .2+5*sin(pi*t)**.6, wash('ffc169', 'ffb149', 'ffc169'),
                TRIM, 2, (16, 6), axis=Y, keep=(8, 3))
    for s in (-1, 1):
        for k in range(3):
            x, y, z = orb(.5+s*(.045+.06*k), 1.04)
            m.pearl((x, y, z+1), 6.-k, CREAM, JEWEL, 2)


def autumn(m):
    # Nine lipped scallops. The radial pleats continue all the way to a
    # rounded, scalloped outer edge and a matching, darker back surface.
    m.egg((0, 159, -56), (149, 92, 119), wash('9f3a32', HONEY, LEMON), NACRE, 2,
          (10, 20), keep=(5, 10))

    def valve(t, u, side=1):
        a = (u-.5)*1.825
        flute = .5-.5*cos(u*tau*9)
        r = (40+t*(226+17*flute+9*cos(3*a)))
        depth = 17+16*flute+29*sin(pi*t)
        return (r*sin(a), 92+r*cos(a), -12-.42*r+side*depth)

    def ochre(t, a):
        u = .5-.5*cos(a*9*tau)
        gradient = mix(rgb('c44227'), rgb('ffab2b'), .68*u+.29*t)
        return mix(gradient, rgb('ffe178'), .47*t*t)

    for s in (-1, 1):
        m.grid(8, 54, lambda t, a: valve(t, a, s), ochre, NACRE, 2, closed=False,
               flip=s < 0, keep=(4, 28))
    m.grid(2, 54, lambda t, a: valve(1., a, 1-2*t), wash(CREAM, HONEY, 'bd4021'),
           TRIM, 2, closed=False, keep=(2, 32))
    for side in (0., 1.):
        m.grid(8, 3, lambda t, a: valve(t, side, 1-2*a), 'df6228', NACRE, 2, closed=False,
               flip=side == 0.)
    m.sweep(lambda t: valve(1., t), 6., wash(HONEY, CREAM, LEMON, CREAM, HONEY), TRIM,
            2, (72, 6), axis=Z, keep=(36, 3))
    for k in range(9):
        u = (k+.5)/9.
        m.sweep(lambda t: valve(t, u), lambda t: 1.+4*sin(t*pi)**.54,
                wash('f37a20', HONEY, LEMON), GROOVE, 2, (10, 5), axis=X, keep=(4, 3))
        m.pearl(add(valve(.89, u), (0, 0, 4)), 10, CREAM, JEWEL, 2, 2)
        m.pearl(add(valve(.81, u), (0, 0, 4)), 5, 'ffe08a', TRIM, 2)
    for i, s in enumerate((-1, 1)):
        m.pivots[18+i] = (s*106, 144, -46)
        m.leaf([(s*95, 142, -48), (s*167, 149, -74), (s*220, 224, -67)],
               31, ['be3524', 'ff6b24', LEMON], 18+i, axis=Y, vein=HONEY)


def quartz(m, foot, normal, radius, colors, joint):
    # Hard-edged elongated hexagonal bipyramids with a coloured heart.
    def section(t):
        return (.04, .94, 1., .88, .008)[round(4*t)]*radius

    m.sweep(lambda t: add(foot, mul(normal, t)), section, wash(*colors), GLASS, joint,
            (4, 6), axis=X, keep=(4, 5), flat=True)
    m.sweep(lambda t: add(foot, mul(normal, .55+.06*t)), lambda t: radius*(.996-.033*t),
            wash(colors[1], colors[2], CREAM), JEWEL, joint, (2, 6), axis=X, lod=1)


def prism(m):
    m.egg((0, 163, -52), (160, 116, 139), wash('1e427b','199cb5','91ffda','edfcec'),
          NACRE, 2, (12, 24), keep=(6, 12))
    aqua = ('215895', '4783f2', '1adbe9', '90ffec', 'fff8c8')
    lilac = ('3b459b', '8547ba', 'b273f8', 'ffc8fd', 'fff6fd')
    pearl = ('354396', '2394cb', '9bffdf', '7ceaff', 'fffde0')
    quartz(m, (0, 188, -84), (6, 238, -13), 61., pearl, 2)
    for i, s in enumerate((-1, 1)):
        m.pivots[18+i] = (s*116, 184, -51)
        quartz(m, (42*s, 172, -94), (92*s, 197-i*26, -7), 48., lilac if i else aqua, 2)
        quartz(m, (83*s, 130, -36), (118*s, 162, -15), 45., aqua if i else lilac, 18+i)
        quartz(m, (47*s, 153, -8), (35*s, 163+i*9, 23), 40., pearl if i else lilac, 2)
        quartz(m, (108*s, 121, -52), (97*s, 74, -56), 34., pearl, 18+i)
        m.leaf([(s*101, 140, 0), (s*148, 172, 14), (s*161, 221, 31)],
               30, ['13619d', '48d6f1', 'b3f7ee'], 18+i, axis=Y, vein=CREAM)
    quartz(m, (0, 182, -1), (0, 154, 31), 39., aqua, 2)
    for j in range(5):
        m.pearl(((j-2)*29, 172+9*sin(j), -176), 7., CREAM, LIGHT, 2, 1)


def fen(m):
    def shell(t, a):
        phi = (t-.5)*(pi-.004)
        r = cos(phi)*(1.+.06*sin(11*a+.45*cos(phi)))
        return (172*r*cos(a), 160+125*sin(phi), -52-161*r*sin(a))

    m.grid(12, 44, shell, wash('182746','55408a','242b6d','7472c5'), NACRE, 2,
           keep=(5, 22))
    for k in range(11):
        a = (k+.16)*tau/11.
        m.sweep(lambda t: shell(.43+t*.52, a+.037*t), lambda t: .5+5*sin(pi*t)**.68,
                wash('4daaa1','67e9a2','79abce'), GROOVE, 2, (12, 5),
                axis=(sin(a), 0, cos(a)), keep=(4, 3))
        for j in range(2):
            m.pearl(shell(.67+.097*j, a-.225), 10-j*4., '6fface', LIGHT, 2, 1-j)
    for i, s in enumerate((-1, 1)):
        m.pivots[18+i] = (s*95, 184, -61)
        for k in range(3):
            m.leaf([(s*86, 154, -72), (s*(139-k*24), 207, -78+k*28),
                    (s*(196-k*31), 278+k*27, -86+k*22)],
                   31, ['382e7e','914dc1','e3aaf1'], 18+i, axis=(.7, 0, .5),
                   vein='ea94d5' if k == 0 else None)
    # A weighted teardrop on a two-piece arch. Bulb and calyx swing as one.
    arc = [(0, 244, -55), (-12, 355, -55), (-19, 404, 34),
           (0, 391, 108), (23, 354, 143)]
    m.sweep(arc, lambda t: 8+6*(1.-t)**2, wash('34727e','56c782','96f995','146574'),
            SILK, bend(20, 21, .40, .78), (20, 9), axis=X, keep=(10, 5))
    m.egg((23, 356, 142), (27, 17, 23), wash('b2de56','62d668','146e74'), SILK, 21)
    m.egg((23, 324, 145), (33, 40, 33), wash('ffa948','ffdf45','fff877','fffcea'), LIGHT,
          21, (10, 16), deform=lambda x, y, z: (x*(1.-y*.009), y, z*(1.-y*.009)),
          keep=(5, 9))
    m.pearl((13, 329, 175), 7, CREAM, SPARK, 21)


def reed(m):
    # The conical shell is one trumpet with a broad rounded base, thin
    # siphon and a continuous raised, banded suture.
    def tower(t, a):
        r = 151*(1.0001-t)**.78*min(1., t*5.5+.005)
        r *= 1.+.072*sin(3.25*t*tau+a)
        return (-80*t*t+r*cos(a), 77+t*319, -47-t*53-r*.86*sin(a))

    def stripe(t, a):
        jade = .5+.5*sin(3.25*t*tau+a)
        return mix(rgb('257567'), rgb('ffd782'), jade**.72)

    m.grid(36, 24, tower, stripe, NACRE, 2, keep=(15, 12))
    m.sweep(lambda t: tower(.168+.828*t, -(t*.828+.168)*3.25*tau+pi*.56),
            lambda t: 14.-9.*t, wash('c17b37', CREAM, 'ffdf80', CREAM, HONEY),
            GROOVE, 2, (80, 8), axis=Y, keep=(38, 4))
    m.pearl((-80, 396, -100), 9, CREAM, JEWEL, 2, 2)
    for k in range(12):
        a = tau*k/12.
        m.pearl(tower(.292, a), 7, CREAM, JEWEL, 2)
    # Two sets of pennate gills lean in opposite currents.
    for i, s in enumerate((-1, 1)):
        m.pivots[18+i] = (s*99, 146, -16)
        m.sweep([(s*91, 133, -3), (s*137, 253, -20), (s*136, 326, -44)],
                lambda t: 11-7*t, wash('15664b','76c659', LEMON), SILK, 18+i,
                (10, 6), axis=Z)
        for j in range(5):
            r = j/4.
            x, y, z = s*(101+33*sin(r*1.67)), 161+143*r, -9-r*30
            m.leaf([(x, y, z), (x+45*s, y+27, z-7),
                    (x+s*(92-66*r), y+48+7*r, z-32+9*r)],
                   22-7*r, ['168477','7ccc44', LEMON], 18+i, axis=Y,
                   vein=CREAM if j == 2 else None, shape=(8, 6))


def steppe(m):
    # A five-petalled sand dollar. The camera can see its upper surface
    # between the two swept fins as they fold back towards the water.
    def disk(t, a):
        phi = (t-.5)*(pi-.004)
        r = cos(phi)*(1.+.045*cos(5*a))
        x, y, z = 198*r*cos(a), 84*sin(phi), -r*157*sin(a)
        return (x, 174+y-.27*z, -60+z)

    m.grid(12, 40, disk, wash('a14a30','f39641','ffcb76','ffeba7'), NACRE,
           2, keep=(6, 20))
    m.sweep(lambda t: disk(.54, t*tau), 7, CREAM, TRIM, 2, (48, 6), axis=Y, keep=(24, 4))
    for k in range(5):
        a = tau*k/5.+pi*.12

        def petal(t):
            radius = .935-.247*sin(t*pi)**.76
            return disk(radius, a+.236*sin(t*tau))

        m.sweep(petal, 5.5, 'bd6335', GROOVE, 2, (24, 6), axis=Y, keep=(10, 3))
        m.sweep(lambda t: disk(.94-.24*t, a), lambda t: .9+11*sin(t*pi)**.55, CREAM,
                JEWEL, 2, (10, 6), axis=Y, keep=(4, 4))
        m.pearl(disk(.62, a), 8., CREAM, JEWEL, 2, 1)
    for i, s in enumerate((-1, 1)):
        m.pivots[18+i] = (s*111, 205, -49)
        # Wide, ribbed, double-bladed sails with bright windward edges.
        m.leaf([(s*103, 179, -22), (s*155, 261, -46), (s*169, 347, -88),
                (s*141, 411-i*18, -121)], 57.,
               ['243b81','2263c5','31b5ec','c4faff'], 18+i, axis=(s, 0, -.75),
               vein='b7f1fd', shape=(16, 10))
        m.leaf([(s*121, 169, -21), (s*193, 225, -38), (s*231, 322, -55)],
               33, ['1668bc','38c4e8','8de4de'], 18+i, axis=(s, 0, -.5), shape=(10, 8))
        m.sweep([(s*103, 179, -22), (s*128, 265, -24),
                 (s*140, 344, -65), (s*141, 411-i*18, -121)],
                lambda t: 2+7*sin(t*pi)**.7, wash(HONEY, CREAM, CREAM), TRIM,
                18+i, (18, 6), axis=X, keep=(10, 3))


def ember(m):
    m.egg((0, 169, -73), (154, 123, 137), wash('35243e','6d3c5a','443750'),
          NACRE, 2, (12, 20), keep=(6, 10))
    # Paired ammonite horns. The heavy roots are dark; colour appears in
    # growth breaks on the inner lip and at the spiral's centre.
    for i, s in enumerate((-1, 1)):
        def coil(t):
            a = t*tau*1.35-pi*.87
            r = 104*(1.-t)**.81+12.
            return (s*(103+cos(a)*r), 237+sin(a)*r, -49+78*t)

        m.sweep(coil, lambda t: (54-35*t)*(1.+.084*sin(t*17*tau)),
                wash('a94642','432f4c','513755','a14738','ff692a'), NACRE,
                2, (68, 12), axis=Z, keep=(34, 7))
        m.sweep(lambda t: add(coil(t), (0, 0, 53-35*t)), lambda t: 7.-3.*t,
                wash('bc3430','f16c28', HONEY, LEMON), GROOVE, 2, (50, 6),
                axis=Z, keep=(22, 3))
        m.pearl(coil(1.), 19., HONEY, LIGHT, 2, 2)
        for k in range(10):
            t = .117+k*.063
            m.sweep(lambda u: coil(t+u*.011), lambda u: 56-36*t+3*sin(u*pi),
                    wash('8b4144', 'ff8232', 'b62e2d'), TRIM, 2, (2, 12),
                    axis=Z, keep=(2, 6), lod=1)
        m.pivots[18+i] = (s*12, 247, -27)
        for j in range(3):
            m.leaf([(s*8, 211, 4-j*19), (s*(16+14*j), 294, -5-j*22),
                    (s*(17+35*j), 343+33*j, -22-j*30)],
                   23, ['a31743', 'ff4529', HONEY], 18+i, axis=X,
                   vein=LEMON if j == 1 else None, shape=(10, 7))
