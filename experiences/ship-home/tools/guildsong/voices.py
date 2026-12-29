# SPDX-License-Identifier: GPL-3.0-or-later
"""Original played instruments for the three desks, generated at concert pitch."""
import math
import numpy as np

from loft import RATE, air, clock, level, pole, sine, smooth, stack, window


def hz(note):
    return 440.*2.**((note-69)/12.)


def wander(rng, t, rate):
    n = max(3, math.ceil(rate*t[-1]))
    return np.interp(t, np.linspace(0., t[-1], n), rng.normal(size=n))


def gut(rng, note, length, lift):
    """A long fingerboard. Thumb attack, then an audible octave and fifth."""
    t = clock(length+.38)
    f = hz(note)
    phi = f*(t+.0019*(1.-np.exp(-t/.073)))
    if lift:
        phi += .019*sine(4.3*t)*smooth((t-.3)/.29)
    pluck = rng.uniform(.182, .261)
    y = np.zeros_like(t)
    for i in range(1, 13):
        shape = math.sin(math.pi*pluck*i)*math.sin(math.pi*.427*i)
        a = shape/i**.96 + (.223 if i == 2 else .116 if i == 3 else 0.)
        stiffness = 1.+.000044*i*i
        y += a*sine(phi*i*stiffness+.23)*np.exp(-t*(.82+.37*i))
    hull = stack(y, [(78., 33., .34), (141., 69., .61), (359., 120., .54)])
    drag = air(rng,t,423.,3150.)*np.exp(-t/.019)*.074
    return (y+hull+drag)*window(t, .008, length, .369)


def wire(rng, note, length, hammer=False, small=False):
    """Leather hammers on paired courses, or a flat pick across a parlour guitar."""
    f = hz(note)
    t = clock(length+(.44 if hammer else .28))
    y = np.zeros_like(t)
    pick = rng.uniform(.129,.218)
    for i in range(1, 11):
        stiff = .000146 if hammer else .000061
        p = f*i*t*(1.+stiff*i*i)
        a = math.sin(math.pi*i*pick)*math.sin(math.pi*i*.463)/i**(1.52 if small else 1.22)
        note_wave = sine(p+.12)
        if hammer:
            note_wave += .59*sine(1.00193*p-.098)
        y += a*note_wave*np.exp(-t*((.67 if hammer else 1.04)+i*(.46 if hammer else .64)))
    y += .47*pole(y, 415., 123.)+.38*pole(y, 262., 86.)
    tap = air(rng,t,456., 4900.)*np.exp(-t/(.012 if hammer else .0042))
    return (y+tap*.053)*window(t, .007 if hammer else .0028, length, t[-1]-length)


def accordion(rng, note, length):
    """Two reed banks with the wind pressure shared between them."""
    f = hz(note)
    t = clock(length+.157)
    a = window(t, .061, length*.72, length*.28+.152)
    phi = f*np.cumsum(.996+.004*a+.00074*wander(rng,t,7.))/RATE
    y = np.zeros_like(t)
    for i, w in enumerate([1.,.56,.23,.17,.078,.057,.028,.021], 1):
        y += w*(sine(phi*i)+.43*sine(phi*i*1.0038+.21*i))*a**(.11*i)
    y += .51*pole(y, 822., 241.) + .035*air(rng,t,573.,2450.)
    return y*a*(.66+.053*wander(rng,t,4.))


def bowed(rng, note, length, previous):
    """A small fiddle with an open sympathetic course. Bow changes breathe."""
    f = hz(note)
    held = length*(.944 if previous else .86)
    t = clock(held+.269)
    a = window(t, .034 if previous else .083, held*.73, held*.27+.261)
    drift = np.clip(previous-note, -3, 3)*.016 if previous else -.024
    vibrato = sine(rng.uniform(4.6,5.43)*t+.36)*.0041*smooth((t-.106)/.25)
    phi = f*np.cumsum(1.+drift*np.exp(-t/.038)+vibrato+.00071*wander(rng,t,9.))/RATE
    y = np.zeros_like(t)
    for i in range(1, 13):
        gain = (.89+.18*math.cos(i*1.18))/i**1.16
        y += gain*sine(i*phi+.041*i)*(.44+.56*a**(.16*i))
    y += stack(y, [(307.,111.,.42),(548.,207.,.63),(1299.,415.,.46),(2380.,617.,.33)])
    hair = air(rng,t,695.,4080.)*(.016+.054*np.exp(-t/.048))
    return (y+hair+.114*sine(t*f*.9991))*a*(.91+.06*wander(rng,t,3.8))


def mouth(rng, note, length, previous, vowel):
    """Vessel flute or wordless open and closed vowels. No speech data."""
    f = hz(note)
    held = length*(.96 if previous else .853)
    t = clock(held+(.39 if vowel else .234))
    a = window(t, .056 if previous else .103, held*.69, t[-1]-held*.69)
    bend = np.clip(previous-note,-3,3)*.013 if previous else -.031
    vibrato = .0036*sine(rng.uniform(4.36,5.32)*t+.103)*smooth((t-.134)/.207)
    delta = bend*np.exp(-t/.041)+.00103*wander(rng,t,11.)+vibrato
    phi = f*np.cumsum(1.+delta)/RATE
    if vowel:
        # Lip rounding closes the final consonant-free note of the phrase.
        shade = smooth(t/.24)*(1.-smooth((t-held*.69)/.23))
        y = np.zeros_like(t)
        for k in range(1, 13):
            p = k*f
            form_a = .84*math.exp(-((p-710.)/163.)**2)+.32*math.exp(-((p-1185.)/244.)**2)
            form_o = .61*math.exp(-((p-415.)/170.)**2)+.19*math.exp(-((p-840.)/213.)**2)
            amp = (.82 if k==1 else .19/k)+((1.-shade)*form_o+shade*form_a)/k**.77
            y += amp*sine(phi*k+.093*k)
        y += .022*air(rng,t,476.,3520.)
    else:
        y = sine(phi)+.187*sine(2.*phi+.17)*a+.089*sine(3.*phi+.41)
        edge = air(rng,t,436.,4680.)
        y += .074*level(pole(edge,2.31*f,238.))+.016*edge
        y += .091*sine(2.012*phi)*np.exp(-t/.053)
    return y*a*(.89+.052*wander(rng,t,4.1))


def skin(rng, light):
    t = clock(.34)
    f = 158. if light else 104.
    tone = sine(f*(t+.008*(1.-np.exp(-t/.022))))*np.exp(-t/.073)
    tone += .34*sine(f*t*1.537)*np.exp(-t/.052)
    tone += air(rng,t,93.,2174.)*.25*np.exp(-t/.029)
    return tone*window(t,.003,.28,.054)
