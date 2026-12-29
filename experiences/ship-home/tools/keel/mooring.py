# SPDX-License-Identifier: GPL-3.0-or-later
"""The ferry roadstead. No part of the visitor room is baked into the pier."""
from math import atan2
from rig import *

WINDOW = (25.6, 1.1, -7.2)
FLOOR = -4.52


def pier(level):
    seat(level)
    # The end bearing lands at (0, -8, -12.4) in the dock frame. The
    # tempering sleeve and load rails stretch with the actual bridge span.
    conduit((0, -4.24, 0), (0, -9.29, 42.), 1.82, level)
    for s in SIDES:
        x = s*3.34
        trestle((s*2.92, -4.21, 0), (s*5.53, -10., 42.), 4.02, 1.04, 9, level)
        bar((x, -3.85, 2.), (s*5.79, -9.14, 42.), .37, GOLD)
        if level < 2:
            strip((x, -3.01, 2.), (s*5.81, -8.39, 42.), .32, ICE, level, 13)
            line([(s*3.3, -5.5, 1.), (s*3.3, -8.87, 5.), (s*2.6, -11.5, 12.),
                  (s*2.6, -11.5, 38.), (s*5.05, -10., 42.)], .51, BRASS)
    for j in (0, 1, 2, 3, 4):
        t = j*.25
        w = 3.+2.5*t
        y = -4.21-5.79*t
        bar((-w, y, 42.*t), (w, y, 42.*t), 1.28, STEEL)
        if not level:
            for s in SIDES:
                bar((s*w, y+1.76, 42.*t), (s*w, y-1.76, 42.*t), .74, SILVER)
    if level < 2:
        for x in (-1.32, 1.32):
            bar((x, -13.08, 8.), (x, -13.08, 39.1), .52, SILVER)
            for z, y in ((8., -5.4), (39.1, -9.6)):
                bar((x, -13., z), (x, y, z), .78, NAVY)
        with motor(SHUTTLE, (11.95, 1.32)):
            box((0, -13.67, 23.65), (4.1, 1.58, 5.31), GLAZE, COAT, .32)
            box((0, -14.56, 23.65), (3.73, .58, 4.87), GOLD, ALLOY, .14)
            for s in SIDES:
                box((s*2.06, -13.69, 23.65), (.14, .37, 3.4), LAMP, LIT, 0)
                box((0, -13.69, 23.65+s*2.64), (2.89, .33, .25), ICE, LIT, 0)


def berth(level):
    # Continuous plane for the contact shoes. Cut away the nose of each
    # running rail so the centre arrowhead reads from well beyond the lip.
    plate_y(cut(0, -1., 7.62, 12.86, 2.34), -6.33, FLOOR, COPPER, STEEL, RUNWAY)
    plate_y(cut(0, -3., 7.24, 11.05, 2.89), -8.46, -6.21, IRON, NAVY)
    for s in SIDES:
        blade([(s*6.48, -7.6, -14.7, 1.08, 1.8), (s*7.74, -7.75, -8., 1.64, 2.08),
               (s*7.89, -7.4, 6.86, 1.63, 1.95), (s*8.15, -6.01, 13., 1.21, 1.02)],
              PEARL)
        box((s*7.92, -5.09, .37), (2.22, 1.46, 25.03), NAVY, ALLOY, 0)
        bar((s*8.86, -4.42, -11.88), (s*8.86, -4.42, 12.82), .37, GOLD)
        strip((s*7.71, -4.36, -11.89), (s*7.71, -4.36, 12.94), .37, ICE, level, 12)
        if level < 2:
            for j in range(8):
                z = -10.5+j*2.85
                x = s*9.08
                box((x, -6.54, z), (.99, 1.87, 2.11), GLAZE, COAT, .18 if not level else 0)
                box((x+s*.53, -6.04, z), (.16, .51, 1.37), LAMP, LIT, 0)
            for z in (-10., 9.62):
                box((s*6.79, -8.28, z), (3.3, 1.9, 3.12), BRASS, ALLOY, .33)
                if not level:
                    for i in range(4):
                        box((s*6.81, -9.27, z+i*.52-.78), (2.21, .14, .19), NAVY, ALLOY, 0)
            # The gallery-side breakwater stays below the ferry sightline.
            for z in (-10.61, 11.73):
                with place((s*8.05, -4.46, z)):
                    turn(O, [(0, .8), (.57, .67), (.81, .41)], COPPER, ALLOY, 8)
                    cyl((0, .77, 0), (0, 1.06, 0), .46, LAMP, PILOT, 8)
            if not level:
                for j in range(7):
                    z = -9.03+j*2.85
                    for k in range(3):
                        with place((s*8.36, -4.32, z-.36+k*.39), yaw(-s*.41)):
                            box(O, (.39, .098, .12), BRASS, ALLOY, 0)
                line([(s*6.03, -7.96, -12.), (s*5.47, -9.86, -7.), (s*5.47, -9.86, 7.),
                      (s*6.46, -7.64, 11.)], .33, COPPER)
    if level < 2:
        for j in range(4):
            z = -6.52+j*3.48
            box((0, -8.67, z), (10.32, 1.2, 2.46), STEEL, ALLOY, .27)
            box((0, -9.29, z), (7.82, .19, .66), LAMP, LIT, 0)
    # Deck-edge rubbing blocks, wearing rail and two service fairleads.
    # These sit beyond the contact shoes, on the down-facing lip.
    if level < 2:
        box((0., -5.51, 11.87), (10.29, 1.08, .41), IRON, ALLOY, 0)
        for j in range(7):
            x = (j-3)*1.46
            box((x, -5.47, 12.09), (1.17, .68, .33), BRASS, ALLOY, 0)
            if not level:
                box((x, -5.37, 12.27), (.87, .18, .06), ICE if j==3 else LAMP, TRACE, 0)
        if not level:
            for s in SIDES:
                box((s*4.84, -6.62, 11.21), (1.18, 1.36, 1.08), COPPER, ALLOY, .2)
                with place((s*4.85, -6.51, 11.75), pitch(pi*.5)):
                    cyl(O, (0, .22, 0), .44, NAVY, ALLOY, 8)
                    race((0, .17, 0), .48, .147, .2, GOLD, ALLOY, 8)
            for s in SIDES:
                for j in range(8):
                    z = -10.5+j*2.85
                    box((s*9.58, -6.11, z), (.08, .94, 1.69), NAVY, ALLOY, 0)
                    box((s*9.62, -7.17, z), (.17, .25, 1.92), COPPER, ALLOY, 0)
    # The tongue projects into the twin pier bearings, leaving no seam.
    box((0, -8., -12.42), (13.2, 4.36, 4.66), NAVY, ALLOY, .54 if level < 2 else 0)


def bridge(level):
    # Mirrored as a whole, including the dogleg to the lift behind the glass.
    for s in SIDES:
        a = (7.45, -7.08, -5.3+s*3.2)
        b = (29., -4.26, -8.1+s*3.42)
        trestle(a, b, 3.58, .78, 6, level)
        if level < 2:
            strip(add(a, (0, -2.09, 0)), add(b, (0, -2.09, 0)), .21, LAMP, level, 7)
    conduit((7.1, -6.89, -5.3), (29.4, -4.53, -8.1), 1.94, level)
    with place(WINDOW, yaw(atan2(WINDOW[0], WINDOW[2]))):
        plate_y(cut(0, 3.5, 5.58, 4.02, .95), -1.17, -.11, GOLD, IRON)
        plate_y(cut(0, 3.5, 5.12, 3.61, 1.45), -2.64, -1.13, NAVY, NAVY)
        turn((0, -3.42, 3.56), [(-4.1, 1.01), (-3.1, 2.52), (1.7, 3.49)], STEEL, ALLOY,
             (12, 8, 6)[level])
        if level < 2:
            for s in SIDES:
                box((s*5.17, -1.52, 3.55), (.16, .31, 4.06), ICE, LIT, 0)
                for i in range(4):
                    z = i*1.53+1.21
                    bar((s*4.94, -1.13, z), (s*2.72, -4.72, z), .32, COPPER)
                if not level:
                    for x in (2.69, 4.35):
                        beam((s*x, -.98, .29), (s*x*.68, -3.73, 2.18), .74, .39, SILVER, ALLOY, .06)


def _brake(s, level):
    """Outboard inspection cover, overrunning ratchet and fixed feed hose."""
    n = 16 if not level else 10
    with place((s*2.45, 1.54, -9.41), roll(-s*pi*.5)):
        turn(O, [(-.38, 1.86), (.18, 1.92), (.38, 1.53)], IRON, ALLOY, n)
        race((0., .33, 0.), 1.57, .25, .31, BRASS, ALLOY, n)
        with rotor(SPIN_X, O):
            cyl((0, .36, 0), (0, .51, 0), 1.29, GLAZE, DYE, n)
            cyl((0, .47, 0), (0, .68, 0), .51, GOLD, ALLOY, n)
            for k in range(6):
                with place(O, yaw(k*tau/6)):
                    box((0, .51, .98), (.21, .17, .64), ICE if not k else PEARL,
                        LIT if not k else ENAMEL, 0)
        if not level:
            for k in range(8):
                with place(O, yaw(k*tau/8)):
                    box((0., .34, 1.72), (.19, .24, .27), SILVER, ALLOY, 0)
    if not level:
        x = s*2.65
        line([(x, -3.96, -5.65), (x, -1.97, -5.65), (x, -.84, -6.41),
              (x, -.57, -7.61), (x, .54, -8.17)], .19, NAVY)
        for z in (-6.31, -9.42):
            box((s*1.66, -3.85, z), (2.75, .71, 1.86), COPPER, ALLOY, .16)
            box((s*2.86, -3.41, z), (.22, .34, 1.59), LAMP, LIT, 0)
        line([(s*2.51, 3.14, -10.),
              (s*2.41, 5.22, -10.1), (s*2.41, 7.87, -9.58),
              (s*2.13, 11.55, -7.03), (s*2., 13.62, -2.54)], .17, BRASS)
        for i in range(3):
            with place((s*2.42, 4.6+i*.82, -9.24+i*.12), pitch(-.22)):
                box(O, (.13, .25, 1.48), SILK, ENAMEL, 0)


def davit(level):
    """Twin cheek plates support an underslung crosshead above the winch."""
    with place((-10.68, 0., 0.)):
        plate_y(cut(0, -3., 3.64, 9.93, 1.42), -7.27, -4.12, STEEL, NAVY)
        for s in SIDES:
            x = 1.66*s
            blade([(x, -5.14, -7.25, .86, 3.11), (x, 1.7, -9.47, .76, 2.17),
                   (x, 7.85, -8.84, .68, 1.34), (x, 11.71, -6.47, .53, .91),
                   (x, 13.43, -2.6, .39, .56)], GLAZE, COAT)
            bar((x, -4.63, -1.83), (x, 6.51, -8.3), .68, GOLD)
            if level < 2:
                line([(x*1.43, -4.32, -8.), (x*1.43, 1.74, -9.47), (x*1.36, 7.85, -8.84),
                      (x*1.27, 11.71, -6.47), (x*1.17, 13.43, -2.6)], .163, GOLD)
                bar((x, 7.51, -8.97), (x, 13.31, -2.41), .26, SILVER)
                bar((x, 13.31, -2.41), (x, 8.61, 10.63), .26, SILVER)
                bar((x, 8.17, -8.1), (x, 13.31, -2.41), .17, BRASS)
        trestle((0., 7.91, -12.01), (0., 7.91, 11.73), 1.93, .68, 10, level)
        for z in (-8.93, 2.42, 10.65):
            bar((-1.66, 8.77, z), (1.66, 8.77, z), .55, PEARL)
        capstan((0, 1.54, -9.41), 1.87, 2.44, level)
        capstan((0, 13.31, -2.41), .98, 2.48, level, ICE)
        box((0., 7.97, -11.76), (3.25, 4.94, 3.4), PEARL, ENAMEL, .41 if level < 2 else 0)
        if level < 2:
            for s in SIDES:
                _brake(s, level)
                bar((s*1.61, 8.81, -8.63), (s*1.61, 8.81, 10.69), .29, BRASS)
                strip((s*.39, 6.98, -7.52), (s*.39, 6.98, 11.93), .23, LAMP, level, 11)
                for j in range(4):
                    box((s*1.64, 6.44+j*.77, -11.89), (.16, .31, 2.51), NAVY, ALLOY, 0)
            lantern((0, 10.76, -11.83), .47, LAMP, level)
            lantern((0, 9.48, 11.69), .61, ICE, level)
            with motor(SHUTTLE, (5.65, .36)):
                # Only translates on the far rail. The hook never reaches
                # the active approach envelope even when the ship is absent.
                box((0, 6.58, 2.89), (2.35, 1.35, 2.39), GOLD, ALLOY, .26)
                box((0, 5.83, 2.89), (1.56, .46, 1.98), IRON, ALLOY, .14)
                for s in SIDES:
                    bar((0, 5.77, 2.89+s*.73), (0, 1.69, 2.89+s*.56), .093, SILVER)
                    box((s*1.21, 6.56, 2.89), (.14, .4, 1.46), LAMP, LIT, 0)
                box((0, 1.67, 2.89), (1.26, .86, 1.81), GOLD, ALLOY, .21)
                line([(0, 1.51, 2.89), (0, .58, 2.89), (0, .27, 2.44),
                      (0, .43, 2.03), (0, .87, 1.96)], .16, BRASS)
                if not level:
                    for s in SIDES:
                        for j in range(3):
                            with place((s*.64, 1.67, 2.41+j*.49), pitch(.34)):
                                box(O, (.08, .83, .205), NAVY, ALLOY, 0)
        if not level:
            for s in SIDES:
                # The working line leaves the main drum over the upper
                # return pulley and comes down to the rail's outer sheave.
                line([(s*.92, 1.57, -10.88), (s*.92, 7.73, -9.37),
                      (s*.92, 13.75, -3.04), (s*.92, 14.13, -2.23),
                      (s*.92, 9.23, 10.66)], .104, NAVY)
                box((s*.86, 8.96, 10.69), (.42, .92, 1.63), STEEL, ALLOY, .11)
                cyl((s*.69, 9.13, 10.69), (s*1.21, 9.13, 10.69), .42, COPPER, ALLOY, 8)
            for z in (1.65, 4.48):
                box((0., -3.41, z), (4.62, 1.56, 2.59), IRON, ALLOY, .32)
                for j in range(6):
                    box((j*.67-1.68, -2.62, z), (.29, .13, 2.03), COPPER, ALLOY, 0)


def lookout(level):
    # This entire pressure shell goes away while a real room is occupied.
    plate_y(cut(0, 3.46, 5.42, 3.84, .83), -.19, .87, COPPER, IRON)
    plate_y(cut(0, 3.51, 5.23, 3.78, .94), .84, 4.47, LAKE, NAVY, GLASS_INK)
    plate_y(cut(0, 3.41, 5.82, 4.34, 1.19), 4.36, 5.13, BRASS, PEARL)
    plate_y(cut(0, 3.77, 5.18, 3.64, 1.21), 5.08, 5.63, NAVY, STEEL)
    n = (12, 8, 6)[level]
    turn((0, 5.59, 4.48), [(-.3, 2.7), (.51, 2.47), (1.42, 1.86), (1.67, 1.04)], GLAZE, COAT, n)
    for s in SIDES:
        box((s*4.86, 2.47, .32), (.84, 4.41, .83), PEARL, ENAMEL, 0)
        box((s*4.56, 2.4, 6.83), (1.01, 4.42, 1.06), PEARL, ENAMEL, 0)
        if level < 2:
            for z in (2.03, 3.74, 5.47):
                box((s*5.24, 2.69, z), (.31, 3.96, .18), SILVER, ALLOY, 0)
                box((s*5.24, 3.92, z-.82), (.17, .32, 1.32), LAMP, LIT, 0)
            for x in (1.52, 3.36):
                box((s*x, 2.61, -.29), (.16, 4.19, .41), BRASS, ALLOY, 0)
            box((s*4.09, 2.42, -.34), (.32, 2.17, .25), ICE, LIT, 0)
            box((s*2.09, 4.13, -.39), (3.67, .27, .21), LAMP, LIT, 0)
            for i in range(3):
                box((s*(2.21+.82*i), 1.85, 7.28), (.59, 3.49, .37), COPPER, ALLOY, .07)
    if level < 2:
        box((0, 2.32, 7.19), (3.82, 4.69, .93), NAVY, ALLOY, .26)
        box((0, 2.3, 7.72), (2.62, 3.67, .17), STEEL, ALLOY, .08)
        stripe((0, 6.21, 4.48), 2.48, .26, LAMP, LIT, n)
        cyl((0, 7.1, 4.48), (0, 9.25, 4.48), .19, COPPER, ALLOY, 6)
        lantern((0, 9.55, 4.48), .44, ICE, level)
        if not level:
            for x in (-3.38, 3.38):
                for i in range(6):
                    box((x, 5.64, 1.83+i*.58), (1.65, .27, .18), SILVER, ALLOY, 0)
            for i in range(9):
                box((i-4, .4, -.39), (.73, .22, .15), GOLD, ALLOY, 0)


PARTS = pier, berth, bridge, davit, lookout
