# SPDX-License-Identifier: GPL-3.0-or-later
"""Transfer apron, ruins, distortions and three independently driven parts of a tram."""
import numpy as np

from dsp import RATE, TAU, ease, phase, seconds

FRAME = [(1, 1), (1.58, .76), (2.48, .31), (4.33, .26), (7.13, .12)]
PLATE = [(1, 1), (1.47, .62), (2.89, .5), (3.94, .26), (6.65, .19), (9.2, .13)]
CERAMIC = [(1, 1), (1.33, .27), (2.68, .54), (5.02, .21), (8.54, .07)]


def apron(s):
    # A large plenum under the transfer floor and slotted vents along the
    # open edge. Keep the freight hoist out of this distant perspective.
    flow = s.swell(3.81)
    s.air(47, 114, .14 + .068 * flow, .18)
    s.air(118, 395, .217)
    s.air(570, 1360, .071 + .043 * s.swell(.83), .82)
    s.air(1750, 5120, .05 * (.43 + s.swell(.46)), .9)
    s.sing(91.8 + .64 * flow, 3.7, .118, -.27, .6)
    s.sing(247 + 5.4 * flow, 9, .094 * s.swell(2.1), .46)
    # A pneumatic accumulator cuts in, holds for a moment and bleeds down.
    for at, side in [(1.9, -.51), (11.77, .48), (16.94, -.63), (25.5, .34)]:
        hold = s.rng.uniform(.85, 2.63)
        t = seconds(hold + 3.5)
        pressure = ease(t / .53) * np.exp(-np.maximum(t-hold, 0) / .52)
        motor = np.sin(TAU * np.cumsum(92 + 62 * pressure) / RATE)
        s.emit((motor + s.noise(174, 512, len(t))) * pressure * .132, side, at)
        hiss = ease(t/.053) * np.exp(-t/.38)
        s.emit(.22 * hiss * s.noise(1350, 5460, len(t)), side, at+hold)
        s.strike(at+hold+.054, 302, .363, .093, side, PLATE)
        s.strike(at+hold+.12, 117, .49, .156, side, FRAME)
    s.room(.39, .021, 1.36, 3280)


def vault(s):
    # Slits admitting air into the upper chamber, with very long paths
    # back from the far walls. The dry sound stays small in this space.
    s.air(63, 157, .126 + .07 * s.swell(5.16), .17)
    s.air(192, 635, .163 * (.48 + s.swell(2.88)))
    s.air(860, 2330, .039 * (.38 + s.swell(1.6)), .86)
    s.sing(183, 4.3, .074 * s.swell(4.47), -.46)
    s.sing(267, 7.5, .063 * s.swell(3.1), .23)
    for at, base, side in [(3.51, 648, .55), (15.16, 431, -.58), (26.85, 796, -.18), (31.1, 543, .68)]:
        # Small loose fragments skitter along a stone shelf.
        gap = .35
        for j in range(5):
            s.strike(at, base * s.rng.uniform(.86, 1.14), .57 * .67**j, .122, side, CERAMIC)
            at += gap
            gap *= .69
    for at in [1.2, 8.3, 9.67, 21.19, 32.52]:
        t = seconds(.31)
        drip = np.sin(TAU * s.rng.uniform(822, 1200) * t * (1 + 2.97 * t))
        s.emit(.42 * drip * ease(t/.002) * np.exp(-t/.039), s.rng.uniform(-.73, .73), at)
    s.room(1.52, .093, 5.63, 3970)


def fold(s):
    # Two irregular counter-sweeps couple through slowly moving sidebands.
    # The pressure centre remains stable while the upper threads change ears.
    tide = s.swell(4.86) - .5
    spiral = np.sin(TAU * (s.t * 5 / s.length + .18 * tide))
    s.air(58, 142, .11, .29)
    s.air(208, 710, .085)
    s.air(1260, 4710, .033 * (.75 + tide), .94)
    s.sing(89 + 13 * tide, 4.8, .16 + .037 * spiral, core=.45)
    s.sing(173 - 16 * tide, 8.7, .119 - .074 * spiral, .3)
    for sign in (-1., 1.):
        swell = s.swell(2.86)
        drift = 333 + sign * (42 * tide + 9 * spiral)
        s.sing(drift, 3.3, .076 * swell, sign * .6, .21)
        s.sing(drift * 2.147, 17, .038 * (.17 + swell), -.48 * sign * spiral)
        for at in s.rng.uniform(0, s.length, 5):
            t = seconds(s.rng.uniform(1.25, 2.9))
            p = t / t[-1]
            # A tail unfurls before the excitation, then vanishes rapidly.
            hz = s.rng.uniform(450, 720) * 2 ** (sign * .68 * ease(p))
            grain = np.sin(TAU * np.cumsum(hz) / RATE) * s.noise(0, 31, len(t))
            s.emit(.11 * p**2 * ease((1-p)/.09) * grain, sign*.52, at)
    s.room(.41, .071, 3.84, 3800)


def motor(s):
    # A floating axle tone with a broad mechanical transmission, a slightly
    # eccentric winding and audible slot harmonics above small-speaker cutoff.
    load = .79 * s.swell(2.2) + .21 * s.swell(.27)
    rpm = 58 + 5.4 * load + .6 * np.sin(TAU * s.t * 23 / s.length)
    hub = phase(rpm)
    s.emit(.125 * np.sin(hub) + .079 * np.sin(hub*2 + .27) + .037 * np.sin(3 * hub))
    s.air(58, 182, .16, .21)
    s.air(203, 463, .103)
    s.sing(rpm * 2.04, 7, .11, -.14)
    s.sing(rpm * 4.98, 12, .079 * (.68 + load), .41, .51)
    s.sing(rpm * 8.12, 23, .068 * (.74 + load), -.36)
    s.sing(rpm * 13, 28, .047 * load, .14)
    s.air(1360, 3610, .026 + .047 * load, .78)
    s.room(.27, .008, .47, 3090)


def rail(s):
    # Staggered bogies over uneven expansion joints. Rubber bushings take
    # most of the weight, then a faster shiver travels up the steel cabin.
    wear = .46 + .44 * s.swell(.69) + .19 * s.swell(.13)
    s.air(103, 322, .24 * wear, .54)
    s.air(439, 1270, .136 * wear, .78)
    s.air(1740, 3890, .086 * wear, .9)
    s.grains(133, 410, 1760, .014, .28 * wear)
    at = .31
    while at < s.length:
        side = s.rng.uniform(-.47, .47)
        scale = s.rng.uniform(.33, .82)
        for axle, gain in [(0., 1.), (s.rng.uniform(.115, .183), .72)]:
            start = at + axle
            s.strike(start, s.rng.uniform(85, 121), scale * gain, .088, side, FRAME, bend=.21)
            s.strike(start+.012, s.rng.uniform(344, 471), scale * gain * .57, .049, -side, PLATE)
            s.strike(start+.033, 860, scale * gain * .19, .069, side, PLATE)
        at += s.rng.uniform(.63, 1.47)
    s.room(.38, .011, .55, 3970)


def filament(s):
    # Bowed conductor and short static trains. Leave space for the wheel
    # attacks below this layer and keep its high whine mostly air.
    tension = s.swell(2.17)
    drift = 438 + 68 * tension + 16 * s.swell(.39)
    s.air(197, 645, .154 + .09 * tension, .61)
    s.air(871, 2820, .096 * (.63 + s.swell(.58)), .77)
    s.air(3530, 7760, .038 * tension, .92)
    s.sing(drift, 12, .109 * (.22 + tension), -.34)
    s.sing(drift * 1.97, 19, .075 * (.3 + s.swell(1.69)), .58)
    s.grains(179, 2700, 7490, .005, .39 * s.swell(.4))
    s.room(.29, .022, 1.64, 4530)
