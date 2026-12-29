# SPDX-License-Identifier: GPL-3.0-or-later
"""Small contact, friction and water models. All sources start here."""
import numpy as np
from scipy import signal

RATE = 32000
TAU = 2 * np.pi
LAP = .36

# Frequency in Hz, relative mobility and 1/e decay time in seconds.
# The same knock reaches the ear through both the tool and its support.
HULL = [(74, .67, .17), (117, 1., .26), (186, .74, .19), (287, .48, .17),
        (328, .29, .15), (496, .32, .11), (744, .16, .08), (1233, .08, .06)]
OAK = [(106, .95, .082), (163, 1., .063), (251, .86, .054), (438, .59, .036),
       (683, .38, .021), (1035, .23, .018), (1781, .19, .014)]
CLEAT = [(193, .58, .106), (346, .75, .116), (609, .89, .083), (940, .49, .14),
         (1221, .57, .09), (1866, .31, .068), (2951, .13, .034), (4232, .09, .027)]
LINK = [(485, .7, .038), (836, .56, .048), (1426, 1., .051), (1890, .71, .05),
        (2567, .47, .071), (3773, .45, .025), (5037, .19, .022)]


def clock(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def rms(x):
    return np.sqrt(np.mean(x * x))


def unit(x):
    return x / max(1.e-10, rms(x))


def peak(x):
    return x / max(1.e-10, np.max(np.abs(x)))


def ease(x):
    u = np.clip(x, 0., 1.)
    return u * u * (3 - 2 * u)


def window(t, attack=.05, release=.15):
    return ease(t / attack) * ease((t[-1] - t) / release)


def put(x, when, y, scale=1.):
    start = round(when * RATE)
    end = min(start + len(y), len(x))
    if end > max(0, start):
        x[max(0, start):end] += y[max(0, -start):end-start] * scale


def band(x, low, high):
    return signal.sosfilt(signal.butter(2, [low, high], btype="bandpass", fs=RATE, output="sos"), x)


def air(t, rng, low, high):
    return unit(band(rng.normal(size=len(t)), low, high))


def drift(t, rng, hz):
    # Low-rate non-periodic wander with no step at the knots.
    x = t * hz
    i = x.astype(int)
    v = rng.uniform(-1., 1., i[-1] + 2)
    return v[i] + ease(x - i) * (v[i + 1] - v[i])


def body(x, modes, scale=1., sustain=1.):
    """Drive the damped modes of a surface with the actual contact pressure."""
    out = np.zeros_like(x)
    for f, weight, decay in modes:
        pole = np.exp(-1 / (RATE * decay * sustain))
        angle = TAU * f * scale / RATE
        out += signal.lfilter([np.sin(angle) * weight],
                             [1., -2 * pole * np.cos(angle), pole * pole], x)
    return out


def knock(rng, modes, scale=1., hard=.6, sustain=1.):
    # Compression, rebound, then a scratch. The hammer face limits the
    # bandwidth. The unpitched contact is heard through the surface too.
    t = clock(min(1.75, 5.8 * max(m[2] for m in modes) * sustain))
    u = t / (.0025 / (1. + 6.5 * hard))
    hammer = np.exp(-u*u*1.2) - .52 * np.exp(-.56 * (u-1.9)**2)
    scratch = air(t, rng, 230, 950 + 6130 * hard) * np.exp(-t / (.006 + .015 * (1.-hard)))
    impact = hammer + .18 * scratch
    shell = body(impact, modes, scale * rng.uniform(.978, 1.022), sustain)
    wave = .78 * peak(shell) + .30 * peak(scratch) + .21 * peak(impact)
    return peak(wave * window(t, .00042, .029))


def links(x, rng, at, gaps, amount=1., size=1.):
    # Alternating links hit flat / edge on. A smaller impact follows after
    # each bounce. The loose end seldom comes down at the same interval.
    for i, gap in enumerate(gaps):
        at += gap
        w = size * (1. if i % 2 else .86) * rng.uniform(.96, 1.05)
        gain = amount * rng.uniform(.68, 1.) * (.79 if i % 2 else 1.)
        put(x, at, knock(rng, LINK, w, .87), gain)
        put(x, at+rng.uniform(.009, .026), knock(rng, LINK, w*1.2, .59, .52), gain*.29)


def rub(rng, seconds, pitch, bend, pressure, surface=OAK):
    """Rope over a cheek or fender against plate. Pressure closes the slips."""
    t = clock(seconds)
    u = t / seconds
    freq = pitch * (1 + bend*u + .23*drift(t, rng, 13.) + .081*drift(t, rng, 47.))
    slip = np.cumsum(freq) / RATE
    contact = np.flatnonzero(np.diff(slip.astype(int)))
    hits = np.zeros(len(t))
    hits[contact] = rng.uniform(.27, 1., len(contact))
    rough = air(t, rng, 241, 1500 + pressure*2320)
    clutch = (.63 + .37*drift(t, rng, 24.)) * window(t, .16*seconds, .38*seconds)
    slips = unit(band(hits, 99., 615 + pressure*1670))
    force = clutch * (slips + (.41 - pressure * .24)*rough)
    creak = body(force, surface, 1.12, .32)
    fibre = body(force, CLEAT, .77, .14)
    return peak((unit(creak) + .46*unit(fibre) + .43*force) * window(t, .008, .03))


def swash(rng, seconds, strength):
    """A small wave arriving in two pieces under the lip of a float."""
    t = clock(seconds)
    u = t / seconds
    under = air(t, rng, 54, 261)
    lip = air(t, rng, 289, 940) + .55*air(t, rng, 1206, 4266)
    fizz = .52 + .32*drift(t, rng, 17.) + .16*drift(t, rng, 63.)
    wave = under * window(u, .13, .82) + lip*fizz*window(u, .24, .72)
    # Trapped air rises, pinches off, then breaks in progressively smaller
    # cavities. Individually short resonances merge into a wet fracture.
    for _ in range(round(seconds * (45 + 62*strength))):
        at = rng.triangular(0., .26, .95)
        f = 206 * (1. + .78*at) * np.exp(rng.uniform(0., 2.21))
        life = .012 * (482 / f)**.57
        v = clock(life * 6.)
        pop = np.sin(TAU*f*v*(1 + .072*v/life)) * np.exp(-v/life)
        put(wave, at*seconds, pop * ease(v/.001), rng.uniform(.6, 2.3) * (1.23-at))
    return peak(wave * window(u, .05, .12))


def finish(x, loop, target):
    # Close reflections from a raised deck and a lighter's coaming.
    slap = band(x, 114., 3170.)
    for lag, level in ((.0067, .107), (.0131, -.083), (.0213, .056), (.041, .041), (.064, -.026)):
        put(x, lag, slap, level)
    x = band(x, 39., 9075.)
    x *= min(10**(target / 20) / rms(x), .82 / np.max(np.abs(x)))
    x = .81 * np.tanh(x / .81)
    if loop:
        # Overlap two uncorrelated margins. Cut inside a quiet trough with
        # low sample and slope, away from the contact transient.
        n = round(LAP * RATE)
        pan = .5*np.pi*ease(np.linspace(0., 1., n))
        x[:n] = x[:n]*np.sin(pan) + x[-n:]*np.cos(pan)
        x = x[:-n]
        energy = signal.lfilter(np.ones(140) / 140, [1.], x*x)
        candidates = np.arange(256, len(x)-256)
        seam = np.argmin(energy[candidates+70] + x[candidates]**2 + np.diff(x)[candidates]**2)
        x = np.roll(x, -candidates[seam])
    else:
        x *= window(np.arange(len(x))/RATE, .003, .054)
    return x
