# SPDX-License-Identifier: GPL-3.0-or-later
"""Closed pipes, open tile, air through a town and objects under the hand."""
from pathlib import Path
import sys

import numpy as np

sys.path.append(str(Path(__file__).resolve().parents[1] / "hawsers"))
from yard import (LAP, RATE, TAU, air, band, body, clock, drift, ease, peak,
                  put, unit, window)

# Mode, gain, decay. A lopsided pot splits the rim modes into pairs.
CLAY = [(212, .51, .119), (384, .72, .13), (393, .51, .115), (706, .68, .212),
        (721, .39, .17), (1241, .31, .097), (1864, .22, .062), (2885, .147, .042)]
COPPER = [(126, .69, .118), (273, .68, .19), (417, 1., .152), (639, .71, .18),
          (978, .51, .187), (1582, .46, .102), (2189, .29, .12), (3293, .23, .058)]
RAIL = [(86, .89, .193), (153, .84, .12), (239, .65, .083), (365, .36, .159),
        (587, .41, .11), (941, .23, .121), (1327, .26, .061), (2753, .18, .077)]
SLATE = [(149, .48, .058), (256, .63, .047), (323, .66, .043), (564, .29, .035),
         (970, .24, .019), (1338, .26, .021), (2187, .13, .016)]
PIPE = [(68, .61, .063), (132, .49, .073), (201, 1., .122),
        (337, .83, .067), (461, .4, .041), (731, .22, .047)]


def strike(rng, modes, size, force, ring=1.):
    """An elastic face flattens, slides, then lets go of the rim."""
    t = clock(max(m[2] for m in modes) * 5.2 * ring)
    z = t / (.0019/(1.+3.8*force))
    pad = np.exp(-.92*z*z) - .61*np.exp(-.62*(z-1.7)**2)
    scuff = air(t, rng, 190, 930+4870*force) * np.exp(-t*94.)
    shell = body(pad+.146*scuff, modes, size*rng.uniform(.983, 1.017), ring)
    x = .77*peak(shell) + .22*peak(scuff) + .24*pad
    return peak(x*window(t, .0004, .029))


def turbulence(t, rng, low, high, speed):
    n = air(t, rng, low, high)
    return n * (.66 + .24*drift(t, rng, speed) + .17*drift(t, rng, speed*5.9))


def valves(rng, length, speed, slip):
    """Irregular chatter of a leather cup or a graphite shoe."""
    t = clock(length)
    phase = np.cumsum(speed*(1+.21*drift(t, rng, 9.)+.176*drift(t, rng, 59.))) / RATE
    teeth = np.flatnonzero(np.diff(phase.astype(int)))
    force = np.zeros_like(t)
    force[teeth] = rng.uniform(.27, 1., len(teeth))
    force = unit(band(force, 71, 1280))
    scuff = turbulence(t, rng, 88, 2220, 18.)
    x = (force + .55*scuff) * window(t, .18*length, .53*length)
    return peak((.36*x + unit(body(x, slip, .81, .32)))*window(t, .015, .066))


def slug(rng, length, size):
    """Air swallowed by a submerged siphon. The throat narrows under suction."""
    t = clock(length)
    u = t/length
    throat = size * (87 + 168*ease(u*1.28) + 15*drift(t, rng, 8.))
    phase = TAU*np.cumsum(throat)/RATE
    force = .43+.29*drift(t, rng, 28.)+.26*drift(t, rng, 67.)
    pressure = np.sin(phase)*force + .48*turbulence(t, rng, 90, 530, 7.)
    throat = body(pressure*window(u, .25, .23), PIPE, size, .47)
    x = .57*unit(throat) + pressure + .26*turbulence(t, rng, 317, 1617, 13.)
    for _ in range(round(length*71)):
        # A pocket on the lip collapses and is replaced by a smaller one.
        at = rng.triangular(.04, .69, .94)
        v = clock(.072)
        f = rng.uniform(174., 520.) * (1.45-at*.51) * size
        fs = f*(1+.37*ease(v/.038))
        blub = np.sin(TAU*np.cumsum(fs)/RATE) * np.exp(-v*78) * ease(v/.0014)
        put(x, at*length, blub, rng.uniform(.53, 2.2))
    return peak(x*window(u, .31, .24))


def siphon(rng):
    t = clock(10.87 + LAP)
    wind = turbulence(t, rng, 46., 224., .88)
    x = .063*wind + .043*unit(body(wind, PIPE, .84, .46)) + .018*turbulence(t, rng, 330, 1141, 2.)
    for at, length, size in ((.46, 1.18, 1.), (1.73, .71, 1.22), (3.12, 1.47, .79),
                             (5.1, .88, 1.17), (7.07, 1.72, .84), (8.88, 1.1, 1.15)):
        put(x, at, slug(rng, length, size), rng.uniform(.39, .72))
        put(x, at+length*.853, strike(rng, PIPE, .87, .18, .57), rng.uniform(.13, .29))
    return x


def flume(rng):
    t = clock(11.43 + LAP)
    bed = turbulence(t, rng, 127, 657, 2.03)
    thin = turbulence(t, rng, 819, 3344, 14.)
    x = (.103*bed + .062*thin + .023*air(t, rng, 2541, 6730)) * (.87+.27*drift(t, rng, 1.3))
    # Split sheets of water hit the hollow underside of adjacent tiles.
    for k, size in enumerate((.78, 1.04, 1.23)):
        wet = np.zeros_like(x)
        for _ in range(144):
            at = rng.uniform(.0, t[-1])
            f = rng.uniform(501., 1407.)*size
            v = clock(rng.uniform(.017, .042))
            flick = np.sin(TAU*f*v*(1. + 5.6*v))*np.exp(-v*134.)*ease(v/.0007)
            put(wet, at, flick, rng.uniform(.19, .94))
        gutter = unit(body(wet + .17*thin, CLAY, size, .065))
        x += (.37*wet + .049*gutter)*(.54+.41*drift(t, rng, 3.7+k))
    return x


def bypass(rng):
    # The relief line breathes through a double-acting diaphragm. The
    # second stroke is shorter. The valve ticks only as pressure releases.
    t = clock(6.84 + LAP)
    x = .048*air(t, rng, 68, 524)
    for i in range(6):
        at = .08 + i*1.15 + rng.uniform(-.038, .038)
        put(x, at, valves(rng, .62, 58, PIPE), .56)
        put(x, at+.43, strike(rng, COPPER, .66, .39, .36), .34)
        put(x, at+.49, slug(rng, .49, 1.35), .37)
        put(x, at+.83, strike(rng, PIPE, .96, .26, .61), .44)
    return x


def airspace(rng, key):
    """Diffuse local detail rendered mono. The host locates the source."""
    t = clock({"port": 12.19, "garden": 11.54, "dam": 9.58, "drive": 10.4, "mine": 12.71}[key] + LAP)
    modes, size = {"port": (RAIL, .94), "garden": (CLAY, .73), "dam": (PIPE, .86),
                   "drive": (COPPER, .69), "mine": (RAIL, .77)}[key]
    wind = turbulence(t, rng, 77., 657., 1.47)
    x = .071*wind + .059*unit(body(wind, modes, size, .29))
    x += .026*turbulence(t, rng, 1130, 2970, 4.1)
    if key == "garden":
        # Reed screen, unglazed seed dishes and leaves against the pots.
        for at, span in ((.62, 2.3), (3.1, 1.62), (6.2, 2.57), (9.38, 1.3)):
            v = clock(span)
            brush = turbulence(v, rng, 782, 5348, 17.) + .44*air(v, rng, 3960, 8017)
            put(x, at, peak(brush*window(v, .46, .73)), .49)
            for j in range(3):
                put(x, at+.52+j*.181, strike(rng, CLAY, .82+j*.11, .34, .52), .21-.033*j)
    elif key == "mine":
        # Small pieces of shale fall down a deep, empty shaft.
        for at in (.39, 3.86, 8.74):
            for i in range(9):
                point = at + rng.uniform(0., 1.43)
                chips = strike(rng, SLATE, rng.uniform(.82, 2.59), .67, .79)
                put(x, point, chips, .36/(1.+point-at))
            put(x, at+1.44, strike(rng, RAIL, .86, .59), .36)
        echo = band(x, 158, 2124)
        for j in range(1, 6):
            put(x, .132*j, echo, .64**j)
    elif key == "drive":
        # Wind over two loose bearing caps. The gear train itself waits.
        for at in (1.1, 4.19, 7.76):
            put(x, at, valves(rng, .86, 81., COPPER), .27)
            put(x, at+.69, strike(rng, COPPER, 1.06, .37, 1.3), .27)
            put(x, at+.84, strike(rng, COPPER, .74, .31, 1.43), .23)
    elif key == "port":
        # Distant hand trucks and a slatted freight door. Leave the quay
        # and moored hulls to the existing landing.
        for at in (.83, 5.46, 8.74):
            put(x, at, valves(rng, 1.44, 34., RAIL), .37)
            for j in range(6):
                put(x, at+.21+j*.128, strike(rng, SLATE, .81, .42, 1.26), .26)
            put(x, at+1.33, strike(rng, RAIL, 1., .25), .41)
    else:
        # Ducts catch the wind at two depths. The trapped air flexes a gate.
        for size in (.72, 1.19):
            voice = body(turbulence(t, rng, 56, 679, 2.), PIPE, size, 1.27)
            x += .081*unit(voice)*(.5+.5*drift(t, rng, 1.54))
        for at in (.79, 2.8, 6.07, 8.29):
            put(x, at, strike(rng, RAIL, .71, .22), .44)
            put(x, at+.071, strike(rng, COPPER, .69, .48), .28)
    return x


def machine(rng, key):
    """One moving surface per job. Playback speed follows live effort."""
    t = clock({"axles": 3.88, "wheel": 4.25, "rings": 5.61, "guides": 4.14}[key]+LAP)
    shell = COPPER if key in ("wheel", "rings") else RAIL
    force = turbulence(t, rng, 58., 637., 2.43)
    x = .069*force + .078*unit(body(force, shell, .88, .4))
    x += .029*turbulence(t, rng, 637., 2537., 11.9)
    if key == "rings":
        # Concentric trains pass one another. A two-row track and a felt
        # return pawl give two different attack shapes as the drive turns.
        for pitch, period, offset in ((.67, .321, .053), (1.03, .209, .114)):
            for at in np.arange(offset, t[-1], period):
                put(x, at, strike(rng, COPPER, pitch, .59, .44), rng.uniform(.16, .31))
                put(x, at+.038, strike(rng, SLATE, pitch, .37, 1.31), .21)
        put(x, .57, valves(rng, 1.37, 94, COPPER), .36)
        put(x, 3.09, valves(rng, 1.97, 73, COPPER), .46)
    elif key == "guides":
        # Vertical cage. Clamping shoes, wire buzz and staggered joins.
        for i in range(6):
            at = i*.691
            put(x, at, valves(rng, .69, 103, RAIL), .48)
            put(x, at+.26, strike(rng, RAIL, .71, .74, .62), .46)
            put(x, at+.39, strike(rng, RAIL, .97, .41, .44), .31)
        x += .048*unit(body(air(t, rng, 163, 941), COPPER, 1.13, .71))
    elif key == "axles":
        for at in (.12, .84, 1.73, 2.38, 3.13, 3.79):
            for j in range(2):
                put(x, at+.163*j, strike(rng, RAIL, .86, .39, .46), .52-.13*j)
                put(x, at+.041+.163*j, strike(rng, SLATE, 1.24, .67), .29)
        put(x, 1.47, valves(rng, .84, 72, RAIL), .47)
    else:
        for at in (.04, 1.1, 2.22, 3.35):
            put(x, at, valves(rng, 1.22, 61, PIPE), .48)
            put(x, at+.83, strike(rng, COPPER, .83, .4, .68), .41)
            for k in range(4):
                put(x, at+.16+k*.182, strike(rng, SLATE, .86, .27, .8), .31)
    return x


def hand(rng, key):
    """Short physical evidence handling. No spoken or electronic feedback."""
    x = np.zeros_like(clock(1.32 if key != "stop" else .89))
    if key in ("port", "garden"):
        # Lift a leaf from a ledger beside a metal seal or a tile gauge.
        t = clock(.54)
        fold = turbulence(t, rng, 433, 2659, 28.) + .55*air(t, rng, 2050, 5817)
        put(x, .012, peak(fold*window(t, .119, .32)), .63)
        put(x, .141, strike(rng, SLATE, .84, .31), .54)
        if key == "port":
            put(x, .38, strike(rng, RAIL, 1.32, .68, .51), .77)
            put(x, .492, strike(rng, COPPER, .81, .43, .57), .58)
        else:
            put(x, .296, strike(rng, CLAY, 1.06, .37, .82), .67)
            put(x, .479, strike(rng, CLAY, .86, .31, .57), .39)
    elif key == "dam":
        # Feel a rod jump in its ceramic seat, then the pressure answers.
        put(x, .021, strike(rng, CLAY, .73, .46, .73), .92)
        put(x, .109, strike(rng, COPPER, .63, .46, .87), .57)
        put(x, .154, slug(rng, .87, 1.01), .52)
    elif key == "drive":
        put(x, .017, strike(rng, COPPER, 1.07, .65), .71)
        put(x, .062, valves(rng, .42, 57, COPPER), .51)
        put(x, .274, strike(rng, COPPER, .83, .41), .56)
        put(x, .339, strike(rng, SLATE, 1.03, .47), .47)
    elif key == "mine":
        put(x, .017, strike(rng, RAIL, .91, .54), .87)
        put(x, .05, valves(rng, .45, 39, RAIL), .63)
        put(x, .257, strike(rng, RAIL, 1.11, .41), .44)
        put(x, .435, band(x[:round(.77*RATE)], 143, 1681), .26)
    elif key == "stop":
        put(x, .008, strike(rng, RAIL, .78, .23, .73), .86)
        put(x, .081, strike(rng, SLATE, .86, .56), .53)
        put(x, .121, strike(rng, COPPER, .81, .35, .59), .41)
    else:
        raise ValueError(key)
    return x
