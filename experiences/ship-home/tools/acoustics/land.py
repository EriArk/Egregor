# SPDX-License-Identifier: GPL-3.0-or-later
"""Atmospheres for the seven island recipes. No recordings or sample banks."""
import numpy as np

from dsp import RATE, TAU, ease, seconds

STONE = [(1, 1), (1.67, .63), (2.13, .41), (4.26, .28), (6.52, .17)]
GLASS = [(1, 1), (1.009, .46), (2.66, .38), (4.92, .17), (7.74, .055)]


def cinder(s):
    # Deep intermittent convection. Escaping gas blows across the mouth
    # of a vent, then the crust on top cools and fractures in little runs.
    heat = .24 + .53 * s.swell(3.3) + .28 * s.swell(.64)
    s.air(45, 128, .35 * heat, .16)
    s.air(98, 296, .14 + .21 * heat, .48)
    s.sing(146 + 31 * heat, 17, .115 * heat, -.36)
    s.air(390, 1160, .124 * heat + .045 * s.swell(.094))
    s.air(1580, 6200, .067 * s.swell(1.14), .86)
    s.grains(81, 155, 740, .024, .61 * heat)
    s.grains(29, 1020, 5980, .009, .81 * (.14 + s.swell(.79)**2))
    for at in s.rng.uniform(0, s.length, 26):
        hz = s.rng.uniform(126, 340)
        side = s.rng.uniform(-.76, .76)
        for i in range(s.rng.integers(1, 5)):
            at += s.rng.exponential(.095)
            s.strike(at, hz * (1 + .23 * i), s.rng.uniform(.29, .98), .048, side, STONE, bend=.69)
    s.room(.19, .034, 1.7, 2150)


def prism(s):
    # Thin, lightly coupled glass ridges. Air excites the lower modes even
    # in a lull. The occasional freely moving sliver touches its neighbours.
    gust = s.swell(4.27)
    s.air(148, 470, .118 + .043 * gust)
    s.air(605, 1550, .071 * s.swell(1.51), .81)
    s.air(2210, 7850, .026 + .023 * s.swell(.5), .91)
    s.sing(294 + 6 * gust, 11, .096 * s.swell(3.38), -.4)
    s.sing(393 - 3 * gust, 7, .088 * s.swell(2.09), .49)
    for at in s.rng.uniform(0, s.length, 12):
        hz = s.rng.choice([486, 618, 837, 1090, 1312]) * s.rng.uniform(.91, 1.08)
        side = s.rng.uniform(-.73, .73)
        gain = s.rng.uniform(.108, .36)
        for i in range(s.rng.integers(1, 4)):
            at += s.rng.uniform(.042, .36)
            s.strike(at, hz * s.rng.uniform(.97, 1.07), gain / (1 + i * .56),
                     s.rng.uniform(.21, .88), side, GLASS, attack=.005)
    s.grains(25, 3370, 8500, .004, .44 * s.swell(.8))
    s.room(.48, .047, 2.35, 5140)


def ochre(s):
    # Sand skips from one flank of a mesa to the other. The shadow beneath
    # a ledge whistles at a lower, much less stable pitch than the glass.
    gust = .6 * s.swell(2.7) + .4 * s.swell(.71)
    s.air(82, 278, .143 + .14 * gust)
    s.air(315, 640, .17 * gust)
    s.sing(176 + 59 * gust, 9, .15 * gust, -.48)
    s.sing(356 + 92 * gust, 24, .106 * s.swell(3.3), .37)
    s.air(1320, 2700, .19 * gust**2, .92)
    s.grains(630, 1800, 6720, .007, .17 * gust, -.26)
    s.grains(181, 840, 3520, .015, .32 * np.roll(gust, 11200), .3)
    for at in s.rng.uniform(0, s.length, 9):
        pan = s.rng.uniform(-.6, .6)
        gap = s.rng.uniform(.14, .28)
        for i in range(s.rng.integers(3, 7)):
            s.strike(at, s.rng.uniform(295, 503), .46 * .79**i, .032, pan + i*.036, STONE)
            at += gap
            gap *= .67
    s.room(.22, .059, 1.36, 3100)


def sward(s):
    # The same gust reaches two banks successively. A brighter, shorter
    # disturbance ahead of it rustles the exposed seed heads in close-up.
    gust = .58 * s.swell(2.1) + .42 * s.swell(.73)
    s.air(180, 514, .18 + .07 * gust)
    s.air(575, 1330, .09 * s.swell(.39), .78)
    for side in (-.54, .54):
        g = np.roll(gust, round(side * 23500))
        crest = .21 + .79 * s.swell(.16)
        s.grains(108, 732, 2540, .032, .31 * g * crest, side, .29)
        s.grains(310, 1840, 4720, .019, .18 * g**2, side, .32)
        s.grains(73, 3680, 8800, .012, .32 * crest * np.roll(g, -7211), side, .39)
    # Hollow stems bending together and springing back.
    for at in s.rng.uniform(0, s.length, 37):
        hz = s.rng.uniform(312, 718)
        s.strike(at, hz, .29, .034, s.rng.uniform(-.72, .72), STONE, attack=.01, bend=-.21)


def dusk(s):
    # A loose chorus of stridulating reeds. Unequal pulse lengths and
    # neighbouring individuals in several registers keep it off the beat.
    s.air(212, 540, .112)
    s.air(810, 1950, .054, .92)
    s.sing(2310, 171, .048 * (.45 + s.swell(.86)), .38)
    s.sing(3162, 201, .039 * s.swell(1.27), -.49)
    for hz, side, rate in [(1054, -.58, 13), (1640, .47, 24), (2480, .07, 37), (3250, -.4, 46)]:
        at = s.rng.uniform(0, 2)
        while at < s.length:
            length = s.rng.uniform(.24, 1.35)
            t = seconds(length)
            bow = np.sin(np.pi * t / length)
            drift = .018 * np.sin(39*t) + .046 * bow
            pitch = hz * (1 + drift) * s.rng.uniform(.94, 1.06)
            pulse = np.sin(TAU * rate * t * (.5 + .021 * t))**6
            x = np.sin(TAU * np.cumsum(pitch) / RATE) + .43 * s.noise(hz*.86, hz*1.18, len(t))
            gain = s.rng.uniform(.14, .37) * (1054 / hz)**.46
            s.emit(x * pulse * bow * gain, side, at)
            at += length + s.rng.uniform(.85, 4.4)


def shower(s):
    # A broad patter, softer surface underneath and isolated drops breaking
    # on leaves. Smaller impacts sit higher and closer to the listener.
    bank = .55 + .37 * s.swell(3.57) + .19 * s.swell(.38)
    s.air(186, 487, .165 * bank)
    s.air(560, 1510, .16 * bank, .81)
    s.air(1340, 4750, .135 * bank, .88)
    s.air(4070, 8960, .059 * bank, .91)
    s.grains(310, 690, 3420, .022, .186 * bank)
    s.grains(761, 2200, 7590, .008, .124 * bank)
    for at in s.rng.uniform(0, s.length, 112):
        hz = s.rng.uniform(450, 1560)
        t = seconds(.17)
        p = TAU * hz * t * (.75 + 9 * t)
        drop = np.sin(p) + .6 * s.noise(1170, 3910, len(t))
        scale = s.rng.uniform(.32, .85) * (830 / hz)**.5
        s.emit(scale * drop * ease(t/.001) * np.exp(-t/.017), s.rng.uniform(-.84, .84), at)
