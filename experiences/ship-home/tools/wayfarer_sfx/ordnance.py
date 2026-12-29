# SPDX-License-Identifier: GPL-3.0-or-later
"""Locally conducted weapons, sensor return, shields and structure."""


def cannon(s):
    # A short armature stroke, the release, then a return spring on the mount.
    s.knock(.006, 238, .79, .024, -.35)
    s.knock(.028, 132, .98, .06, .43, .58)
    s.weight(.033, 63, 1.69, .142)
    blast = s.curve(.016, 0, .033, 1, .086, .38, .31, 0)
    s.air(107, 409, .89 * blast, .29)
    s.air(472, 2200, .62 * blast, .61)
    s.air(2390, 7510, .23 * blast, .58)
    s.rotor(s.curve(.008, 737, .074, 324, .27, 182), blast * .38, 36, -.26)
    s.knock(.209, 189, .46, .057, .47)
    s.knock(.257, 312, .22, .047, .39)


def beam(s):
    # Match the .48 s emitter stroke. A continuous arc, not a pitched shot.
    s.knock(.008, 196, .81, .056, .39)
    s.weight(.026, 93, .96, .109)
    arc = s.curve(.006, 0, .026, 1, .09, .66, .407, .51, .468, 0)
    arc *= 1 + .41 * s.drift(110)
    s.air(204, 510, arc * .44)
    s.air(812, 3720, arc * .28, .67)
    s.air(3710, 7450, arc * .11, .63)
    hz = s.curve(0, 194, .05, 347, .38, 311, .47, 184)
    s.rotor(hz, .47 * arc, 24, -.31, .94)
    s.rotor(hz * 2.91, .26 * arc, 37, .38)
    s.knock(.461, 249, .39, .043, .38)


def seeker(s):
    s.knock(.01, 117, .82, .072, .37)
    s.knock(.083, 242, .68, .045, .48)
    s.weight(.113, 73, 1.12, .16)
    exhaust = s.curve(.062, 0, .134, 1, .293, .58, .892, 0)
    s.air(135, 643, .42 * exhaust, .47)
    s.air(812, 5010, .25 * exhaust, .67)
    s.rotor(s.curve(.08, 165, .32, 316, .95, 74), .4 * exhaust, 19, .47)


def shield(s):
    # Travelling stress, with a shorter pulse reaching the frame.
    s.weight(.016, 91, .88, .109)
    glint = s.curve(0, 0, .02, 1, .067, .53, .27, .28, .57, 0)
    s.air(943, 4120, glint * .27)
    for ratio in [1, 1.57, 2.49]:
        s.rotor(s.curve(0, 219, .07, 364, .48, 284) * ratio, glint * .33, 11, core=.91)


def collapse(s):
    s.knock(.006, 171, .59, .041, .33)
    s.weight(.047, 54, 1.25, .205)
    snap = s.curve(.005, 0, .029, 1, .075, .38, .18, .67, .68, 0)
    s.air(144, 471, .52 * snap, .4)
    s.air(614, 5170, .39 * snap, .67)
    hz = s.curve(.01, 347, .089, 249, .35, 98, .74, 67)
    for ratio, pan in [(1, -.26), (1.57, .36), (2.48, -.44)]:
        s.rotor(hz * ratio, .39 * snap, 22, pan, .91)
    for t, pan in [(.12, .58), (.194, -.53), (.223, -.37), (.348, .36)]:
        s.knock(t, 821, .27, .024, pan, .68)


def armour(s):
    s.knock(.007, 137, .98, .09, edge=.66)
    s.knock(.023, 86, .74, .116)
    s.weight(.018, 63, 1.35, .131)
    s.air(223, 1860, s.curve(0, 0, .016, .67, .083, .17, .32, 0))
    s.knock(.074, 317, .31, .083)
    s.knock(.147, 237, .38, .071)
    s.knock(.239, 461, .19, .049)
