# SPDX-License-Identifier: GPL-3.0-or-later
"""Small acoustic workbench. All distances in metres and times in seconds."""
import math
import zlib

import numpy as np
from scipy import signal

RATE = 32000
TAU = math.tau


def rng_for(part):
    return np.random.default_rng(zlib.crc32(("Skyharbour / "+part).encode("ascii")))


def seconds(duration):
    return np.arange(round(duration * RATE)) / RATE


def sine(cycles):
    return np.sin(TAU*cycles)


def ease(x):
    return .5 - .5*np.cos(np.clip(x, 0., 1.)*math.pi)


def envelope(t, begin, end, tail):
    return ease(t/begin) * (1. - ease((t-end)/tail))


def rms(x):
    return np.sqrt(np.mean(x*x)+1.e-18)


def unit(x):
    return x/max(.000001, rms(x))


def band(x, lo, hi):
    sos = signal.butter(2, [lo, hi], "bandpass", fs=RATE, output="sos")
    return signal.sosfilt(sos, x)


def air(rng, t, lo, hi):
    return unit(band(rng.standard_normal(len(t)), lo, hi))


def form(x, hz, width):
    b, a = signal.iirpeak(hz, hz/width, fs=RATE)
    return signal.lfilter(b, a, x)


def body(x, modes):
    return sum(a*form(x, f, w) for f, w, a in modes)


def lay(buf, at, part, level=1.):
    """Circular mix on a fixed clock, including quiet overhanging strings."""
    start = round(at*RATE) % len(buf)
    end = min(len(buf)-start, len(part))
    buf[start:start+end] += part[:end]*level
    if end < len(part):
        buf[:len(part)-end] += part[end:]*level


def rub(rng, duration, lo, hi, attack=.004):
    t = seconds(duration)
    return air(rng, t, lo, hi)*envelope(t, attack, .2*duration, .795*duration)


def impact(rng, f, ratios, decay, rolloff=.98, rise=.0017):
    """A glancing blow excites the free modes of a plate or tongue."""
    t = seconds(decay*5.)
    x = np.zeros_like(t)
    for n, ratio in enumerate(ratios):
        if ratio*f > 13300.:
            break
        k = decay*rng.uniform(.82, 1.18)/ratio**.53
        drive = sine(t*f*ratio+rng.uniform(-.09, .09))
        x += drive*np.exp(-t/k) * (1.+n)**(-rolloff)
    x += .22*air(rng, t, 530., 9500.) * np.exp(-t/.0039)
    return x*envelope(t, rise, .83*t[-1], .17*t[-1])


def room(signal_in, loop, music):
    """Specular first reflections from the gallery and a short, diffuse return."""
    span = .72 if music else .36
    t = seconds(span)
    rng = rng_for("five panes")
    tail = air(rng, t, 163., 3680.) * ease((t-.019)/.038) * np.exp(-6.91*t/span)
    tail *= (.16 if music else .094)/np.linalg.norm(tail)
    for path, weight in [(2.56, .102), (4.85, -.085), (7.24, .056), (10.71, .044),
                         (11.9, -.036), (16.91, .037), (20.74, .029), (28.3, -.02)]:
        tail[round(path/343.*RATE)] += weight
    tail[0] = 1.
    result = signal.oaconvolve(signal_in, tail)
    if loop:
        result[:len(tail)-1] += result[len(signal_in):]
        result = result[:len(signal_in)]
    return result


def print_take(wave, *, loop, music=False, db=-19.):
    a = room(wave, loop, music)
    pad = RATE//4
    start = a[-pad:] if loop else np.zeros(pad)
    y = band(np.concatenate((start, a)), 42. if music else 46., 12800.)[pad:]
    # Look at occupied 40 ms windows. Preserve the natural rests of each line.
    bins = np.sqrt(np.mean(y[:len(y)//1280*1280].reshape((-1, 1280))**2, axis=1))
    played = bins[bins > np.max(bins)*.068]
    y *= 10.**(db/20.)/rms(played)
    y = .78*np.tanh(y/.78)
    n = int(RATE*(.004 if music else .009))
    ramp = ease(np.linspace(0., 1., n))
    y[:n] *= ramp
    y[-n:] *= ramp[::-1]
    return y
