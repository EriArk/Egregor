# SPDX-License-Identifier: GPL-3.0-or-later
"""Point sources, weathering and outdoor returns for the seven Overlooks."""
from zlib import crc32

import numpy as np
from scipy import ndimage, signal
from scipy.interpolate import PchipInterpolator

RATE = 44100
TAU = 2 * np.pi
DURATION = 7.2
LIFT, CREST, SETTLE = 1.2, 3.4, 5.6


def clock(length):
    return np.arange(round(length * RATE)) / RATE


def rms(x):
    return np.sqrt(np.mean(x * x))


def ease(x):
    u = np.clip(x, 0, 1)
    return u * u * (3 - 2 * u)


def arc(t, *points):
    """Shape-preserving cubic through (time, value, ...) with held ends."""
    values = points[1::2]
    y = PchipInterpolator(points[::2], values)(np.clip(t, points[0], points[-2]))
    # Avoid negative roundoff at zero when applying fractional powers.
    return np.clip(y, min(values), max(values))


def phase(hz):
    return (TAU / RATE) * np.cumsum(hz)


def band(x, low, high):
    sos = signal.butter(2, (low, high), 'bandpass', fs=RATE, output='sos')
    return signal.sosfilt(sos, x)


class Take:
    def __init__(self, name, duration):
        self.seed = crc32(('egregore/soundings/' + name).encode()) & 0x7fffffff
        self.rng = np.random.default_rng(self.seed)
        self.t = clock(duration)
        self.lr = np.zeros((len(self.t), 2))

    def drift(self, t, rate):
        """Uncorrelated small changes of tension, air speed or direction."""
        n = int(t[-1] * rate) + 3
        return PchipInterpolator(np.arange(n), self.rng.uniform(-1, 1, n))(rate * t + .5)

    def noise(self, t, lo, hi):
        x = band(self.rng.standard_normal(len(t)), lo, hi)
        return x / rms(x)

    def friction(self, t, lo, hi, density, decay):
        """Tiny stick/slip bursts. The fibres ring between contacts."""
        v = self.rng
        impulses = np.zeros(len(t))
        n = max(1, v.poisson(density * len(t) / RATE))
        np.add.at(impulses, v.integers(len(t), size=n), v.uniform(.2, 1., n) ** 2)
        poles = np.exp(-np.array([1., 11.]) / (decay * RATE))
        envelope = signal.lfilter([1.], np.poly(poles), impulses)
        x = self.noise(t, lo, hi) * envelope
        return x / rms(x)

    def put(self, x, pan=0., at=0.):
        start = round(at * RATE)
        if start >= len(self.t):
            return
        p = np.clip(pan, -.95, .95)
        out = self.lr[start:start + len(x)]
        out[:, 0] += (x * np.sqrt(1 - p))[:len(out)]
        out[:, 1] += (x * np.sqrt(1 + p))[:len(out)]

    def air(self, lo, hi, level, spread=.52):
        """Shared pressure in the middle, eddies arriving from the banks."""
        self.put(self.noise(self.t, lo, hi) * level * np.sqrt(1 - spread**2))
        for pan in (-.94, .94):
            self.put(self.noise(self.t, lo, hi) * level * spread * .7071, pan)

    def contact(self, at, hz, level, decay, pan, modes, edge=.12, attack=.0007, flex=.0):
        """A brief force excites freely decaying modes of the same object.

        Decay is time to 1/e for the first mode. Flex is temporary detuning
        while the surface is still compressed. Harder edges add more scrape.
        """
        t = clock(7 * decay)
        travel = t + flex * .012 * (1 - np.exp(-t / .012))
        x = np.zeros_like(t)
        for ratio, mass in modes:
            f = hz * ratio * self.rng.uniform(.998, 1.002)
            if f < 14800:
                partial = np.sin(TAU * f * travel) * np.exp(-t * ratio**.56 / decay)
                x += partial * mass * self.rng.uniform(.8, 1.15)
        x += edge * self.noise(t, 840, 9500) * np.exp(-t / (.0023 + min(.009, decay * .09)))
        self.put(x * level * ease(t / attack), pan, at)

    def reflections(self, early, decay, wet, cutoff):
        """Irregular early returns and a coloured, dispersive tail.

        'early' = (delay in milliseconds, signed pressure, lateral position).
        No tail is carried into the beginning of this one-shot.
        """
        dry = self.lr.mean(axis=1)
        t = clock(decay)
        for ch, side in enumerate((-1, 1)):
            ir = np.zeros_like(t)
            for ms, amount, p in early:
                delay = ms * .001 - side * p * .00027
                ir[round(RATE * delay)] += amount * np.sqrt(1 + p * side)
            # Distant reflective surfaces gradually fill the gaps. They
            # absorb the top end earlier than the lower vocal registers.
            bloom = ease((t / decay - .015) * 22)
            for lo, hi, loss, weight in [(134, 920, 6.91, .84), (920, cutoff, 12., .44)]:
                cloud = self.noise(t, lo, hi) * np.exp(-loss * t / decay) * bloom
                ir += weight * cloud / np.linalg.norm(cloud)
            echo = signal.oaconvolve(dry, ir)[:len(dry)]
            self.lr[:, ch] += wet * band(echo, 85, cutoff)

    def master(self, level):
        mid = band(.5 * (self.lr[:, 0] + self.lr[:, 1]), 38, 15400)
        side = band(.5 * (self.lr[:, 0] - self.lr[:, 1]), 38, 15400)
        # Keep direct sound in phase between capsules while centring bass.
        hp = signal.butter(2, 144, 'highpass', fs=RATE, output='sos')
        side = signal.sosfiltfilt(hp, side)
        side *= min(1., .57 * rms(mid) / rms(side))
        x = np.column_stack((mid + side, mid - side))
        # Leave space for the operator's hand at the head and a clean end
        # before the host's "finish", even through the Vorbis window.
        short = len(x) < RATE
        t = self.t
        fade = ease((t - .002) / (.005 if short else .085))
        fade *= ease((t[-1] - t - .012) / (.041 if short else .26))
        x *= fade[:, None]
        if not np.isfinite(x).all() or rms(x) < 1e-8:
            raise ValueError('Invalid pressure field')
        x *= 10 ** (level / 20) / rms(x)
        # Linked, short lookahead on individual crest outliers. No hard
        # clipping or waveshaping of the sustained tones or the stereo tail.
        peak = ndimage.maximum_filter1d(np.max(np.abs(x), axis=1), round(RATE * .011))
        trim = .55 / np.maximum(.55, peak)
        window = np.hanning(round(RATE * .009))
        gain = ndimage.convolve1d(trim, window / window.sum())
        return x * gain[:, None]
