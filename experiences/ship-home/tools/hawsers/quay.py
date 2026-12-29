# SPDX-License-Identifier: GPL-3.0-or-later
"""The waterline, the two boats and the newly staffed workbench."""
import numpy as np

from yard import (CLEAT, HULL, LAP, OAK, RATE, air, band, body, clock, drift,
                  knock, links, peak, put, rub, swash, unit, window)


def water(rng):
    t = clock(14.36 + LAP)
    wave = (.068*air(t, rng, 52, 182) + .034*air(t, rng, 230, 890)
            + .015*air(t, rng, 1240, 4380)) * (1 + .4*drift(t, rng, .74))
    for start, length, force in (
        (.12, 2.13, .68), (1.1, 1.51, .45), (2.68, 3.4, .88), (3.09, .76, .71),
        (5.45, 1.69, .51), (6.02, 2.73, .66), (7.61, 1.06, .51), (9.1, 3.36, .94),
        (10.59, .90, .59), (12.02, 2.04, .65), (13.01, 1.05, .48)
    ):
        put(wave, start, swash(rng, length, force), force)
    # Water rushing into the box under the boards.
    box = body(wave, [(103, 1., .014), (222, .64, .024), (421, .35, .021)], .93)
    return wave + .068*unit(box)*(.7 + .3*drift(t, rng, 2.1))


def mooring(rng):
    t = clock(12.73 + LAP)
    swell = air(t, rng, 52, 219) * (.57 + .42*drift(t, rng, 1.21))
    wave = .053*unit(body(swell, HULL, 1., .34)) + .04*swell + .021*air(t, rng, 213, 1160)
    # Three slow changes in pressure at the pads. The ring and chain do
    # not move on every wash. They remain audible between two long draws.
    for at, pitch, k in ((.72, 87, .32), (4.17, 119, .41), (9.63, 68, .48)):
        put(wave, at, rub(rng, 1.26, pitch, -.18, .18, HULL), k)
        put(wave, at+.72, swash(rng, .94, .5), .27)
        put(wave, at+1.08, knock(rng, HULL, .94, .19), k*.8)
    put(wave, 2.17, rub(rng, .35, 146, .43, .42), .28)
    put(wave, 5.46, knock(rng, CLEAT, .79, .46, .82), .22)
    links(wave, rng, 5.57, [0., .061, .17], .13, .83)
    put(wave, 7.17, swash(rng, 1.78, .6), .36)
    put(wave, 10.85, rub(rng, .68, 93, .47, .48), .39)
    links(wave, rng, 11.74, [0., .147], .1)
    return wave


def propeller(rng):
    t = clock(6.14 + LAP)
    # Unequal firings in pairs reach the deck through two bearers. The
    # three-bladed screw runs at a reduction and stirs a slower wake.
    rev = np.cumsum(28.7 + .56*drift(t, rng, 2.) + .41*drift(t, rng, 7.3)) / RATE
    firing = np.zeros_like(t)
    for offset, load in ((0., 1.), (.44, .74), (.988, .91), (1.544, .84)):
        ix = np.flatnonzero(np.diff(np.floor((rev+offset)*.5)))
        firing[ix] = load * rng.uniform(.78, 1.15, len(ix))
    exhaust = unit(band(firing, 48., 252.))
    block = unit(body(exhaust, HULL, .811, .225))
    wake = .65*air(t, rng, 93, 417) + .42*air(t, rng, 513, 2690) + .18*air(t, rng, 2403, 6450)
    screw = np.cos(2*np.pi*rev*3./2.25)
    wave = .55*exhaust + .68*block + wake*(.63 + .2*screw + .19*drift(t, rng, 4.))
    wave += .34*unit(body(air(t, rng, 32., 1123.), HULL, 1.38, .18))
    for i in (.14, 1.76, 3.51, 4.58):
        put(wave, i, swash(rng, 1.66, .82), rng.uniform(1., 2.4))
    return wave


def cast_off(rng):
    x = np.zeros_like(clock(1.82))
    put(x, .016, knock(rng, OAK, 1.24, .39), .59)
    put(x, .053, knock(rng, CLEAT, .87, .77), .72)
    put(x, .126, rub(rng, .47, 188, -.47, .51), .66)
    links(x, rng, .275, [0., .082, .059, .052, .027], .33, .92)
    put(x, .53, knock(rng, OAK, .92, .22), .71)
    put(x, .542, knock(rng, HULL, .86, .35), .51)
    put(x, .546, swash(rng, 1.26, 1.), .67)
    return x


def dock(rng):
    x = np.zeros_like(clock(2.14))
    put(x, .012, knock(rng, HULL, .83, .23), .98)
    put(x, .025, knock(rng, OAK, .78, .21), .59)
    put(x, .048, swash(rng, 1.66, .83), .71)
    put(x, .09, rub(rng, .74, 81, .63, .23, HULL), .56)
    put(x, .316, knock(rng, HULL, 1.16, .27), .58)
    put(x, .54, knock(rng, CLEAT, .78, .42), .42)
    links(x, rng, .58, [0., .097, .034], .24, .85)
    put(x, .843, rub(rng, .51, 121, -.33, .61), .38)
    put(x, 1.26, knock(rng, OAK, .96, .48), .33)
    return x


def open_lid(rng):
    x = np.zeros_like(clock(1.88))
    put(x, .049, knock(rng, CLEAT, .92, .62), .45)
    put(x, .137, knock(rng, OAK, .97, .73), .76)
    put(x, .184, rub(rng, .62, 106, .86, .36), .53)
    put(x, .741, knock(rng, OAK, .81, .47), .85)
    for i in range(5):
        put(x, .798 + .19*i - .012*i*i, knock(rng, CLEAT, .61+i*.041, .44, .52), .37-.032*i)
    return x


def bench(rng, trade):
    # Same belt-driven work table, very different things in the hands.
    t = clock(13.64 + LAP)
    belt = unit(body(air(t, rng, 101., 950.), OAK, .83, .61))
    x = (.039*belt + .027*air(t, rng, 106., 530.)) * (.75 + .22*drift(t, rng, 1.29))
    for block, at in enumerate((.46, 4.98, 9.82)):
        v = clock((2.82, 3.15, 2.37)[block])
        action = np.zeros_like(v)
        if trade == "sieve":  # Filled tray, short drags through the heap.
            grains = air(v, rng, 450., 3340.) + .41*air(v, rng, 3010., 7880.)
            action += .09 * grains * (.62 + .42*drift(v, rng, 7.) + .24*drift(v, rng, 53.))
            for i in (.16, .68, 1.1, 1.79):
                put(action, i, rub(rng, .43, 52, .46, .12), .36)
                put(action, i+.38, knock(rng, OAK, .98, .23), .55)
        elif trade == "chuck":  # Short ratchet strokes between jaws.
            action += .046*unit(body(air(v, rng, 118., 1583.), CLEAT, .71, .39))
            for i in (.14, 1., 1.74):
                for j in range(7):
                    put(action, i+j*.037+.0022*j*j, knock(rng, CLEAT, .93, .71, .26), .27+.02*j)
                put(action, i+.42, knock(rng, OAK, .91, .74), .55)
        else:  # Paper roller, stiff folding stock and a leather press.
            for i in (.1, 1.21):
                page = clock(.72)
                rasp = air(page, rng, 351., 1736.) + .73*air(page, rng, 2150., 6200.)
                fold = (.61 + .51*drift(page, rng, 22.)) * window(page, .27, .23)
                put(action, i, peak(rasp*fold), .62)
                put(action, i+.54, rub(rng, .34, 75, -.27, .27), .38)
                put(action, i+.77, knock(rng, OAK, .97, .49), .72)
                put(action, i+.83, knock(rng, CLEAT, .81, .32, .44), .32)
        put(x, at, action*window(v, .09, .28), (1., .74, .89)[block])
        put(x, at+len(v)/RATE-.25, knock(rng, OAK, .78, .47), .39)
    return x
