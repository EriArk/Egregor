# SPDX-License-Identifier: GPL-3.0-or-later
"""Rubber, point contacts, breakage and trapped air for one planted foot."""
from pathlib import Path
import sys

import numpy as np

# Reuse the project's filter mathematics. No rendered sound is read.
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "hawsers"))
from yard import RATE, TAU, air, band, body, clock, drift, ease, put, unit, window

# Mode frequency in Hz, relative acceleration, amplitude decay time in s.
TREAD = [(138, .54, .014), (207, .92, .012), (319, .67, .009),
         (548, .39, .007), (986, .24, .004)]
LUGS = [(368, .63, .006), (556, 1., .007), (937, .58, .005), (1532, .29, .004)]


def take(rng, index):
    """Contact times in seconds and fractions of load. A landing takes two feet."""
    at = rng.uniform(.003, .007)
    if index < 6:
        # The toe patch first rolls inward, then clears the pressure ridge.
        roll = (.066, .087, .055, .073, .062, .081)[index] + rng.uniform(-.006, .007)
        return [(at, 1.), (at+roll, rng.uniform(.43, .76))]
    if index < 9:
        # Tiptoe, then bring the heel down on a much larger contact patch.
        return [(at, .79), (at+rng.uniform(.091, .126), rng.uniform(.63, .94))]
    spread = (.021, .038, .029)[index-9] + rng.uniform(-.003, .003)
    return [(at, .89), (at+spread, 1.), (at+spread+rng.uniform(.057, .083), .50)]


def pulse(x, rng, at, length, amount, low, high, attack=.1):
    """Buried, uneven friction. Duration, not pitch, follows the travel."""
    t = clock(length)
    slow = .87 + .31*drift(t, rng, 33.) + .23*drift(t, rng, 127.)
    gate = window(t/length, attack, 1.-attack)**1.75
    put(x, at, air(t, rng, low, high) * slow * gate, amount)


def chips(x, rng, at, span, count, size, life, gain, splinter=False):
    """Many short cracks. Higher, weaker fragments die sooner."""
    for _ in range(count):
        delay = rng.random()**1.58
        f = size * np.exp(rng.uniform(-.62, .69)) * (1 + .28*delay)
        tau = life*(size/f)**.63*rng.uniform(.65, 1.34)
        t = clock(5.*tau)
        v = TAU*f*t
        trace = np.sin(v) + .54*np.sin(v * rng.uniform(1.37, 1.96))
        if splinter:
            trace += .79*rng.standard_normal(len(t))
        wave = ease(t/.00037)*np.exp(-t/tau)*trace
        a = gain*rng.uniform(.39, 1.)*(1. - delay*.57)
        put(x, at+span*delay, wave, a)
        if not splinter and rng.random() < .21:
            put(x, at+span*delay+rng.uniform(.009, .042), wave, a*.36)


def cavities(x, rng, at, span, count, size, gain):
    """Air trapped under the tread, then progressively smaller pinched jets."""
    for _ in range(count):
        q = rng.beta(1.36, 2.5)
        f = size * np.exp(rng.uniform(-.77, .86)) * (1. + 1.51*q)
        tau = .0107 * (391/f)**.63 * rng.uniform(.73, 1.33)
        t = clock(5.6*tau)
        phase = TAU*f*t*(1. + rng.uniform(.028, .121)*t/tau)
        bubble = np.sin(phase)*ease(t/.00093)*np.exp(-t/tau)
        put(x, at+q*span, bubble, gain*rng.uniform(.4, 1.26)*(1.-.38*q))


class Foot:
    def __init__(self, rng, index, ms):
        self.rng = rng
        self.index = index
        self.soft = 6 <= index < 9
        self.land = index >= 9
        self.hits = take(rng, index)
        self.toe = self.hits[-1][0]
        self.t = clock(ms*.001)
        self.x = self.empty()
        self.pressure = self.empty()
        self.edge = self.empty()
        self.scale = rng.uniform(.93, 1.08)
        # Contact pressure widens on a soft placement, the planted heel
        # rings briefly and several lugs bear down at different times.
        for i, (at, load) in enumerate(self.hits):
            width = rng.uniform(.00125, .00236) * (1.46 if self.soft else 1.)
            t = clock(.048)
            u = t/width
            piston = u*np.exp(-u*u*.88) - .121*np.exp(-.32*(u-2.13)**2)
            grit = air(t, rng, 140, 1950 if self.soft else 3310)
            impulse = piston + .064*grit*ease(t/.0006)*np.exp(-t/.0062)
            put(self.pressure, at, impulse, load)
            for _ in range(4):
                lag = rng.uniform(0., .009 + .008*i)
                put(self.edge, at+lag, impulse, load*rng.uniform(.19, .49))
        self.edge += self.pressure*.66

    def empty(self):
        return np.zeros_like(self.t)

    def add(self, x, weight):
        self.x += weight*unit(x)

    def pad(self, firmness, weight):
        """The same pilot wears these boots throughout. Different ground gives way."""
        size = self.scale*(.79 + .26*firmness) * (.89 if self.land else 1.)
        sole = body(self.pressure, TREAD, size, 1. + .23*self.land)
        contact = self.empty()
        for at, power in self.hits:
            pulse(contact, self.rng, at, .078, power, 131, 410 + 206*firmness, .08)
            pulse(contact, self.rng, at, .042, .49*power, 340, 813+792*firmness)
        self.add(unit(sole)*.63 + unit(contact), weight)
        self.add(body(self.edge, LUGS, self.scale, .72), (.14+.15*firmness)*weight)
        if self.land:
            # The legs flex a little after the second sole takes the load.
            load = self.empty()
            at = self.hits[1][0]
            pulse(load, self.rng, at, .164, 1., 73, 197, .19)
            pulse(load, self.rng, at+.009, .149, .52, 136, 362, .24)
            self.add(load, .63*weight)

    def scatter(self, returns):
        # Keep a direct arrival and very short local reflections. Engineering
        # supplies its own diffuse reverb to the lower-deck sound in Godot.
        direct = band(self.x, 99, 5060)
        for at, level in returns:
            put(self.x, at*self.scale, direct, level)
