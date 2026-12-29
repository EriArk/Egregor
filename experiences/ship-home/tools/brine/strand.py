# SPDX-License-Identifier: GPL-3.0-or-later
"""Pressure, sheets of water and exposed stones. No source recordings."""
from pathlib import Path
import sys

import numpy as np

# Use the project's clock and elementary filters, no deck or machinery sounds.
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "hawsers"))
from yard import RATE, TAU, air, band, body, clock, drift, ease, peak, put, rms, unit, window

# Seconds between fronts, vent tuning, resonance time, fraction of coarse spray.
# The spacing includes double surges and long rests. The mono source belongs at
# the actual waterline. Off-axis breakers and returning water have separate seats.
BAYS = {
    "orchard": ((3.24, 2.36, 3.93, 1.85, 3.89), 1.00, .90, .35),
    "autumn":  ((2.29, 1.68, 4.52, 3.49, 1.84, 2.59), .91, .74, .64),
    "prism":   ((4.32, 3.19, 1.65, 4.75, 2.64), 1.27, 1.61, .42),
    "fen":     ((4.24, 2.78, 5.29, 3.53), .82, 1.33, .13),
    "reed":    ((2.55, 3.24, 1.75, 2.81, 3.88, 2.53), 1.18, .62, .22),
    "steppe":  ((4.32, 2.17, 2.39, 4.35, 2.55), .94, 1.06, .88),
    "ember":   ((2.27, 1.71, 4.41, 1.42, 2.32, 4.98), .74, 1.78, .77),
}
# (Hz, mobility, decay seconds). Two neighbours help the low vent speak
# through small drivers. Pitch spreads slightly from one pocket to the next.
CLEFT = [(91, .64, .096), (146, .92, .087), (211, .73, .079), (292, .48, .054),
         (357, .34, .042), (507, .25, .035), (760, .16, .023), (1145, .11, .02)]
FLINT = [(382, .49, .026), (687, .93, .021), (1073, 1., .014), (1749, .56, .016),
         (2396, .55, .009), (3943, .22, .009)]


def crest(t, start, summit, end):
    return ease((t-start)/(summit-start)) * ease((end-t)/(end-summit))


def bead(rng, hz, size=1.):
    """A bubble opens, tears as it contracts and leaves a short spray."""
    life = .0089 * (571/hz)**.57 * size
    t = clock(6 * life)
    d = t / life
    r = rng.uniform(.054, .165)
    phase = TAU * hz * t * (1 + r*d/(1+.38*d))
    crack = rng.normal(0, .22, len(t)) * np.exp(-2.7*d)
    tone = np.sin(phase) - .24*np.sin(2.13*phase + .23)
    return (tone + crack) * np.exp(-d) * window(t, min(life*.19, .0014), life)


def foam(rng, seconds, width, colour, density, focus=.29):
    # A rivulet entrains groups of bubbles. Within a group the radius drops
    # as the film thins. The free surface scatters the treble into a mist.
    t = clock(seconds)
    film = np.zeros_like(t)
    for _ in range(density):
        at = rng.triangular(0., focus, 1.)
        hz = rng.uniform(.71, 1.49) * colour * (1 + .72*at)
        strength = rng.uniform(.57, 1.8)
        for j in range(rng.integers(2, 7)):
            f = min(3650., hz*np.exp(rng.uniform(-.29, .66))*(1+.19*j))
            put(film, seconds*at, bead(rng, f), strength)
            at += rng.uniform(.001, .042)*width/seconds
            strength *= .83
    mist = air(t, rng, 836, 4515) * (.32 + .27*drift(t, rng, 44))
    return unit((unit(film) + mist) * window(t, min(.012, seconds*.09), seconds*.16))


def gravel(rng, seconds, scale, density):
    # Grains in a receding wave jam, then fall in little chains.
    t = clock(seconds)
    out = np.zeros_like(t)
    for _ in range(density):
        at = seconds*rng.triangular(.0, .46, .94)
        force = rng.uniform(.48, 1.17)
        key = rng.uniform(.63, 1.61) * scale
        tap = clock(.103)
        strike = rng.standard_normal(len(tap))*np.exp(-tap*781)
        rock = body(strike, FLINT, key, rng.uniform(.49, 1.08))
        fragment = peak(rock*window(tap, .00042, .011))
        for gap in (0., .018, .012):
            at += rng.uniform(.61, 1.54)*gap
            put(out, at, fragment, force)
            force *= .47
    return unit(out * window(t, .013, seconds*.13))


def pressure(rng, seconds, scale, sustain):
    # A column of water closes the aperture, catches air and recoils.
    # The excitation has a shoulder rather than an instantaneous hammer.
    t = clock(seconds)
    u = t / seconds
    depth = .66*air(t, rng, 61, 203) + .47*air(t, rng, 170, 469)
    bow = crest(u, 0., .19, .75) + .56*crest(u, .19, .35, .93)
    gulp = crest(u, .13, .22, .33) + .31*crest(u, .42, .48, .64)
    strike = depth * (.34*bow + gulp) * (1 + .28*drift(t, rng, 18))
    cavity = body(strike, CLEFT, scale, sustain)
    # A small amount of compression brings out the pitch on small speakers.
    return unit((.61*unit(strike) + np.tanh(1.04*unit(cavity))) * window(u, .06, .16))


LAP = .91


def hollow(rng, biome):
    gaps, tune, life, spray = BAYS[biome]
    t = clock(sum(gaps) + LAP)
    floor = air(t, rng, 72, 339) + .42*air(t, rng, 321, 1075)
    edges = air(t, rng, 657, 3125) + .26*air(t, rng, 1972, 5640)
    out = floor * (.092 + .065*drift(t, rng, .74))
    at = LAP - .46
    # Swells in the quiet troughs are much smaller than the first wave.
    for i, gap in enumerate(gaps):
        strength = [1., .64, .83, .52, .94, .72][i] * rng.uniform(.85, 1.14)
        span = .66 + .46*gap
        force = pressure(rng, min(2.48, span), tune*rng.uniform(.96, 1.04), life)
        put(out, at, force, strength*.345)
        if gap > 3.9:
            put(out, at+1.01, pressure(rng, 1.47, tune*1.1, life*.83), .166*strength)
        # Reflections spread a different distance for each wave.
        roll = crest(t, at-.41, at+.22, at+span)
        retreat = crest(t, at+.23, at+.65, at+.51+span)
        out += floor * strength * (.33*roll+.19*retreat)
        out += edges * strength * (.093 + .14*spray) * (.78*retreat+.31*roll)
        fringe = foam(rng, span, .94, 256+tune*113, round(22*span))
        put(out, at+.24, fringe, (.086+.071*spray)*strength)
        at += gap
    # Blend uncorrelated margins at constant power. Keep a quiet head for
    # visits from a cold start. Vorbis granules hold the exact sample count.
    n = round(LAP*RATE)
    theta = np.pi/2 * ease(np.linspace(0., 1., n))
    out[:n] = out[:n]*np.sin(theta) + out[-n:]*np.cos(theta)
    return out[:-n]


def breaker(rng, shape):
    # High breakers fold forward. At the ebb a short lip uncovers shingle.
    # Stems catch the front in narrow strips and flex back in sequence.
    duration, mass, grit, spray = {
        "fold": (3.51, .91, .16, .73), "wrack": (2.83, .61, .39, .42),
        "rush": (3.17, .44, .13, .32), "shelf": (3.85, 1.18, .23, .54),
    }[shape]
    t = clock(duration)
    u = t / duration
    face = crest(u, .0, .24, .65) + .48*crest(u, .25, .425, .88)
    hiss = (air(t, rng, 690, 2120) + .65*air(t, rng, 1940, 6940)) * spray
    hiss *= .76 + .24*drift(t, rng, 25) + .13*drift(t, rng, 87)
    mid = air(t, rng, 178, 838) * (1. + .27*drift(t, rng, 12))
    out = face * (mid*.6 + hiss*.63)
    put(out, .21, pressure(rng, 1.72, .95, mass), mass*.41)
    put(out, .44, foam(rng, duration-.54, .76, 412, 171), .28)
    put(out, duration*.39, gravel(rng, duration*.57, .91, 62), grit*.68)
    out += (mid*.22+hiss*.51)*crest(u, .47, .675, 1.)
    if shape == "rush":
        for _ in range(9):
            v = clock(rng.uniform(.21, .67))
            shiver = air(v, rng, 926, 4280)*drift(v, rng, 53)
            stem = body(shiver, FLINT[:4], .62, .5)
            put(out, rng.uniform(.49, 2.15), (unit(stem)+shiver)*window(v, .07, .21), .154)
    return out
