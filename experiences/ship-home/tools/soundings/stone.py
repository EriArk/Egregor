# SPDX-License-Identifier: GPL-3.0-or-later
"""Countertide, Wind choir, Glassfall and the hand recorder."""
import numpy as np

from microphone import CREST, LIFT, SETTLE, TAU, arc, clock, ease, phase

BASALT = [(1., 1.), (1.32, .77), (2.27, .54), (3.91, .39), (6.21, .24), (9.79, .11)]
OPAL = [(1., 1.), (1.008, .51), (2.62, .26), (4.83, .16), (7.85, .062)]
TUBE = [(1., 1.), (1.99, .51), (3.015, .37), (4.19, .16), (6.12, .075)]


def prism(s):
    """Two banks of rubbed opals settle into a nearly pure 3:2 interval."""
    t, r = s.t, s.rng
    seam = arc(t, 0, 0, .65, .46, 1.08, .29, LIFT, .85, 2., .35, CREST, 1.,
               4.81, .27, SETTLE, .68, 6.29, .11, 6.88, 0)
    s.air(71, 187, .154 * seam, .22)
    s.air(236, 530, .097 * seam)
    for at, p, base in [(.36, -.6, 139), (.84, .54, 183), (LIFT, -.36, 98), (1.31, .43, 121),
                        (SETTLE, .45, 104), (5.83, -.62, 139)]:
        s.contact(at, base, .47, .11, p, BASALT, .18, .003, -.22)
        u = clock(.76)
        s.put(.12 * s.friction(u, 490, 3190, 270, .006) * np.exp(-u / .17), p, at)
    lift = arc(t, .79, 0, 1.54, .37, 2.42, .75, CREST, 1., 3.91, .99, 4.73, .63, 5.59, .11, 6.18, 0)
    orbit = phase(.09 + .21 * lift)
    # Width and amplitude of each mode change as contact rolls along the rim.
    # Broad, noisy friction narrows to a singing core at alignment.
    for p, root, initial in [(-1, 277.18, .782), (1, 415.76, 1.296)]:
        pan = .68 * p * np.cos(orbit - .84)
        ratio = arc(t, 1., initial, 1.87, .58 * initial + .42, 2.61, 1 + p * .072,
                    CREST, 1, 3.97, 1., 4.91, 1 + p * .13, 5.76, initial)
        wander = .016 * (1.09 - lift) * s.drift(t, 8) + .0019 * s.drift(t, 27)
        rub = .66 + .34 * np.cos(2 * orbit + p) ** 2 + .091 * s.drift(t, 21)
        for multiple, gain, detune in [(1, .428, 0.), (1.006, .21, .001), (2.64, .179, .004),
                                        (4.77, .104, .003), (7.26, .056, .007)]:
            hz = root * multiple * (ratio + wander + detune * s.drift(t, 3))
            a = phase(hz)
            rough = .36 * (1.4 - lift) * s.drift(t, 57 + 10 * multiple)
            s.put(gain * np.sin(a + rough) * lift * rub, pan)
        s.put(.077 * s.friction(t, 775, 3610, 429, .008) * lift * rub, pan)
    # A much larger stationary crystal responds sympathetically.
    s.contact(CREST, 138.59, .72, .53, -.11, OPAL, .02, .012)
    for at, root, p in [(1.46, 623, -.68), (2.08, 831, .48), (3.38, 554, -.31),
                        (3.46, 831, .33), (3.53, 1109, .58), (4.63, 622, -.4), (5.64, 415, .45)]:
        s.contact(at, root, .326, .51, p, OPAL, .042, .009, -.025)
        for j in range(5):
            s.contact(at + r.uniform(.03, .48), root * r.uniform(1.2, 3.2),
                      r.uniform(.04, .11), .086, p, OPAL, .16)
    for p in [-1, 1]:
        # Small facets catch briefly on each revolution of the two clusters.
        light = np.maximum(0., np.cos(3 * orbit + p))**6
        s.put(.067 * s.friction(t, 1770, 7830, 146, .006) * light * lift,
              .68 * p * np.cos(orbit - .84))
    s.reflections([(7, -.46, -.23), (48, .67, .72), (119, .48, -.61), (178, -.24, .72)], 2.35, .43, 6590)


def steppe(s):
    """The gust has to travel from pipe to pipe. One jumps a register."""
    t, r = s.t, s.rng
    comb = arc(t, 0, 0, .92, .41, LIFT, .28, 1.91, .64, 2.54, .39, 3.21, 1,
               3.83, .73, 4.26, .84, 5.03, .32, SETTLE, .43, 6.1, .24, 6.96, 0)
    s.air(63, 206, .28 * comb, .29)
    s.air(304, 689, .197 * comb)
    s.air(1310, 3530, .071 * comb**2, .7)
    for p in [-.67, .48]:
        ripple = .74 + .51 * s.drift(t, 14)
        s.put(.123 * ripple * s.friction(t, 620, 1950, 226, .016) * comb, p)
        s.put(.091 * ripple * s.friction(t, 3040, 8930, 914, .004) * comb, p)
    for hz, p, start, bloom, end, strength in [
            (104., -.72, .59, 1.72, 3.65, .73), (155.5, -.33, 1.21, 2.31, 4.87, .71),
            (208., .53, 1.85, 3.27, 5.11, .68), (138.4, .14, 2.76, 3.64, 5.29, .82),
            (310., .75, 3.19, 4.08, 4.86, .31), (155., -.63, 4.65, 5.58, 6.84, .47)]:
        blowing = arc(t, start, 0, bloom, 1., end, 0) * (.66 + .34 * comb)
        drive = blowing * (1 + .13 * s.drift(t, 5) + .066 * s.drift(t, 18))
        # The narrow pipes catch an octave above the bore. Vortex shedding
        # on the stone lip stays audible before and after the pitched core.
        speed = hz * (.935 + .072 * drive + .014 * s.drift(t, 13) + .009 * s.drift(t, 41))
        a = phase(speed)
        shift = ease((drive - .65) * 3.1)
        sound = np.sin(a) * (1 - .68 * shift) + np.sin(2 * a + .34) * (.19 + .68 * shift)
        sound += (.16 + .28 * shift) * np.sin(3 * a + .81) + .093 * np.sin(4 * a)
        sound += .39 * s.noise(t, hz * .86, hz * 1.14) + .22 * s.noise(t, hz * 1.95, hz * 2.12)
        s.put(strength * np.tanh(sound) * drive, p)
        s.put(.177 * strength * s.noise(t, hz * 3.5, hz * 6.9) * blowing**.52, p)
    for at in [1.05, 2.34, 3.68, 4.21, 5.33, 5.88, 6.28]:
        p = r.uniform(-.72, .72)
        for i in range(8):
            s.contact(at + r.exponential(.084), r.uniform(377, 980), r.uniform(.04, .18),
                      .019, p, BASALT, .53)
    s.reflections([(23, -.38, .66), (96, .61, -.78), (204, .47, .58)], 1.48, .31, 3310)


def ember(s):
    """Gas cavities break through, molten beads fall and contract on basalt."""
    t, r = s.t, s.rng
    heat = arc(t, .01, 0, .82, .28, 1.09, .16, 1.34, .78, 1.85, .59, 2.38, .47,
               2.91, .88, CREST, 1., 3.75, .69, 4.66, .41, SETTLE, .16, 6.87, 0)
    s.air(46, 131, .36 * heat, .2)
    s.air(147, 415, .28 * heat)
    s.air(621, 1710, .109 * heat**1.6, .78)
    s.put(.14 * s.friction(t, 191, 629, 154, .019) * heat, .59 * np.sin(4 * t))
    for at, p, level, hz in [(.53, -.67, .28, 91), (LIFT, -.39, .99, 54), (1.62, .55, .51, 71),
                             (2.84, -.54, .55, 68), (3.29, .26, 1., 49), (3.54, .71, .47, 83)]:
        u = clock(1.46)
        # A short compression front precedes a pitched, progressively
        # noisier release. A hard rim transmits the load up the column.
        a = TAU * hz * (u + .052 * (1 - np.exp(-u / .042)))
        wave = np.sin(a) + .54 * np.sin(2.12 * a) + .34 * np.sin(3.48 * a + .42)
        wave += .46 * s.noise(u, 87, 354) * ease(u / .072)
        s.put(1.9 * level * wave * ease(u / .008) * np.exp(-u / .196), p, at)
        s.contact(at + .008, 2.91 * hz, level, .134, p, BASALT, .32, .0024, .09)
        s.put(.44 * level * s.noise(u, 461, 2520) * np.exp(-u / .166) * ease(u / .017), p, at)
    rain = arc(t, 1.14, 0, 1.66, .34, 2.28, .27, 3.49, .51, 4.29, 1., 4.86, .82,
               SETTLE, .49, 6.27, .19, 6.79, 0)
    for p in [-.75, .64]:
        s.put(.114 * s.friction(t, 1400, 6210, 171, .007) * rain, p)
    # Small glassy pellets bounce with shorter flights each time. On a
    # few of them a high brittle tick arrives later as the bead cools.
    for at in r.uniform(1.58, 6.32, 116):
        hz, p = r.uniform(492, 2210), r.uniform(-.82, .82)
        level = np.interp(at, t, rain) * r.uniform(.24, .74) * (800 / hz)**.55
        gap = r.uniform(.057, .18)
        s.contact(at, .35 * hz, .41 * level, .024, p, BASALT, .37)
        for i in range(r.integers(1, 5)):
            s.contact(at, hz, level * .55**i, .046, p, OPAL, .29, .00048)
            at += gap
            gap *= .57
            p *= 1.05
        if r.random() < .18:
            s.contact(at + r.uniform(.14, .69), hz * 1.82, .47 * level, .085, p, OPAL, .33)
    for at, hz, p in [(5.39, 411, -.4), (SETTLE, 621, .56), (6.16, 831, .29), (6.58, 1561, -.52)]:
        s.contact(at, hz, .41, .089, p, OPAL, .32)
    s.reflections([(16, -.58, -.2), (43, .63, .67), (103, -.53, -.59), (159, .34, .3)], 1.84, .32, 4890)


def contact(s):
    """Thumb on a milled slide, over-centre lever, spring and felt stop."""
    t = s.t
    shell = [(1., 1.), (1.64, .61), (2.31, .48), (4.47, .34), (8.8, .13)]
    brass = [(1., 1.), (1.19, .44), (2.73, .33), (4.12, .19), (7.61, .1)]
    grip = arc(t, 0, 0, .027, .85, .061, .31, .113, .65, .144, .11, .205, .38, .334, 0)
    s.put(.21 * s.friction(t, 260, 1540, 328, .006) * grip, -.2)
    s.put(.089 * s.friction(t, 1730, 7480, 719, .003) * grip, .12)
    s.contact(.012, 152, .69, .03, -.08, shell, .14, .002, .28)
    for i, at in enumerate([.033, .044, .052, .058, .063, .067]):
        s.contact(at, 579 + i * 22, .19, .005, -.17 + i * .04, brass, .37)
    for at, force, p in [(.071, 1., .04), (.082, .37, .1), (.158, .82, .21), (.184, .26, .16)]:
        s.contact(at, 198, force, .022, p, shell, .3, .00044, .17)
        s.contact(at + .0015, 1138, .52 * force, .009, p, brass, .68, .00031)
    s.contact(.093, 873, .23, .046, -.21, brass, .17, .002, -.046)
    s.contact(.164, 133, .83, .043, 0., TUBE, .11, .002, -.11)
    s.contact(.231, 681, .16, .018, .15, brass)
    s.reflections([(2.7, -.46, -.21), (6.3, .39, .58), (13., .21, -.69)], .146, .19, 6550)
