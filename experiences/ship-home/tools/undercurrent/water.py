# SPDX-License-Identifier: GPL-3.0-or-later
"""Undercurrent. Offline pressure, cavities, stone modes and room returns."""
from functools import lru_cache
from zlib import crc32

import numpy as np
from scipy import signal

RATE = 32000
TAU = 2 * np.pi
# Seconds of dry air, first three wall returns (ms), low and upper decay.
SPACES = {
    "lagoon": (18.39, (17, 47, 69), 1.92, .94),
    "rift": (20.61, (11, 19, 91), 2.67, 1.42),
    "vault": (22.73, (26, 73, 117), 3.37, 1.86),
}


def seed(name):
    return crc32(("egregore/undercurrent/v1/" + name).encode()) & 0x7fffffff


def rng_for(name):
    return np.random.default_rng(seed(name))


def clock(length):
    return np.arange(round(length * RATE)) / RATE


def rms(x):
    return np.sqrt(np.mean(x * x))


def smooth(x):
    u = np.clip(x, 0., 1.)
    return u*u*(3.-2.*u)


@lru_cache(maxsize=80)
def filt(lo, hi):
    return signal.butter(2, [lo, hi], "bandpass", output="sos", fs=RATE)


def band(x, lo, hi, wrap=False):
    if wrap:
        lead = RATE // 3
        return signal.sosfilt(filt(lo, hi), np.r_[x[-lead:], x])[lead:]
    return signal.sosfilt(filt(lo, hi), x)


def noise(rng, n, lo, hi):
    x = band(rng.normal(size=n), lo, hi, True)
    return x / rms(x)


def swell(rng, n, spacing):
    """Smooth pressure changes without a periodic volume pulse."""
    count = max(5, round(n / RATE / spacing))
    marks = rng.uniform(.15, 1., count)
    pos = np.arange(n) / n * count
    w = smooth(pos % 1)
    i = pos.astype(int)
    return marks[i] * (1-w) + marks[(i+1) % count] * w


@lru_cache(maxsize=64)
def texture(lo, hi):
    # Excitation table generated from scratch. Never quantise the pitch
    # or density of the air bubbles that ride on this contact.
    return noise(rng_for(f"fine/{lo}/{hi}"), 2*RATE, lo, hi)


def hiss(rng, n, lo, hi):
    source = texture(lo, hi)
    i = rng.integers(0, len(source)-n)
    return source[i:i+n]


def add(x, offset, y):
    i = round(offset * RATE) % len(x)
    count = min(len(x)-i, len(y))
    x[i:i+count] += y[:count]
    if count < len(y):
        x[:len(y)-count] += y[count:]


def brush(x, rng, at, length, amp, lo, hi, attack=.23, edges=0):
    """Uneven edge moving over a surface, pressure up then away."""
    t = clock(length)
    u = t / length
    shape = smooth(u/attack) * (1-smooth((u-attack)/(1-attack)))
    if edges:
        path = edges * (.73*u + .27*u*u) + .04*np.sin(u*19.)
        shape *= .3 + .7*np.sin(TAU*path)**4
    add(x, at, amp * shape * hiss(rng, len(t), lo, hi))


def bubble(x, rng, at, f, amp, size=1.):
    """A cavity shrinks at the surface, with spray ahead of its pressure crest."""
    life = size * rng.uniform(.007, .019) * (810./f)**.45
    t = clock(5.8 * life)
    r = rng.uniform(.045, .29)
    phase = TAU * f * ((1.+r)*t + r*life*np.expm1(-t/life))
    motion = np.sin(phase) + .14*np.sin(1.981*phase + rng.uniform(-1., 1.))
    motion += .42 * hiss(rng, len(t), 610, 4390) * np.exp(-t/life*1.84)
    motion += .18 * hiss(rng, len(t), 134, 681)
    pressure = smooth(t / (.00047 + .086*life)) * np.exp(-t/life)
    add(x, at, amp * motion * pressure * smooth(5.8-t/life))


def beads(x, rng, at, length, count, amp, centre, size=1.):
    for start in rng.uniform(at, at+length, count):
        f = np.clip(centre * np.exp(rng.normal() * .54), 184., 4390.)
        bubble(x, rng, start, f, amp * rng.uniform(.21, 1.), size)


def rock(x, rng, at, f, amp, life, hardness=1.):
    """Oblique blow to a thin lamina. Two low modes beat as it flexes."""
    t = clock(min(4.9*life, 3.6))
    y = np.zeros_like(t)
    for ratio, weight, decay in [(1., 1., 1.), (1.007, .31, .82), (1.62, .24, .25),
                                 (2.048, .43, .64), (2.89, .29, .41), (4.39, .18, .31),
                                 (5.72, .086, .36), (8.92, .056, .26), (12.5, .041, .14)]:
        hz = f * ratio * rng.uniform(.9991, 1.0009)
        if hz > 12300:
            continue
        bend = .28 * ratio * np.exp(-t*63.)
        y += (weight * hardness**min(1.7, ratio-1.) * np.exp(-t/(life*decay))
              * np.sin(TAU * hz * t - bend + rng.uniform(-.47, .47)))
    y *= smooth(t / min(.007, life*.07)) * smooth((t[-1]-t)/(.41*life))
    add(x, at, amp * y)


@lru_cache(maxsize=9)
def walls(space, side=0):
    """Image sources and dark diffusion, with shorter decay above the spray."""
    rng = rng_for(f"returns/{space}/{side}")
    _, delays, low, top = SPACES[space]
    t = clock(low)
    response = np.zeros_like(t)
    for edge, limit, life, gain in [(84, 710, low, .78), (610, 3100, top, .47),
                                     (2290, 8150, top*.55, .22)]:
        r = noise(rng, len(t), edge, limit) * np.exp(-6.91*t/life)
        r *= smooth((t-.017)/.074) * smooth((low-t)/.16)
        response += gain * r / np.linalg.norm(r)
    for ms, gain in zip(delays, (.48, -.35, .24)):
        response[round((ms+rng.uniform(-1.9, 1.9))*RATE/1000)] += gain
    return band(response, 66, 8120)


def scatter(x, space, wet, loop=False, side=0):
    tail = signal.oaconvolve(x, walls(space, side))
    if loop:
        tail[:len(tail)-len(x)] += tail[len(x):]
    return x + wet * tail[:len(x)]


def master(x, db, ceiling, loop):
    if x.ndim == 2:
        x = np.column_stack([band(y, 45, 14700, loop) for y in x.T])
    else:
        x = band(x, 48, 14500, loop)
    if not loop:
        fade = round(.15*RATE)
        x[:128] *= smooth(np.arange(128)/128)
        x[-fade:] *= smooth(np.arange(fade)[::-1]/fade)
    if loop:
        level = rms(x)
    else:
        window = RATE//8
        power = np.cumsum(np.r_[0., x*x])
        level = np.sqrt(np.max(power[window:] - power[:-window])/window)
    x *= 10**(db/20)/level
    # Soft knee on the handful of close transients. Keep the full
    # duration of tails and never raise the floor between footsteps.
    knee = ceiling*.73
    return np.where(abs(x)<knee, x, np.sign(x)*(knee+(ceiling-knee)*np.tanh((abs(x)-knee)/(ceiling-knee))))
