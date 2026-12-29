# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline pressure, damped modes and a little wooden room. Times in seconds."""
import math
import zlib

import numpy as np
from scipy import signal

RATE = 32000
TAU = math.tau


def clock(span):
    return np.arange(round(span * RATE)) / RATE


def generator(key):
    return np.random.default_rng(zlib.crc32(("Egregore / Common table / " + key).encode()))


def smooth(x):
    u = np.clip(x, 0., 1.)
    return u*u*(3. - 2.*u)


def window(t, onset, hold, tail):
    return smooth(t / onset) * (1. - smooth((t - hold) / tail))


def energy(x):
    return np.sqrt(np.mean(np.square(x)) + 1.e-15)


def level(x, target=1.):
    return x * (target / energy(x))


def filtered(x, lower, upper):
    kernel = signal.butter(2, [lower, upper], "bandpass", fs=RATE, output="sos")
    return signal.sosfilt(kernel, x)


def air(rng, t, lower, upper):
    return level(filtered(rng.standard_normal(len(t)), lower, upper))


def pole(x, hz, width):
    """Short air cavity, width given in Hz."""
    return signal.lfilter(*signal.iirpeak(hz, hz / width, fs=RATE), x)


def stack(x, modes):
    y = np.zeros_like(x)
    for hz, width, strength in modes:
        y += pole(x, hz, width) * strength
    return y


def place(mix, at, voice, gain=1.):
    """Circular recording. A damping tail is allowed across the downbeat."""
    p = round(at*RATE) % len(mix)
    n = min(len(mix)-p, len(voice))
    mix[p:p+n] += voice[:n] * gain
    if len(voice) > n:
        mix[:len(voice)-n] += voice[n:] * gain


def modes(rng, root, ratios, loss, brightness=.94, rise=.0018, size=1.):
    """Free decay of a struck hollow object with frequency-dependent loss."""
    t = clock(loss * 5.1)
    y = np.zeros_like(t)
    for i, ratio in enumerate(ratios):
        hz = ratio * root
        if hz > 13500:
            break
        voice = np.sin(TAU*hz*t + rng.uniform(-.41, .41))
        decay = loss * rng.uniform(.88, 1.12) / ratio**.58
        y += voice * np.exp(-t/decay) / (1.+i)**brightness
    y += .23 * air(rng, t, 390., 8400.) * np.exp(-t/.0044)
    return size * y * window(t, rise, t[-1]*.88, t[-1]*.12)


def rasp(rng, span, low, high, attack=.004):
    t = clock(span)
    return air(rng, t, low, high) * window(t, attack, span*.24, span*.76)


def room(x, amount, loop, depth=.48):
    """Early reflections at the sideboard, timber ribs and two window wells."""
    rng = generator("under the rafters")
    t = clock(depth)
    impulse = air(rng, t, 147., 4200.) * np.exp(-6.87*t/depth)
    impulse *= smooth((t-.021)/.035)
    impulse /= np.linalg.norm(impulse)
    for d, scale in [(.0087, .64), (.0143, -.57), (.0199, .45),
                     (.0287, .36), (.0352, -.27), (.0521, .21), (.068, -.145)]:
        impulse[round(d*RATE)] += scale
    wet = signal.oaconvolve(x, impulse)
    dry = np.zeros_like(wet)
    dry[:len(x)] = x
    y = dry + wet * amount
    if loop:
        y[:len(wet)-len(x)] += wet[len(x):] * amount
        return y[:len(x)]
    return y


def master(x, loop, db, wet, depth=.48):
    y = room(x, wet, loop, depth)
    pad = min(len(y), RATE//3)
    y = filtered(np.r_[y[-pad:] if loop else np.zeros(pad), y], 50., 12400.)[pad:]
    # A quiet gap between gestures is part of their phrasing. Measure the
    # played windows, not the silence or the length of a ceramic decay.
    bins = np.sqrt(np.mean(y[:len(y)//1600*1600].reshape((-1, 1600))**2, axis=1))
    power = energy(bins[bins > np.max(bins)*.075])
    y *= 10.**(db/20.) / max(power, .00001)
    y = .84*np.tanh(y/.84)
    n = int(RATE*(.0035 if loop else .009))
    ramp = smooth(np.linspace(0., 1., n))
    y[:n] *= ramp
    y[-n:] *= ramp[::-1]
    return y
