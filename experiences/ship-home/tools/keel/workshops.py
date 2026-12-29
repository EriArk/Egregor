# SPDX-License-Identifier: GPL-3.0-or-later
"""The six large working silhouettes. Each hangs from one lower deck socket."""
from rig import *


def _collar(p, radius, height, level, colour=GOLD):
    n = (16, 10, 6)[level]
    with place(p):
        h = height*.5
        turn(O, [(-h, radius*.68), (-h*.68, radius), (.69*h, radius), (h, radius*.68)],
             IRON, ALLOY, n)
        if level < 2:
            stripe(O, radius*1.01, height*.31, colour, ALLOY, n)
            stripe((0, h*.53, 0), radius*1.02, height*.11, LAMP, LIT, n)


def _optic(level, z):
    """The backs of the two collectors face a single rotating field lens."""
    seat(level)
    for s in SIDES:
        a, b = (s*2.57, -4.51, .2), (s*4.46, -7., z)
        trestle(a, b, 3.04, 1.13, 6, level)
        if level < 2:
            strip((s*3.3, -6.09, 3.), (s*5., -8.48, z), .28, ICE, level, 7)
    conduit((0, -4.6, 0), (0, -7., z), 2.27, level)
    n = (24, 16, 8)[level]
    with place((0, -7., z)), place(O, pitch(pi*.5)):
        race(O, 7.03, 1.17, 3.36, BRASS, ALLOY, n)
        if level < 2:
            race((0, 1.33, 0), 7.71, .26, .58, OPAL, LIT, n)
            for i in range(6):
                with place(O, yaw(i*tau/6)):
                    box((0, -1., 6.51), (2.07, 4.02, 2.76), PEARL, ENAMEL, .34 if not level else 0)
                    box((0, 1.09, 6.47), (1.38, .4, 1.16), LAMP, LIT, 0)
        with motor(AXLE_Z, O):
            turn(O, [(-2.52, 3.25), (1.6, 5.84), (2.58, 4.83), (3.34, 3.34), (3.88, 1.19)],
                 PRISM, GLASS_INK, n)
            stripe((0, 1.48, 0), 6.13, .74, ICE, LIT, n)
            if level < 2:
                for i in range(6):
                    with place(O, yaw((i+.5)*tau/6)):
                        beam((-.11, 3.85, .64), (.21, 2.1, 5.53), .28, .48, GOLD, ALLOY, 0)
                cyl((0, 3.82, 0), (0, 4.05, 0), .92, IVORY, LIT, 8)


def _sail(base, left, right, tip, depth, level, hue):
    """Cambered optical foil tensioned between two bowed battens.

    The eye sees separate foils with air slots between their ribs. The
    selvage and trailing gold wire follow the actual edge, including at LOD.
    """
    rows = (10, 7, 4)[level]
    columns = (7, 5, 3)[level]
    a = cubic(base, left[0], left[1], tip, rows)
    b = cubic(base, right[0], right[1], tip, rows)
    def pt(i, t):
        q = mix(a[i], b[i], t)
        return madd(q, Z, depth*sin(pi*t)*sin(pi*i/rows))
    line(a, .67 if level < 2 else .84, SILK, ENAMEL, (7, 5, 4)[level])
    line(b, .58, BRASS, ALLOY, (7, 5, 4)[level])
    if level < 2:
        line([madd(q, Z, .62) for q in a], .19, ICE, LIT, 5)
        line([madd(q, Z, .51) for q in b], .15, LAMP, LIT, 5)
    for j in range(columns):
        mesh = meshes[GLASS_INK]
        tone = (hue, "7965d9", "a5d5fc", "6783e1", hue, "537de0", "befaff")[j]
        lo, hi = (j+.048)/columns, (j+.952)/columns
        last = None
        for i in range(rows+1):
            side = sub(b[i], a[i]) if 0 < i < rows else sub(b[rows-1 if i else 1], a[rows-1 if i else 1])
            along = sub(pt(min(rows, i+1), lo), pt(max(0, i-1), lo))
            n = norm(cross(side, along))
            if n[2] < 0:
                n = scale(n, -1)
            if 0 < i < rows:
                n = norm(cross(sub(pt(i, hi), pt(i, lo)), along))
                if n[2] < 0:
                    n = scale(n, -1)
            tint = .67+.41*sin(pi*i/rows)+.11*(i%2)
            pair = [mesh.vertex(pt(i, t), n, shade(tone, tint*k), 0, 0)
                    for t, k in ((lo, 1.), (hi, .87))]
            if last:
                mesh.connect(last, pair)
            last = pair
        if level == 0 and j:
            line([pt(i, j/columns) for i in range(rows+1)], .105, GOLD, ALLOY, 4)
    if level < 2:
        for i in range(2, rows, 3):
            line([madd(pt(i, j/columns), Z, .062) for j in range(columns+1)], .15, PEARL, ENAMEL, 4)
        cyl(mix(a[-2], tip, .64), tip, .86, COPPER, ALLOY, 7)
        ell(tip, (.76, .76, .76), LAMP, PILOT, 6, 3)


def prism_a(level):
    _optic(level, 23.)
    # Asymmetric main collector. Its high clew has a continuous stay to
    # the arm, while the long lower spar feeds a second, much wider sail.
    heel, tack = (2., -1.1, 23.), (-2., -13.52, 23.)
    top, low = (19., 27.51, 39.), (-18., -48.15, 41.4)
    _sail(heel, ((-7., 12., 16.), (2., 24., 26.)), ((27., 3., 25.), (23., 19., 39.)),
          top, 4.28, level, "82c6f8")
    _sail(tack, ((-35., -9., 21.), (-28., -36., 39.)), ((26., -28., 14.), (12., -52., 39.)),
          low, 6.41, level, "beb5ff")
    for s, endpoint in ((1, top), (-1, low)):
        bar((s*3.4, -6.02, 12.91), endpoint, .47, GOLD)
        if level < 2:
            capstan((s*4.02, -5.67, 12.91), 1.59, 2.39, level)
            bar((-s*3.4, -6.02, 12.91), endpoint, .18, SILVER)


def prism_b(level):
    _optic(level, 25.)
    # A forked collector with an open V, hung below a short signal pennant.
    for s in SIDES:
        base, tip = (s*4.44, -11.49, 24.17), (s*22.7, -43.1, 40.3)
        _sail(base, ((s*25., -10., 12.), (s*33., -26., 32.)),
              ((s*.8, -24., 25.), (s*7., -46., 35.)), tip, 4.64,
              level, "aca6ff" if s < 0 else "8fdbff")
        bar((s*3.95, -6.01, 12.), tip, .34, COPPER)
        bar((s*5.25, -4.07, 24.5), (0, 16.1, 32.), .66, PEARL)
        if level < 2:
            capstan((s*4., -5.91, 12.), 1.42, 2.57, level, ICE)
            bar((s*4.1, -4., 13.), (0, 16.1, 32.), .23, GOLD)
    _sail((0, .02, 25.), ((-11., 6., 26.), (-9., 12., 30.)),
          ((11., 6., 26.), (9., 12., 30.)), (0, 16.1, 32.), 3.14, level, "deb4ff")


def _slip(level):
    seat(level)
    conduit((0, -4.5, .1), (0, -14., 21.), 2.23, level, SILVER)
    for s in SIDES:
        a, b = (s*2.32, -4.35, .2), (s*5.41, -14., 21.)
        trestle(a, b, 3.27, 1.19, 6, level)
        blade([(s*3., -5.37, 1., 1., 1.21), (s*3.64, -12.81, 14., 1.21, 1.65),
               (s*4.35, -23., 24., 1.5, 2.04), (s*4.35, -24., 42., 1.9, 2.14),
               (s*4.31, -21.32, 63., 1.59, 1.42)], PEARL)
        if level < 2:
            strip((s*4.37, -26.03, 26.), (s*4.37, -26.03, 42.), .53, LAMP, level, 6)
            line([(s*3.42, -3.44, 2.), (s*5.38, -8.66, 16.), (s*5.49, -14.08, 21.)], .36, BRASS)
        for z, y in ((25., -22.23), (57., -21.82)):
            bar((s*4.32, y, z), (0., y, z), 1.89, STEEL)
    _collar((0, -16., 21.4), 6.91, 9.38, level, BRASS)


def _arc(r, y, thick, width, start, span, n, col, mat=ALLOY):
    race((0, y, 0), r, thick, width, col, mat, n, span, start)
    for a in (start, start+span):
        with place(O, yaw(a)):
            box((0, y, r), (.19, width, thick), col, mat, 0)


def _drive(p, r, length, level):
    """Nozzle bell, heat sinks and an exposed impeller on a Z-axis bearing."""
    n = (20, 12, 7)[level]
    with place(p, pitch(pi*.5)):
        h = length*.5
        turn(O, [(-h, r*.67), (-h*.76, r*.88), (-h*.14, r*.95),
                 (.18*h, r*.64), (.54*h, r*.66), (h, r), (h, r*.79),
                 (.5*h, r*.52), (.37*h, r*.53)], COPPER, ALLOY, n, False)
        for y, size in ((-.68, .98), (.23, .68), (.87, .974)):
            stripe((0, y*h, 0), size*r, .87, LAMP, LIT, n)
        with motor(AXLE_Z, O):
            cyl((0, -h, 0), (0, h*.41, 0), r*.56, IRON, ALLOY, n)
            cyl((0, h*.39, 0), (0, h*.67, 0), r*.18, ICE, PILOT, n)
            if level < 2:
                for j in range(8):
                    with place(O, yaw(j*tau/8)):
                        beam((0, h*.57, r*.13), (r*.11, h*.43, r*.53), .57, .43, GOLD, ALLOY, 0)
        if level < 2:
            for j in range(10):
                with place(O, yaw(j*tau/10)):
                    beam((0, -h*.69, .88*r), (0, -h*.14, r), .88, 1.02, SILVER, ALLOY, 0)
                    box((0, -.39*h, r*1.015), (.42, h*.32, .34), LAMP, LIT, 0)
            if not level:
                race((0, h*.99, 0), r*.897, r*.21, .49, GOLD, ALLOY, n)


def cinder_a(level):
    """Copper clamshell, open at the top, plating fitted over working ribs."""
    _slip(level)
    _drive((0, -10.8, 34.4), 7.58, 26., level)
    n = (10, 7, 5)[level]
    with place((0, -9.1, 0), pitch(pi*.5)):
        for s in SIDES:
            for j, (z, r, width, span) in enumerate(((26., 12.6, 6.8, 1.37),
                                                      (34., 14., 7.41, 2.03),
                                                      (43., 15.16, 8.28, 2.47),
                                                      (52.5, 15.45, 8.47, 2.23),
                                                      (60., 14.1, 5.64, 1.87))):
                span *= 1. if s < 0 else .83
                _arc(r, z, 1.48, width, s*.095, s*span, n,
                     BRASS if j in (0, 3) else COPPER)
                _arc(r+1., z-width*.38, .74, .84, s*.096, s*span, n, NAVY)
                if level < 2:
                    _arc(r+1.03, z+width*.32, .64, .51, s*.095, s*span, n, LAMP, LIT)
                    _arc(r-.87, z, .56, 1.2, s*.095, s*span, n, STEEL)
                    with place(O, yaw(s*(.095+span))):
                        box((0, z, r), (1.75, width*.82, 2.28), GLAZE, COAT, .32)
                        box((0, z, r+1.17), (.92, width*.57, .21), ICE, LIT, 0)
                if not level:
                    for k in range(3):
                        with place(O, yaw(s*(.28+span*(.17+.12*k)))):
                            box((0, z, r+.83), (.46, width*.44, .33), NAVY, ALLOY, 0)
            # Overlapping long stringers, one line of hot inspection lamps.
            with place(O, yaw(s*1.17)):
                blade([(0, 24., 12.6, 1., 1.12), (0, 36., 14.5, 1., 1.24),
                       (0, 51., 15.88, 1., 1.24), (0, 64., 14.08, .91, .92)], PEARL)
    for s in SIDES:
        bar((s*4.08, -20.66, 23.), (s*4.55, -16.58, 32.), 1.84, STEEL)
        if level < 2:
            capstan((s*4.34, -22.51, 61.), 2.47, 3.69, level)
    if level < 2:
        bar((-14.49, -3.26, 33.), (-16.05, 16., 45.), 1.03, GOLD)
        bar((-15.16, -2.51, 55.), (-16.05, 16., 45.), .81, SILVER)
        lantern((-16.05, 16.66, 45.), 1.03, LAMP, level)


def cinder_b(level):
    """A stripped cradle with high paired shear legs and a travelling lift."""
    _slip(level)
    _drive((0, -11.5, 42.), 7.94, 28., level)
    for s in SIDES:
        height = 22.1 if s < 0 else 14.47
        base = (s*6.07, -19.66, 24.)
        knee = (s*13.31, height*.55, 34.)
        tip = (s*16.35, height, 54.1)
        blade([(base[0], base[1], base[2], 1.42, 2.54),
               (s*10.66, -9.3, 28., 1.96, 2.88), (*knee, 1.66, 2.14),
               (s*14.51, height*.84, 43., 1.33, 1.94), (*tip, .96, 1.1)], BRASS, ALLOY)
        trestle((s*6., -19.66, 25.), (s*14.18, -14.47, 57.), 4.1, 1.33, 7, level)
        bar((s*14.15, -14.66, 57.), (s*4.61, -21.53, 58.), 2.23, STEEL)
        bar((s*4.31, -23.05, 41.), (s*2.52, -17.19, 42.), 2.04, PEARL)
        capstan(tip, 2.23, 2.75, level)
        bar(tip, (s*14.18, -14.47, 57.), .44, GOLD)
        bar(knee, (s*14.18, -14.47, 57.), .78, SILVER)
        if level < 2:
            lantern(add(tip, (0, 2.54, 0)), .81, LAMP, level)
            # Twin wire guides tether a sliding counterweight to the shear leg.
            x = s*14.18
            for z in (53., 56.91):
                bar((x, -14.5, z), (x, height-1., z), .29, SILVER)
                bar((x, height-1., z), tip, .74, COPPER)
            with motor(HEAVE, (7.31, s*1.57)):
                box((x, -.38, 55.), (3.05, 5.7, 5.11), GLAZE, COAT, .65)
                box((x, .67, 55.), (3.29, 1.03, 5.34), LAMP, PILOT, 0)
                if not level:
                    for i in range(3):
                        box((x, -2.57+i*.81, 55.), (3.14, .33, 5.16), GOLD, ALLOY, 0)
            strip((s*7., -18., 28.), (s*14.03, -12.51, 57.), .44, ICE, level, 8)


def _cantilever(level):
    seat(level)
    conduit((0, -4.21, .1), (0, -6.16, 33.), 1.86, level, SILVER)
    for s in SIDES:
        trestle((s*2.6, -4.14, 0.), (s*6.1, -6.21, 34.), 3.57, 1.04, 7, level)
        blade([(s*2.57, -5., .42, .96, 1.1), (s*3.61, -10.91, 11., 1., 1.23),
               (s*4.85, -12., 21., .86, .83), (s*6.07, -8., 33., 1., 1.37)],
              GLAZE, COAT)
        if level < 2:
            line([(s*2.7, -5., 0.), (s*3.6, -11.99, 11.), (s*4.8, -12.86, 21.),
                  (s*6., -8., 33.)], .25, GOLD)
            strip((s*3.07, -2.04, 4.), (s*6.18, -4.06, 34.), .37, ICE, level, 9)
    _collar((0., -6.51, 33.), 7.33, 7.17, level)


def _resonator(p, r, level, reverse, count):
    """Stator, rotary return path and segmented sounding vanes on one hub."""
    n = (24, 14, 8)[level]
    with place(p):
        cyl((0, -1.53, 0), (0, 1.53, 0), r*.29, COPPER, ALLOY, n)
        with motor(REVERSE_Y if reverse else SPIN_Y, O):
            race(O, .83*r, r*.09, 1.94, STEEL, ALLOY, n)
            for j in range(count):
                a = tau*j/count
                with place(O, yaw(a)):
                    beam((0, 0, .24*r), (0, 0, .85*r), 1.02, 1.02, SILVER, ALLOY, 0)
                    if level < 2:
                        bar((0, -.49, .39*r), (1.7, -.64, .81*r), .4, GOLD)
                if level < 2:
                    arc = tau/count
                    segs = 7 if not level else 4
                    _arc(r*.942, 0, .19*r, 3.01, a-arc*.34, arc*.68, segs, PEARL, ENAMEL)
                    _arc(r*1.044, 0, .36, 1.06, a-arc*.26, arc*.52, segs, SOUNDING, LIT)
                    if level == 0:
                        _arc(r*.841, -1.27, .46, 1.07, a-arc*.36, arc*.72, segs, BRASS)
                        with place(O, yaw(a)):
                            box((0, 1.45, .93*r), (1.07, .34, 1.91), NAVY, ALLOY, 0)
                else:
                    with place(O, yaw(a)):
                        box((0, 0, r*.921), (r*.67, 2.47, r*.26), SOUNDING, LIT, 0)


def _bell(z, x, bottom, radius, level):
    """Glazed lower horn with a flared lip, recessed throat and tuning weight."""
    n = (18, 12, 7)[level]
    r = radius
    with place((x, bottom, z)):
        turn(O, [(.97, r*.26), (-1.4, r*.71), (-1.4, r), (.74, r),
                 (3.47, r*.65), (11.28, r*.42), (13.1, r*.39)], GLAZE, COAT, n, False)
        cyl((0., -.21, 0.), (0., 12.8, 0.), r*.29, GOLD, ALLOY, n)
        jewel((0, -2.81, 0), 1.56, 7.94, ICE, 5)
        stripe(O, r*1.02, 1.13, COPPER, ALLOY, n)
        if level < 2:
            stripe((0, -.86, 0), 1.01*r, .51, SOUNDING, LIT, n)
            stripe((0, 10.23, 0), .499*r, .81, PEARL, ENAMEL, n)
            for i in range(6):
                with place(O, yaw(i*tau/6)):
                    line([(0, .41, r), (0, 3.47, r*.65), (0, 10.45, r*.44)], .33, BRASS, ALLOY, 5)
                    if not level:
                        bar((0, 4.4, r*.66), (0, 8.97, r*.53), .23, LAMP, LIT)


def sounding_a(level):
    """Three counter-rotating resonators on a long resonant spindle."""
    _cantilever(level)
    cyl((0, -38., 33.), (0, -7., 33.), 3.19, LAKE, GLASS_INK, (12, 9, 6)[level])
    for i, r in enumerate((12.05, 17.16, 13.52)):
        y = -15.1-9.78*i
        _resonator((0, y, 33.), r, level, i == 1, 6)
        if level < 2:
            stripe((0, y+3.34, 33.), 3.43, 2.06, SOUNDING, LIT, 12)
    _bell(33., 0., -47.68, 8.97, level)
    # Outer static induction return. It bridges the three swept bands.
    for s in SIDES:
        blade([(s*4.35, -6.7, 33., 1.8, 1.7), (s*15.47, -7.54, 33., 1.37, 1.42),
               (s*20.81, -16., 33., 1.02, 1.33), (s*20.76, -31.14, 33., 1.14, 1.11),
               (s*14.93, -42., 33., 1.31, 1.32), (s*6.64, -47.34, 33., 1.54, 1.62)], BRASS, ALLOY)
        if level < 2:
            strip((s*21.94, -16., 33.), (s*21.94, -31.18, 33.), .44, ICE, level, 6, LIT)
            bar((s*5.9, -4.21, 33.), (s*20.86, -16.6, 33.), .58, PEARL)


def sounding_b(level):
    """Unequal paired sounding bells. The fork carries the copper winding."""
    _cantilever(level)
    for s in SIDES:
        x, z = s*11.21, 33.+s*4.41
        bottom = -47.8 if s < 0 else -36.73
        a, b = (0., -6.6, 33.), (x, -9.48, z)
        trestle(a, b, 3.9, 1.44, 4, level)
        _collar(b, 5.14, 6.66, level, BRASS)
        cyl((x, bottom+10.19, z), b, 2.29, SILVER, ALLOY, 9)
        _bell(z, x, bottom, 9.25, level)
        _resonator((x, bottom+13., z), 8.15, level, s < 0, 5)
        blade([(s*2.5, -5.33, 33., 1.21, 2.09), (x, -4.5, z, 1.43, 1.84),
               (s*20.88, -9.29, z, 1.29, 1.65), (s*22.47, bottom+11., z, .97, 1.01),
               (s*18.31, bottom+.17, z, 1.23, 1.31)], PEARL)
        if level < 2:
            loops = 4 if s < 0 else 2
            count = 13 if not level else 8
            path = []
            for i in range(count*loops+1):
                t = i/(count*loops)
                rad = 2.+4.16*sin(pi*t)**.5
                a = i*tau/count
                path.append((x+rad*sin(a), -12.4+(bottom+27.41)*t, z+rad*cos(a)))
            line(path, .71, COPPER, ALLOY, 6)
            if not level:
                line([add(p, (0., -.61, 0.)) for p in path], .23, LAMP, LIT, 4)
            strip((s*21.33, -10., z), (s*22.99, bottom+11., z), .48, ICE, level, 5, LIT)
    capstan((0., -7.03, 33.), 3.53, 5.6, level, SOUNDING)


PARTS = prism_a, prism_b, cinder_a, cinder_b, sounding_a, sounding_b
