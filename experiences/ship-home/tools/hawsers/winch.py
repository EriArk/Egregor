# SPDX-License-Identifier: GPL-3.0-or-later
"""The reduction box, wire rope, turntable and loose cargo."""
import numpy as np

from yard import (CLEAT, HULL, LAP, OAK, RATE, air, band, body, clock, drift,
                  ease, knock, links, put, rub, unit)

CASE = [(92, .88, .062), (139, .8, .075), (274, .48, .055), (331, .65, .024),
        (481, .36, .043), (677, .32, .018), (1175, .11, .016)]


def reduction(rng):
    t = clock(4.82 + LAP)
    # Teeth against a worn pinion. Eccentricity and two weak teeth recur
    # on different shafts. Their mesh has a gritty floor under load.
    shaft = np.cumsum(15.7 + .42*drift(t, rng, 1.31) + .12*drift(t, rng, 9.)) / RATE
    strikes = np.flatnonzero(np.diff(np.floor(shaft * 17)))
    tooth = np.arange(len(strikes))
    mesh = np.zeros_like(t)
    mesh[strikes] = (rng.uniform(.34, 1., len(tooth)) + .875*(tooth % 17 == 5)
                     + .47*(tooth % 43 == 10)) * (1. + .26*np.cos(shaft[strikes]*np.pi))
    casing = unit(body(band(mesh, 43, 921), CASE))
    bearings = air(t, rng, 84., 447.) + .41*air(t, rng, 551., 3017.)
    iron = unit(body(bearings, CASE, .916, .48))
    wave = .49*casing + .76*iron + .42*bearings
    # Quiet shaft wobble under the machinery, audible on small speakers.
    return wave * (.91 + .084*np.cos(2.*np.pi*shaft) + .056*drift(t, rng, 7.))


def hoist(rng):
    t = clock(3.78 + LAP)
    x = .041*air(t, rng, 282, 1759) + .017*air(t, rng, 1027, 3871)
    # A cable starting under its own weight, rubbing the drum and tightening.
    for at, length, start, amount in ((.03, .84, 72, .58), (.66, .47, 117, .41),
                                      (1.32, 1.18, 97, .56), (2.65, .97, 86, .48)):
        put(x, at, rub(rng, length, start, .83, .64), amount)
    for at in np.arange(.22, 3.79, .273):
        put(x, at+rng.uniform(-.012, .012), knock(rng, CLEAT, .72, .41, .53), rng.uniform(.13, .28))
    return x


def traverse(rng):
    t = clock(4.07 + LAP)
    x = .047*air(t, rng, 138, 896) + .02*air(t, rng, 992, 3928)
    # The turntable track carries two rows of rollers. One wheel has a
    # flat. The figure is uneven, with a low groan at the loaded bearing.
    for i in range(35):
        when = .09 + i*.12 + rng.uniform(-.009, .009)
        put(x, when, knock(rng, CASE, .86, .51, .7), .21 + .19*(i % 5 == 0))
        put(x, when+.049, knock(rng, CLEAT, .66, .66, .38), rng.uniform(.08, .21))
    put(x, .39, rub(rng, 1.29, 67, -.22, .21, HULL), .44)
    put(x, 2.1, rub(rng, 1.08, 91, -.27, .17, HULL), .33)
    return x


def lower(rng):
    t = clock(3.23 + LAP)
    x = .029*air(t, rng, 208, 1488) + .019*air(t, rng, 1412, 4167)
    for at in (.23, 1.18, 2.09, 2.89):
        put(x, at-.19, rub(rng, .63, 171, -.48, .49), .43)
        links(x, rng, at, [0., .095, .106, .118, .124], .23, .73)
        put(x, at+.41, knock(rng, CASE, .78, .21, .69), .35)
    return x


def clutch(rng):
    x = np.zeros_like(clock(.89))
    put(x, .014, knock(rng, OAK, 1.1, .65), .71)
    put(x, .034, knock(rng, CLEAT, .97, .8), .58)
    links(x, rng, .09, [0., .069, .046, .038], .38)
    put(x, .164, rub(rng, .57, 62, 1.1, .54), .52)
    put(x, .286, knock(rng, CASE, .94, .37), .69)
    return x


def taut(rng):
    x = np.zeros_like(clock(1.02))
    put(x, .008, knock(rng, CLEAT, .72, .75), .66)
    put(x, .024, knock(rng, HULL, 1.14, .4), .62)
    # Brief rebound of the sling through the loaded block. The bending
    # stiffness of the cable spreads the upper modes apart.
    t = clock(.8)
    bend = np.cumsum(89. - 23.*np.exp(-t*34.) + 4.*np.exp(-t*9.)) / RATE
    for i, gain in enumerate([.47, 1., .63, .41, .43, .21, .137, .081], 1):
        phase = bend * i * np.sqrt(1.+.0019*i*i)
        x[:len(t)] += .117*gain*np.sin(2*np.pi*phase)*np.exp(-t*(6.+i*.51))*ease(t/.01)
    links(x, rng, .105, [0., .03, .049], .26, .91)
    put(x, .083, rub(rng, .51, 104, .18, .56), .4)
    return x


def pin(rng):
    x = np.zeros_like(clock(.83))
    put(x, .01, knock(rng, CASE, .81, .39), .9)
    put(x, .053, rub(rng, .25, 81, -.32, .57, CLEAT), .37)
    put(x, .139, knock(rng, CLEAT, 1.02, .81), .76)
    put(x, .167, knock(rng, CASE, 1.17, .42), .59)
    put(x, .244, knock(rng, CLEAT, .87, .53, .69), .29)
    return x


def skid(rng):
    x = np.zeros_like(clock(1.24))
    # One runner touches before the other. Loose contents then settle on
    # the floor of the crate. The metal ring arrives after both feet.
    put(x, .013, knock(rng, OAK, .68, .29, 1.49), 1.)
    put(x, .021, knock(rng, HULL, .91, .14, .72), .68)
    put(x, .067, knock(rng, OAK, .927, .52, 1.26), .84)
    put(x, .121, rub(rng, .31, 67, -.36, .22), .58)
    for i in range(13):
        at = .079 + .42*rng.random()**1.8
        put(x, at, knock(rng, OAK, rng.uniform(1.14, 1.56), .31, .53), .27-.35*at)
    links(x, rng, .24, [0., .055, .107], .21)
    put(x, .449, knock(rng, OAK, 1.12, .19), .29)
    return x


def release(rng):
    x = np.zeros_like(clock(1.14))
    put(x, .015, knock(rng, CLEAT, 1.074, .65), .65)
    put(x, .033, knock(rng, CASE, 1.16, .26), .54)
    links(x, rng, .045, [0., .04, .054, .071, .11, .163], .36, 1.14)
    put(x, .129, rub(rng, .35, 123, -.38, .31), .39)
    put(x, .47, knock(rng, CASE, .88, .42), .73)
    put(x, .53, knock(rng, CLEAT, .71, .41, .76), .39)
    return x
