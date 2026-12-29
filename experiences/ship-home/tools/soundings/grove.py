# SPDX-License-Identifier: GPL-3.0-or-later
"""Golden crossing, Amber spiral, Lantern bloom and Rain fountains."""
import numpy as np

from microphone import CREST, LIFT, SETTLE, TAU, arc, clock, ease, phase

STEM = [(1, 1.), (1.78, .59), (2.59, .44), (4.87, .27), (7.6, .17), (11.3, .06)]
CUP = [(1, 1.), (2.01, .59), (3.11, .43), (5.04, .24), (6.17, .12)]
SHELL = [(1, 1.), (1.012, .38), (2.45, .53), (3.97, .27), (5.54, .17), (9.2, .06)]


def orchard(s):
    """A few heavy-winged scouts, a long draft of flyers and the far tree."""
    t, r = s.t, s.rng
    flow = arc(t, 0, 0, .75, .28, LIFT, .21, 1.84, .51, CREST, 1,
               4.2, .77, 4.97, .29, SETTLE, .19, 6.84, 0)
    s.air(74, 197, .15 * flow, .26)
    s.air(368, 770, .14 * flow)
    s.air(1058, 3160, .078 * flow, .77)
    # Leaves on the departure bank flex, then shiver as the weight comes off.
    for at, p, weight in [(.38, -.69, .47), (LIFT, -.64, .87), (1.53, -.41, .58),
                          (4.53, .27, .46), (5.15, .61, .69), (SETTLE, .75, .5)]:
        s.contact(at, r.uniform(173, 249), .42 * weight, .059, p, STEM, flex=-.12)
        u = clock(.63)
        pluck = ease(u / .044) * np.exp(-u / .19)
        s.put(s.friction(u, 715, 4730, 199, .007) * pluck * weight * .17, p, at)

    for i in range(24):
        # Each thorax has its own register and stroke rate. A few pass
        # close enough to hear the two surfaces of a wing catch the air.
        near = i < 4
        centre = [1.92, 3.19, 3.61, 4.85][i] if near else np.clip(r.normal(CREST, .77), 1.51, 5.46)
        length = 2.25 if near else r.uniform(2.2, 3.05)
        u = clock(length)
        travel = (u / length - .5) * 2
        direction = np.tanh(travel * (3.2 if near else 1.7))
        pan = .75 * direction + .13 * s.drift(u, 3)
        lift = (1 - travel**2)**2 / (1 + (travel * (3.3 if near else .93))**2)
        beats = phase(r.uniform(11, 22) * (1 + .23 * s.drift(u, 6)))
        pitch = r.choice([109., 139., 174., 202.]) * r.uniform(.94, 1.08)
        hz = pitch * (1 - .062 * direction + .048 * s.drift(u, 7) + .011 * s.drift(u, 41))
        a = phase(hz)
        wing = .73 * np.sin(a) + .55 * np.sin(2 * a + .8) + .26 * np.sin(3 * a - .45)
        wing += (.071 + .051 * np.sin(beats)) * np.sin(5. * a + 1.3 * np.sin(a))
        wing += .33 * s.noise(u, 1.4 * pitch, 3.7 * pitch)
        wing *= .74 + .18 * np.cos(beats) + .18 * s.drift(u, 12)
        wing += (.68 if near else .36) * (1 + np.sin(beats))**2 * .25 * (
            s.noise(u, 450, 1130) + .68 * s.friction(u, 1630, 4880, 890, .0027))
        s.put(wing * lift * (.76 if near else .18), pan, centre - length / 2)

    # Chitin brushes at the far tree. Fine pollen remains in the light
    # after the near wing beats have fallen away.
    dust = arc(t, 1.8, 0, 3., .28, 3.64, .62, 4.36, 1, 5.2, .48, 6.38, .16, 6.92, 0)
    s.put(.089 * dust * s.friction(t, 2860, 9430, 310, .006), .55 * np.tanh(t - CREST))
    for at, pan, root in [(.67, -.62, 897), (3.67, .12, 1230), (5.23, .57, 904), (6.03, .72, 748)]:
        for j in range(9):
            s.contact(at + j * (.016 + j * .0013), root * (1. + .19 * np.sin(.49 * j)),
                      .109 * np.sin(.31 * j), .021, pan, SHELL, .23, .0018, -.22)
    # The last pair fold their wings. Short uneven ridges on the covers
    # give a softer rubbing chirr between the hard clicks.
    for at, p, level in [(.57, -.64, .085), (4.98, .62, .12), (5.93, .76, .09), (6.29, .68, .048)]:
        u = clock(.34)
        rub = phase(54 + 17 * s.drift(u, 17) - 82 * u)
        pitch = phase(1320 + 220 * np.sin(u * 13) + 71 * s.drift(u, 34))
        tooth = .5 * np.sin(pitch) + s.noise(u, 1120, 2570)
        bow = np.sin(np.pi * u / .34)**1.6
        s.put(level * tooth * bow * (.5 + .5 * np.cos(rub))**2, p, at)
    s.reflections([(6, -.62, -.2), (21, .61, .59), (43, .38, -.72)], .73, .28, 5180)


def autumn(s):
    """A moving front peels leaves from two banks, then samaras autorotate."""
    t, r = s.t, s.rng
    gust = arc(t, 0, 0, .63, .18, 1.06, .11, 1.47, .58, 2.13, .37, 3.22, .89,
               3.62, 1, 4.16, .52, 4.89, .65, SETTLE, .27, 6.66, 0)
    s.air(72, 202, .25 * gust, .24)
    s.air(240, 635, .24 * gust)
    sweep = np.sin(phase(arc(t, 0, .09, 1.5, .21, CREST, .72, SETTLE, .18)))
    # Slow low rustle, faster broken edges and little tears in the leaf.
    for lo, hi, frequency, decay, level in [(249, 874, 80, .031, .18), (849, 2310, 111, .012, .15),
                                             (2210, 4780, 218, .006, .077), (4390, 11060, 125, .004, .055)]:
        for p in [-.45, .45]:
            wind = .56 * gust * (1 + .52 * s.drift(t, 8))
            s.put(level * s.friction(t, lo, hi, frequency, decay) * wind, p + .44 * sweep)
    for at in r.uniform(.32, 6.59, 121):
        force = .21 + .79 * np.interp(at, t, gust)
        p = r.uniform(-.87, .87)
        hz = r.uniform(328, 917)
        for j in range(3):
            s.contact(at, hz, force * r.uniform(.06, .33), .008, p, STEM, edge=.61, flex=.14)
            at += r.uniform(.006, .045)

    for i, bank in enumerate([-1, 1]):
        # Two beating rotors swing apart, accelerating independently.
        turn = phase(arc(t, .8, 2., 2.13, 8., 3.64, 18.7 - 3.9 * i, 4.7, 12., 5.8, 3.1)
                     * (1. + .084 * s.drift(t, 6)))
        approach = arc(t, 1.1, 0, 2.26, .36, 2.74, .21, CREST + .34 * i, 1,
                       4.21, .39, 4.87 + .23 * i, .62, 5.81 + .14 * i, 0)
        drum = (.5 + .5 * np.sin(turn))**4 + .34 * (.5 - .5 * np.sin(turn + .51))**8
        flutter = s.noise(t, 176, 422) + .59 * s.noise(t, 800, 2260)
        flutter += .32 * s.friction(t, 3100, 7030, 560, .0029)
        s.put(.86 * flutter * approach * drum, bank * .77 * np.sin(t * 3.3 + sweep))
        at = SETTLE + .36 * i
        for j, delay in enumerate([.0, .133, .216, .26]):
            s.contact(at + delay, 305 + 104 * i, .63 * .62**j, .026, bank * .63, STEM, .37)
    for at, p in [(1.13, -.71), (2.62, .69), (3.27, -.78), (4.87, .73), (5.85, -.54)]:
        u = clock(.39)
        brush = s.friction(u, 1200, 7210, 314, .005)
        s.put(.159 * brush * np.sin(np.pi * u / .39)**3, p * np.cos(7.9 * u), at)
    s.reflections([(8, -.43, .21), (27, .54, -.59), (51, .28, .78)], .59, .21, 3830)


def bead(s, at, hz, level, pan):
    """A trapped air bubble contracts just after a drop hits the water."""
    tau = .012 * (780 / hz)**.57
    t = clock(7 * tau)
    a = TAU * hz * t * (1 + .087 * t / tau)
    splash = s.noise(t, 1050, 8600) * np.exp(-2.6 * t / tau)
    x = np.sin(a) + .22 * np.sin(1.98 * a) + .62 * splash
    s.put(level * x * ease(t / .00054) * np.exp(-t / tau), pan, at)


def fen(s):
    """Water pressure, separating lips, a lungful of luminescent spores."""
    t, r = s.t, s.rng
    lungs = arc(t, .05, 0, .81, .39, LIFT, .15, 2.11, .51, 2.78, .25,
                3.72, 1, 4.52, .66, 5.26, .31, SETTLE, .34, 6.9, 0)
    s.air(54, 117, .23 * lungs, .15)
    s.air(145, 365, .16 * lungs)
    s.air(620, 1970, .088 * lungs)
    for at, base, p, power in [(.51, 207, -.47, .41), (LIFT, 155, -.71, .74),
                               (1.88, 232, .54, .58), (2.62, 174, -.21, .73),
                               (CREST, 138, .12, 1.), (3.92, 209, .63, .74), (4.84, 277, -.54, .47)]:
        # Viscous film stretching then parting in a run of wet clicks.
        for j in range(10):
            bead(s, at - .16 + .016 * j, r.uniform(460, 1540), r.uniform(.08, .32) * power, p)
        s.contact(at, base * .74, power, .106, p, CUP, .08, .007, .45)
        s.contact(at + .062, 2 * base, .44 * power, .43, p, SHELL, .035, .022, -.06)
        u = clock(2.45)
        swell = arc(u, 0, 0, .18, .48, .57, 1., 1.03, .62, 1.77, .21, 2.45, 0)
        throat = base * (1 + .009 * s.drift(u, 6) - .096 * np.exp(-u / .22) - .093 * (u / 2.45)**3)
        a = phase(throat)
        # The hollow throat changes formant as the petals spread. Breath
        # turbulence persists for a moment after the lips cease vibrating.
        body = np.sin(a) + .59 * np.sin(2 * a - .42) + .31 * np.sin(3 * a + .64)
        lips = .21 * np.sin(4 * a) + .12 * np.sin(5 * a) + .18 * s.noise(u, 430, 840)
        body += lips * (1 - swell) + .3 * s.noise(u, base * .91, base * 1.13)
        body *= .79 + .14 * s.drift(u, 21) + .08 * np.sin(29 * u)
        s.put(.55 * power * body * swell, p, at)
        exhale = s.noise(u, 1140, 3510) * (.83 + .26 * s.drift(u, 17))
        s.put(.117 * power * exhale * swell**.57, p, at + .26)
    spores = arc(t, 2.7, 0, 3.85, .68, 4.73, 1, SETTLE, .56, 6.84, 0)
    for p in [-.68, .68]:
        s.put(.038 * spores * s.friction(t, 2210, 7840, 231, .007), p)
    s.reflections([(4, .61, .16), (39, .42, -.72), (126, .34, .63)], 1.76, .34, 4160)


def reed(s):
    """Bending reeds exchange sheets of water. A late bead tips the last cup."""
    t, r = s.t, s.rng
    run = arc(t, 0, 0, .89, .15, 1.42, .33, 1.81, .18, 2.62, .64, 3., .48, 3.67, 1,
              4.19, .72, 4.54, .78, 5.54, .33, 6.13, .07, 6.56, 0)
    s.air(94, 286, .21 * run)
    s.air(465, 975, .1 * run)
    for at, p, hz, level in [(.49, -.67, 173, .34), (LIFT, -.56, 209, .83), (1.72, .67, 277, .61),
                             (2.14, -.45, 232, .72), (2.41, .38, 309, .58), (2.88, -.34, 207, .84),
                             (CREST, .18, 137, 1.), (3.72, -.67, 277, .7), (4.03, .64, 207, .72),
                             (4.52, -.31, 155, .63), (5.17, .42, 232, .58), (SETTLE, -.52, 277, .36)]:
        # Reed springs back, then the dew alights at the opposite bank.
        s.contact(at - .127, hz * .74, .38 * level, .047, p, STEM, .23, .003, -.31)
        s.contact(at, hz, 1.26 * level, .074, p, CUP, .15, .0016, .29)
        u = clock(.82)
        stream = ease(u / .046) * np.exp(-u / .343)
        water = .31 * s.friction(u, 500, 2240, 213, .009) + .19 * s.friction(u, 2290, 9580, 710, .004)
        s.put(water * stream * level, p * np.cos(5.6 * u), at)
        land = at + r.uniform(.33, .51)
        s.contact(land, hz * 1.51, .61 * level, .061, -p, CUP, .35, .002, -.16)
        for j in range(47):
            delay = min(.76, r.exponential(.16))
            pitch = 470 * 2 ** r.uniform(.0, 3.39)
            weight = .93 * level * (981 / pitch)**.36 * np.exp(-delay / .44)
            bead(s, land + delay, pitch, weight * r.uniform(.24, 1.), -p + r.uniform(-.24, .24))
    for at, hz, p in [(.72, 1260, .56), (6.22, 1170, .42), (6.41, 831, .41), (6.76, 1540, -.38)]:
        bead(s, at, hz, .5, p)
    s.reflections([(5, .62, .21), (29, -.39, .62), (61, .46, -.81)], .97, .29, 5780)
