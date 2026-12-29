# SPDX-License-Identifier: GPL-3.0-or-later
"""Thumb and frets, a flue made of clay, felt on hammered wire, gut and breath."""
import math

import numpy as np

from resonance import RATE, TAU, air, clock, level, pole, smooth, stack, window


def hz(note):
    return 440. * 2.**((note - 69.) / 12.)


def jitter(rng, t, rate):
    pitch = np.linspace(.0, t[-1], max(3, math.ceil(t[-1]*rate)))
    return np.interp(t, pitch, rng.normal(size=len(pitch)))


def fret(rng, note, held, hard=False):
    """Unequal release of the two transverse modes. A finger stops the string."""
    t = clock(held+.156)
    f = hz(note)
    p = rng.uniform(.13, .232) if hard else rng.uniform(.19, .294)
    t60 = rng.uniform(1.21, 1.85) * (1.28 if note < 48 else 1.)
    pull = .000213*(1.-np.exp(-t/.032))
    string = np.zeros_like(t)
    for k in range(1, 14):
        amp = np.sin(math.pi*p*k) * np.sin(math.pi*.426*k) / k**(1.26 if hard else 1.44)
        f0 = f * k * (1.+.000015*k*k)
        damp = np.exp(-t*(1.7+.48*k**1.12)/t60)
        phase = TAU*f0*(t+pull)
        string += amp*damp*(.82*np.sin(phase)+.18*np.sin(phase+TAU*.00091*f0*t))
    # A short, dry nail attack reaches the soundboard just before the string.
    pick = air(rng, t, 710., 5420.)*np.exp(-t/.006)
    string += pick*(.07 if hard else .034)
    wood = stack(string, [(105., 28., .53), (196., 59., .63), (419., 153., .48), (988., 263., .21)])
    y = (string + wood) * window(t, .0023, held, .125)
    return y * (.68 / math.sqrt(max(.07, math.sin(p*math.pi))))


def hammer(rng, note, held):
    """Little box piano. Yarn-covered hammers, soft paired wire and a wooden key."""
    f = hz(note)
    t = clock(held+.46)
    x = np.zeros_like(t)
    for k, a in enumerate([.82, .45, .21, .207, .076, .094, .028, .026, .017], start=1):
        tone = f*k*np.sqrt(1.+.00013*k*k)
        breath = TAU*t*tone
        env = np.exp(-(1.17+.39*k**1.32)*t)
        x += a*env*(.65*np.sin(breath)+.35*np.sin(breath*1.00097+.09*k))
    felt = air(rng, t, 524., 3500.)*np.exp(-t/.013)
    x += .18*felt + .87*pole(felt, 246., 90.)
    x += .35*pole(x, 335., 234.)
    return x * window(t, .0029, held, .424)


def clay(rng, note, held, previous):
    """An alto vessel flute. Fingertip closure settles the lower partials first."""
    f = hz(note)
    t = clock(held+.16)
    joined = previous != 0
    rise = .022 if joined else .049
    breath = window(t, rise, held*.83, held*.17+.139)
    air_column = air(rng, t, 750., 5700.)
    quiver = np.sin(TAU*t*rng.uniform(4.42, 5.29) + .6)*smooth((t-.16)/.39)
    dip = np.clip(previous-note, -2., 2.)*.012 if joined else -.022
    cents = 1.+.0027*quiver+.00116*jitter(rng,t,18.)+dip*np.exp(-t/.024)
    cents -= .006*(1.-breath)
    phase = TAU*f*np.cumsum(cents)/RATE
    y = np.sin(phase) + .23*breath*np.sin(2.*phase+.52)
    y += .075*np.sin(3.*phase-.23) + .042*breath*np.sin(4.*phase)
    y += .27*level(pole(air_column, f*2.06, f*.24), .068)
    y += air_column*(.024+.066*np.exp(-t/.047))
    y *= breath*(.93+.061*quiver+.022*jitter(rng,t,7.))
    tap = air(rng,t,230.,880.)*np.exp(-t/.008)
    return y + .075*tap*smooth(t/.002)


def bow(rng, note, held):
    """Bridge weight, scratch and a gentle scoop at the start of a bow."""
    f = hz(note)
    t = clock(held+.24)
    tilt = np.sin(TAU*rng.uniform(4.24, 5.12)*t+.17)*smooth(t/.4)
    phase = TAU*f*np.cumsum(1.+.004*tilt-.017*np.exp(-t/.057)+.00072*jitter(rng,t,24.))/RATE
    y = np.zeros_like(t)
    for k in range(1, 12):
        bridge = .92-.38*np.cos(k*1.47)
        y += bridge*np.sin(phase*k+.43/k)/k**1.29
    y += .75*pole(y, 514., 175.)
    y += air(rng,t,950.,4810.)*(.013+.076*np.exp(-t/.052))
    return y*window(t,.132,held*.78,held*.22+.216)*(.93+.06*tilt+.037*jitter(rng,t,6.))


def closed(rng, note, held, inflection=.0):
    """Voiced exhale through closed lips. No syllables or recorded voices."""
    t = clock(held+.209)
    f = hz(note)
    sway = .005*np.sin(TAU*4.67*t+.65)*smooth((t-.13)/.34)
    sway += .0019*jitter(rng,t,23.)-.023*np.exp(-t/.026)
    sway += inflection*(smooth(t/held)-.5)
    phase = TAU*f*np.cumsum(1.+sway)/RATE
    source = np.zeros_like(t)
    for k in range(1, 13):
        source += np.sin(k*phase+.4*k**.67)/k**1.42
    y = .31*source+stack(source, [(296., 121., 1.37), (1036., 174., .54), (2280., 318., .30)])
    y += .018*air(rng,t,580.,2300.)
    y *= window(t, .092, held*.73, held*.27+.19)*(.87+.043*jitter(rng,t,5.))
    return y
