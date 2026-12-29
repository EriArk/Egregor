# SPDX-License-Identifier: GPL-3.0-or-later
"""Circular pressure fields, contacts and room responses for the Atlas."""
from zlib import crc32

import numpy as np
from scipy import interpolate, signal

RATE = 32_000
TAU = 2 * np.pi


def rms(x):
    return np.sqrt(np.mean(x * x))


def seconds(length):
    return np.arange(round(RATE * length)) / RATE


def ease(x):
    y = np.clip(x, 0, 1)
    return y * y * (3 - 2 * y)


def filtered(x, lo, hi):
    """Run in from the previous lap, also for filters with a long memory."""
    sos = signal.butter(3, [lo, hi] if lo else hi, "bandpass" if lo else "low", fs=RATE, output="sos")
    pad = min(len(x), round(6 * RATE / (lo or hi)))
    return signal.sosfilt(sos, np.concatenate((x[-pad:], x)))[pad:]


def phase(hz):
    # Adjust by at most half a cycle over the entire take. No abrupt reset
    # of resonators with wandering pitch, even in the middle of a swell.
    cycles = np.cumsum(hz) / RATE
    error = round(cycles[-1]) - cycles[-1]
    return TAU * (cycles + np.linspace(0., error, len(cycles), endpoint=False))


class Field:
    def __init__(self, name, length):
        self.rng = np.random.default_rng(crc32(("atlas/" + name).encode()))
        self.length = length
        self.t = seconds(length)
        self.lr = np.zeros((len(self.t), 2))

    def swell(self, spacing):
        """Smooth, aperiodically spaced gusts with matching end tangents."""
        n = max(4, round(self.length / spacing))
        u = np.arange(n) + self.rng.uniform(-.27, .27, n)
        u[0] = 0.
        knots = np.append(u / n, 1.) * self.length
        values = self.rng.random(n)
        curve = interpolate.CubicSpline(knots, np.append(values, values[0]), bc_type="periodic")
        return ease(curve(self.t))

    def noise(self, lo, hi, n=None):
        x = filtered(self.rng.standard_normal(n or len(self.t)), lo, hi)
        return x / rms(x)

    def emit(self, x, pan=0., at=0.):
        """Write an event across the splice. Pan is signed, -1 to +1."""
        begin = round(at * RATE) % len(self.t)
        split = min(len(x), len(self.t) - begin)
        for channel, side in enumerate((-1, 1)):
            samples = x * np.sqrt(1 + side * pan)
            self.lr[begin:begin+split, channel] += samples[:split]
            self.lr[:len(x)-split, channel] += samples[split:]

    def air(self, lo, hi, level, width=.65):
        # A coherent pressure wave and independent, sheltered left/right
        # turbulence. Give the higher frequencies a wider field.
        common = self.noise(lo, hi) * np.sqrt(1 - width**2)
        for ch in range(2):
            self.lr[:, ch] += level * (common + width * self.noise(lo, hi))

    def sing(self, hz, width, level, pan=0., core=.0):
        """Wind at an edge or rolling contact. Broaden each mode separately."""
        a = phase(np.broadcast_to(hz, self.t.shape)) + self.rng.random() * TAU
        x = (self.noise(0, width) + core) * np.sin(a) + self.noise(0, width) * np.cos(a)
        self.emit(x * level, pan)

    def grains(self, density, lo, hi, decay, level, pan=0., scatter=.65):
        """A cloud of microcontacts driven by a shared excitation envelope."""
        taps = np.zeros(len(self.t))
        n = self.rng.poisson(self.length * density)
        at = self.rng.integers(len(taps), size=n)
        np.add.at(taps, at, self.rng.uniform(.32, 1., n) ** 2)
        # An attack and a longer decay, both carried across the seam.
        frame = seconds(9 * decay)
        ir = (1 - np.exp(-12 * frame / decay)) * np.exp(-frame / decay)
        env = signal.oaconvolve(taps, ir)
        env[:len(ir)-1] += env[len(taps):]
        motion = pan + scatter * (2 * self.swell(.15) - 1)
        self.emit(self.noise(lo, hi) * env[:len(taps)] * level, motion)

    def strike(self, at, hz, level, decay, pan, modes, attack=.001, bend=0.):
        """An object excited at a different contact point on each strike."""
        t = seconds(7.5 * decay)
        x = np.zeros_like(t)
        for ratio, weight in modes:
            if ratio * hz > 11000:
                continue
            energy = self.rng.uniform(.68, 1.15) * weight
            freq = hz * ratio * self.rng.uniform(.994, 1.006)
            theta = TAU * freq * (t + bend * .018 * (1 - np.exp(-t / .018)))
            x += energy * np.sin(theta) * np.exp(-t * np.sqrt(ratio) / decay)
        self.emit(level * x * ease(t / attack), pan, at)

    def room(self, wet, depth, tail, cut):
        """Early wall returns and frequency-dependent diffuse decay in seconds."""
        source = self.lr.mean(axis=1)
        t = seconds(tail)
        bloom = ease((t - depth) / (2.8 * depth))
        for ch in range(2):
            ir = np.zeros_like(t)
            for lo, hi, gain, absorb in [(116, 730, .86, 6.9), (730, cut, .54, 11.8)]:
                haze = self.noise(lo, hi, len(t)) * np.exp(-t * absorb / tail) * bloom
                ir += gain * haze / np.linalg.norm(haze)
            for tap, strength in [(1., .46), (1.64, -.31), (2.57, .37), (4.15, .23)]:
                lag = depth * tap * self.rng.uniform(.91, 1.09)
                ir[round(lag * RATE)] += strength
            echo = signal.oaconvolve(source, ir)
            echo[:len(ir)-1] += echo[len(self.t):]
            self.lr[:, ch] += wet * filtered(echo[:len(self.t)], 98, cut)

    def master(self, level):
        # Preserve body in mono, without losing the separate high reflections.
        mid = filtered(self.lr.mean(axis=1), 37, 11800)
        side = filtered((self.lr[:, 0] - self.lr[:, 1]) / 2, 160, 11000)
        side *= min(1., .56 * rms(mid) / rms(side))
        x = np.column_stack((mid + side, mid - side))
        x *= 10 ** (level / 20) / rms(x)
        # A rounded knee on isolated crests leaves the noise floor alone.
        x /= (1 + (x / .51)**6) ** (1/6)
        # Start the codec in a quiet zero crossing in an otherwise normal
        # part of the take. No fades or periodic dip at the splice.
        slope = np.diff(x, axis=0)
        quiet = np.square(x[:-1]).sum(axis=1) + 8 * np.square(slope).sum(axis=1)
        # Prefer a short run of quiet samples. Vorbis reconstructs the
        # edge from a neighbourhood on either side of the chosen cut.
        quiet += .34 * np.convolve(quiet, np.array([.12, .28, .7, 1., .7, .28, .12]), "same")
        block = RATE // 8
        n = len(x) // block
        levels = np.mean(x[:n*block].reshape(n, -1) ** 2, axis=1)
        normal = np.abs(10 * np.log10(levels / np.median(levels))) < 1.
        starts = np.flatnonzero(normal) * block + block // 4
        window = starts[:, None] + np.arange(block // 2)
        cuts = starts + np.argmin(quiet[window], axis=1)
        for seam in cuts[np.argsort(quiet[cuts])[:12]]:
            yield np.roll(x, -seam-1, axis=0)
