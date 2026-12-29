# SPDX-License-Identifier: GPL-3.0-or-later
"""Supply arms for the three B-island exports. The climate dyes the cargo."""
from rig import *


def _feed(level):
    seat(level)
    conduit((0, -4.4, .1), (0, -8.1, 21.), 1.84, level)
    for s in SIDES:
        trestle((s*2.67, -4.67, 0), (s*3.78, -8.12, 21.), 3.01, .94, 5, level)
        if level < 2:
            strip((s*3.29, -3.16, 1.), (s*4.26, -6.47, 21.), .34, LAMP, level, 6)
    box((0, -8.22, 20.41), (9.71, 6.05, 6.51), IRON, ALLOY, .88 if level < 2 else 0)
    if level < 2:
        for s in SIDES:
            for i in range(3):
                box((s*4.93, i*1.36-9.54, 20.41), (.31, .57, 4.36), LAMP, LIT, 0)


def seed_vault(level):
    """Twin climate locks with a shared watering gimbal and glazed ribs."""
    _feed(level)
    n = (12, 9, 6)[level]
    for s in SIDES:
        x = s*6.05
        end = 44.83 if s > 0 else 39.08
        bar((0., -7., 19.), (x, -12.3, 22.8), 2.86, COPPER)
        with place((x, -13., 20.), pitch(pi*.5)):
            span = end-20.
            turn(O, [(-.57, 2.59), (2.8, 4.79), (span*.6, 4.79), (span-3.62, 4.41),
                     (span-.42, 2.68), (span, 1.26)], "c9ffd9", DYE, n)
            for h in (.17, .46, .73):
                radius = 4.93 if h != .73 else 4.79
                stripe((0, span*h, 0), radius, 1.04, SILK, ENAMEL, n)
                if level < 2:
                    stripe((0, span*h+.74, 0), radius-.02, .42, IRON, ALLOY, n)
            if level < 2:
                for i in range(8):
                    with place(O, yaw(i*tau/8)):
                        line([(0, 0, 2.63), (0, 2.8, 4.8), (0, span*.6, 4.8),
                              (0, span-3.62, 4.44), (0, span-.37, 2.61)], .26, GOLD, ALLOY, 5)
                        for j in range(2):
                            with place((0, span*(.33+.25*j), 0), yaw(.384)):
                                box((0, 0, 4.43), (1.67, span*.14, .29), LAKE, GLASS_INK, 0)
                                if not level:
                                    box((0, -span*.057, 4.63), (1.21, .34, .19), LAMP, LIT, 0)
                cyl((0, span-.51, 0), (0, span+.57, 0), 2.11, NAVY, ALLOY, n)
                cyl((0, span+.49, 0), (0, span+.93, 0), 1.17, SOUNDING, LIT, n)
        bar((s*2.85, -7.13, 19.9), (s*3.49, -8.81, end-5.33), 1.01, PEARL)
        bar((s*3.49, -8.81, end-5.33), (x, -12.19, end-4.26), 1.13, GOLD)
        if level < 2:
            strip((s*2.85, -6.56, 19.9), (s*3.49, -8.31, end-5.33), .31, ICE, level, 6)
    capstan((0, -7., 26.), 2.32, 4.91, level, SOUNDING)


def freight(level):
    """Pallet of split pressure drums on a rail and a moving crosshead."""
    _feed(level)
    for s in SIDES:
        trestle((s*3.48, -7.84, 19.), (s*4.71, -6.56, 46.4), 3.17, .91, 7, level)
        bar((s*3.87, -8.88, 20.), (s*7.31, -23.23, 23.), 1.34, BRASS)
        bar((s*4.72, -6.28, 46.41), (s*7.31, -23.2, 44.25), 1.29, BRASS)
        bar((s*7.24, -22.47, 23.), (s*7.24, -22.47, 44.7), 1.65, STEEL)
        bar((s*5.87, -13., 23.45), (s*5.87, -13., 45.38), .84, GOLD)
        if level < 2:
            lantern((s*4.73, -4.36, 46.46), .71, LAMP, level)
            bar((s*3.49, -5.42, 19.), (s*3.49, -5.42, 46.7), .74, PEARL)
    for z in (23., 34., 44.):
        bar((-7.33, -22.33, z), (7.33, -22.33, z), 1.56, COPPER)
    for j in range(3):
        z = 26.71+j*6.78
        with place((0., -18.16, z), roll(-pi*.5)):
            n = (10, 8, 6)[level]
            turn(O, [(-7.53, 2.48), (-5.97, 3.18), (5.97, 3.18), (7.53, 2.48)],
                 GLAZE, DYE if j != 1 else COAT, n)
            for s in SIDES:
                stripe((0, s*4.09, 0), 3.31, 1.13, SILK, ENAMEL, n)
                if level < 2:
                    cyl((0, s*7.4, 0), (0, s*7.89, 0), 1.89, IRON, ALLOY, n)
                    cyl((0, s*7.76, 0), (0, s*8., 0), .71, ICE, LIT, n)
                    if not level:
                        for k in range(4):
                            with place(O, yaw((k+.15)*tau/4)):
                                box((0, s*7.98, 1.42), (.46, .22, .81), BRASS, ALLOY, 0)
    bar((-4.81, -6.72, 46.35), (4.81, -6.72, 46.35), 2.03, PEARL)
    if level < 2:
        # End stops clear the feed case at z=23.665 and the tie at z=45.335.
        with motor(SHUTTLE, (8.03, -.27)), place((0., 0., 34.41)):
            box((0., -4.14, 0.), (10.39, 2.37, 4.25), GLAZE, DYE, .49)
            box((0., -6.14, 0.), (4.88, 2.13, 3.78), NAVY, ALLOY, .32)
            for s in SIDES:
                box((s*5.19, -4.12, 0.), (.39, .62, 2.71), ICE, LIT, 0)
                cyl((s*1.53, -6.14, 0.), (s*1.53, -11.76, 0.), .44, GOLD, ALLOY, 7)
            box((0., -11.61, 0.), (5.37, 1.21, 3.21), BRASS, ALLOY, .24)


def survey(level):
    """A field lab returns samples to an outboard spectrometer."""
    _feed(level)
    for s in SIDES:
        blade([(s*3.17, -6.61, 18., 1.24, 1.47), (s*6.32, -8.13, 22., 1.33, 1.54),
               (s*11.6, -13.86, 28., 1.22, 1.82), (s*12.04, -18., 32., 1.09, 1.51)],
              GLAZE, DYE)
        bar((s*3.67, -9.71, 20.), (s*11.87, -18.84, 32.), .79, GOLD)
        capstan((s*11.29, -18.07, 32.), 2.69, 3.05, level)
        if level < 2:
            bar((s*10.71, -17.83, 32.), (s*4.67, -17.83, 28.), .77, PEARL)
    # Fixed trunnions and objective, Z spindle sweeps alternating lens cells.
    n = (18, 12, 8)[level]
    with place((0, -18., 32.), pitch(pi*.5)):
        turn(O, [(-9., 2.73), (-4.16, 3.71), (-1., 9.27), (1.69, 10.04),
                 (2.04, 9.48), (-.59, 3.86)], SILVER, ALLOY, n, False)
        cyl((0, -5.44, 0), (0, 4.41, 0), 3.38, LAKE, GLASS_INK, n)
        race((0, 1.18, 0), 9.94, .92, 1.13, GOLD, ALLOY, n)
        if level < 2:
            race((0, 1.7, 0), 10.05, .98, .42, ICE, LIT, n)
            for i in range(6):
                with place(O, yaw(tau*i/6)):
                    beam((0, -4.51, 3.), (0, 1.23, 9.93), .95, .99, COPPER, ALLOY, 0)
        with motor(AXLE_Z, O):
            race((0, 3.81, 0), 7.77, 1.46, 1.72, IRON, ALLOY, n)
            for i in range(4):
                with place(O, yaw(i*tau/4)):
                    bar((0, 3.61, 2.85), (0, 3.61, 7.82), 1.22, PEARL)
                    if level < 2:
                        turn((0, 3.77, 7.47), [(-1., 1.57), (.71, 1.81), (1.62, 1.46)],
                             BRASS, ALLOY, 8)
                        cyl((0, 5.36, 7.47), (0, 5.83, 7.47), 1.08, LAMP if i else ICE, LIT, 8)
        cyl((0, 4.23, 0), (0, 12.92, 0), .57, COPPER, ALLOY, 7)
        jewel((0, 12.3, 0), 1.69, 5.38, SOUNDING, 5)


PARTS = seed_vault, freight, survey
