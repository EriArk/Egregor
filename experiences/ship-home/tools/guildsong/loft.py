# SPDX-License-Identifier: GPL-3.0-or-later
"""Air and early returns in a timber gallery under a tiled clerestory."""
from pathlib import Path
import sys
import zlib

import numpy as np
from scipy import signal

# Share the project's small excitation and filter primitives. No recordings.
TOOLS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(TOOLS/"cantina"))
from resonance import RATE, TAU, air, clock, energy, filtered, level, modes, place
from resonance import pole, rasp, smooth, stack, window


def source(key):
    return np.random.default_rng(zlib.crc32(("When the Shutters Rise / "+key).encode()))


def sine(cycles):
    return np.sin(TAU*cycles)


def room(x, loop, music):
    """Finite response. Fold any tail across the join of continuous takes."""
    rng = source("clerestory")
    span = .91 if music else .56
    t = clock(span)
    light = air(rng, t, 295., 4860.)*np.exp(-8.74*t/span)
    wood = air(rng, t, 140., 1340.)*np.exp(-6.43*t/span)
    impulse = (wood+.82*light)*smooth((t-.021)/.022)
    impulse *= (.192 if music else .112)/np.linalg.norm(impulse)
    # Approximate reflected path differences in a 12.8 by 11.5 m hall.
    for m, w in [(1.88, .108), (3.38, .073), (5.05, -.081), (6.4, .093),
                 (8.73, -.074), (10.24, .051), (11.5, .062), (12.8, -.045),
                 (14.51, .039), (17.02, -.033), (23.43, .028), (26., .024)]:
        impulse[round(m*RATE/343.)] += w
    impulse[0] = 1.
    out = signal.oaconvolve(x, impulse)
    if loop:
        out[:len(impulse)-1] += out[len(x):]
        return out[:len(x)]
    return out


def print_take(x, loop=False, music=False, db=-19.):
    if not loop:
        used = np.flatnonzero(abs(x) > .00013)
        x = x[:min(len(x), used[-1]+int(.021*RATE))]
        x[-256:] *= smooth(np.linspace(1., 0., 256))
    y = room(x, loop, music)
    pre = RATE//4
    head = y[-pre:] if loop else np.zeros(pre)
    y = filtered(np.concatenate((head, y)), 39. if music else 48., 12800.)[pre:]
    # Normalise occupied 40 ms frames. Do not turn up a deliberate rest.
    e = np.sqrt(np.mean(y[:len(y)//1280*1280].reshape((-1, 1280))**2, axis=1))
    y *= 10.**(db/20.)/energy(e[e > .073*e.max()])
    y = .787*np.tanh(y/.787)
    n = round(RATE*(.007 if loop else .003))
    edge = smooth(np.linspace(0., 1., n))
    y[:n] *= edge
    y[-n:] *= edge[::-1]
    return y
