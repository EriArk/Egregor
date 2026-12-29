# SPDX-License-Identifier: GPL-3.0-or-later
"""Instruments for the Frontier workshops. All excitations start here."""
from pathlib import Path
import sys
from zlib import crc32

import numpy as np
from scipy import ndimage, signal

# Use the same timebase and circular pressure model as the outdoor Atlas beds.
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from acoustics.dsp import Field, RATE, TAU, ease, filtered, rms, seconds


# First mode (Hz), decay to 1/e (s), relative frequencies and coupling.
# A hand on a tool damps it. Loose bands and thin walls retain a doublet.
BODIES = {
    'oak': (162, .057, (1, 1.43, 2.63, 4.11, 6.73, 9.12, 14.6), (1, .67, .7, .45, .23, .15, .12)),
    'reed': (388, .029, (1, 1.68, 2.28, 3.86, 5.14, 8.7, 14.3), (.7, .74, 1, .47, .42, .3, .16)),
    'iron': (437, .131, (1, 1.027, 1.68, 2.32, 3.71, 4.18, 6.81, 10.4), (.89, .45, 1, .72, .53, .43, .25, .18)),
    'brass': (859, .074, (1, 1.23, 1.57, 2.28, 2.32, 3.52, 6.1, 8.8), (.73, .59, .92, .6, .35, .39, .23, .16)),
    'cup': (504, .103, (1, 1.067, 1.93, 2.56, 3.79, 5.08, 6.8), (1, .67, .49, .55, .28, .26, .13)),
    'glass': (829, .24, (1, 1.008, 1.97, 2.73, 4.44, 5.82, 8.9), (.97, .61, .32, .37, .2, .21, .13)),
    'shell': (219, .083, (1, 1.71, 2.15, 2.83, 3.98, 6.14, 9.6, 14.6), (1, .59, .38, .56, .34, .29, .16, .09)),
    'pad': (108, .031, (1, 1.81, 2.14, 3.13, 4.29, 5.67), (1, .71, .56, .38, .22, .08)),
}


def unit(x):
    return x / max(rms(x), 1.e-12)


def gate(u, rise=.21, release=.57):
    return ease(u / rise) * ease((1 - u) / (1 - release))


def clouds(rng, n, density, life):
    """Non-periodic stick and slip. Each fibre wakes a few neighbours."""
    count = max(1, rng.poisson(density * n / RATE))
    impulses = np.zeros(n)
    np.add.at(impulses, rng.integers(n, size=count), rng.uniform(.35, 1., count) ** 2)
    poles = np.exp(-np.array([1., 7.]) / (life * RATE))
    return unit(signal.lfilter([1.], np.poly(poles), impulses))


class Bench:
    """One close mono source. World orientation and distance belong to Godot."""

    def __init__(self, key, length):
        self.rng = np.random.default_rng(crc32(('egregore/work/' + key).encode()))
        self.t = seconds(length)
        self.x = np.zeros_like(self.t)

    def put(self, at, x):
        first = round(RATE * at)
        if first < 0 or first >= len(self.x):
            raise ValueError(f'Contact outside take at {at}')
        out = self.x[first:first + len(x)]
        out += x[:len(out)]

    def noise(self, t, low, high):
        return unit(filtered(self.rng.standard_normal(len(t)), low, high))

    def tap(self, at, body, level, size=1., ring=1., edge=.23):
        """Impulse at a changing point on an instrument, transmitted into its rest."""
        hz, decay, ratios, weights = BODIES[body]
        life = decay * ring
        t = seconds(life * 7.2)
        soft = body in ('oak', 'pad')
        attack = (.0024 if soft else .00048) * self.rng.uniform(.65, 1.28)
        x = np.zeros_like(t)
        for ratio, weight in zip(ratios, weights):
            freq = hz * ratio * size * self.rng.uniform(.997, 1.003)
            if freq > 11700:
                continue
            # The initial pressure bends the low modes of compliant surfaces.
            flex = (.18 if soft else .024) * attack * (1 - np.exp(-t / attack))
            loss = self.rng.uniform(.75, 1.2) * ratio ** .53
            amount = weight * self.rng.uniform(.64, 1.16)
            x += amount * np.sin(TAU * freq * (t + flex)) * np.exp(-t * loss / life)
        width = .012 if soft else .0041
        x += edge * self.noise(t, 260, 2350 if soft else 7900) * np.exp(-t / width)
        x += .21 * self.noise(t, 110, 730) * np.exp(-t / min(.018, life))
        self.put(at, level * x * ease(t / attack) * ease((t[-1] - t) / life))

    def stroke(self, at, length, level, band, density=240., body='oak', *, rise=.19,
               release=.53, life=.008, ridges=0, pressure=1.):
        """Friction driven by hand speed. The supporting material sings through it.

        Ridges count actual teeth, threads or grooves across one hand travel.
        For air use a broad contact patch, no supporting body and no fibres.
        """
        t = seconds(length)
        u = t / length
        velocity = gate(u, rise, release)
        turbulence = self.noise(t, 5., 23.)
        speed = velocity * np.clip(1 + .13 * turbulence, .51, 1.42)
        low, high = band
        # Rough edges throw more high partials as the hand accelerates.
        rough = self.noise(t, low, high)
        core = self.noise(t, low * .6, low * 1.71)
        x = .71 * core + (.28 + .36 * speed) * rough
        if density:
            x *= .23 + .87 * clouds(self.rng, len(t), density, life)
        if ridges:
            angle = TAU * ridges * np.cumsum(speed) / speed.sum()
            x *= .39 + 1.27 * (.5 + .5 * np.cos(angle)) ** 4
        if body:
            hz, _, ratios, weights = BODIES[body]
            q = 9 if body in ('oak', 'pad', 'reed') else 38
            force = x + self.noise(t, 63, 1850) * .13
            resonant = np.zeros_like(t)
            for ratio, weight in zip(ratios[:4], weights[:4]):
                a, b = signal.iirpeak(hz * ratio, q, fs=RATE)
                resonant += weight * unit(signal.lfilter(a, b, force))
            x += .61 * unit(resonant)
        self.put(at, level * unit(x) * speed ** pressure)

    def wheel(self, at, length, level, rate, teeth, body, release=.62):
        """A belt and an eccentric pinion. One winding drives every tooth."""
        t = seconds(length)
        u = t / length
        load = gate(u, .24, release) ** .62
        speed = rate * (.09 + .91 * load) * (1 + .029 * self.noise(t, 3, 13))
        revolutions = np.cumsum(speed) / RATE
        rim = np.sin(TAU * revolutions)
        drag = (.67 + .29 * rim + .12 * np.sin(2.17 * TAU * revolutions))
        sleeve = self.noise(t, 82, 287) + .53 * self.noise(t, 510, 1850)
        self.put(at, level * sleeve * drag * load)
        # Mesh noise excites a fixed housing. A wooden spindle runs softer.
        slot = np.diff(np.floor(revolutions * teeth), prepend=0)
        pins = slot * (.84 + .31 * rim) * load * self.rng.uniform(.51, 1.22, len(t))
        hz, _, ratios, weights = BODIES[body]
        for ratio, weight in zip(ratios[:5], weights[:5]):
            ring = signal.lfilter(*signal.iirpeak(hz * ratio, 12, fs=RATE), pins)
            self.put(at, level * weight * unit(ring) * load * (.56 if body == 'iron' else .36))
        for i in np.flatnonzero(np.diff(np.floor(revolutions), prepend=0)):
            self.tap(at + t[i], 'oak', level * 1.48 * load[i], .93, .44, .07)

    def scatter(self, at, length, count, level, body, size=1., *, bounce=False):
        """Granular contacts with a tray. Paired returns lose height and energy."""
        for u in self.rng.beta(1.38, 1.92, count):
            start = at + u * length
            mass = self.rng.uniform(.24, 1.)
            pitch = size * self.rng.uniform(.89, 1.14)
            energy = level * mass * (1.1 - .41 * u)
            self.tap(start, body, energy, pitch, .19, .42)
            if bounce:
                delay = self.rng.uniform(.018, .061)
                for step in (.46, .17):
                    start += delay
                    self.tap(start, body, energy * step, pitch, .12, .38)
                    delay *= .53

    def drops(self, at, length, count, level, hz):
        """Air enclosed by a droplet. Its cavity contracts and the pitch rises."""
        for u in self.rng.uniform(0., 1., count):
            f = hz * self.rng.lognormal(0., .37)
            life = min(.027, 10. / f)
            t = seconds(7.2 * life)
            turn = t + .29 * (t - life * (1. - np.exp(-t / life)))
            fluid = np.sin(TAU * f * turn) + .26 * self.noise(t, 780, 6680)
            x = fluid * ease(t / .0012) * np.exp(-t / life)
            self.put(at + u * length, x * level * self.rng.uniform(.25, 1.))

    def room(self):
        """Counter, boards, timber walls, then a low, absorbent ceiling."""
        t = seconds(.32)
        ir = np.zeros_like(t)
        # The same enclosure for every action. A few cm of travel at the bench.
        for ms, pressure in [(2.4, .145), (5.7, -.153), (10.8, .128), (16.3, .103),
                             (21.7, -.079), (28.1, .063), (36.2, .045)]:
            lag = (ms + self.rng.uniform(-.22, .22)) * .001
            ir[round(lag * RATE)] += pressure
        for lo, hi, level, rt in [(105, 760, .179, .32), (760, 4900, .124, .19)]:
            tail = self.noise(t, lo, hi) * ease((t - .012) / .026) * np.exp(-6.91 * t / rt)
            ir += level * tail / np.linalg.norm(tail)
        return self.x + signal.oaconvolve(filtered(self.x, 87, 5400), ir)[:len(self.x)]

    def master(self):
        x = filtered(self.room(), 51, 11600)
        x *= ease((self.t - .003) / .006) * ease((self.t[-1] - self.t - .012) / .083)
        if not np.isfinite(x).all() or rms(x) < 1.e-9:
            raise ValueError('Empty or invalid performance')
        # Measure the hand while moving, not the pauses. Slightly de-emphasise
        # metal and paper relative to cloth and wood on small loudspeakers.
        bright = rms(filtered(x, 1600, 10200)) / rms(x)
        block = RATE // 20
        active = x[:len(x) // block * block].reshape(-1, block)
        energy = np.percentile(np.mean(active ** 2, axis=1), 92) ** .5
        x *= 10 ** ((-17.1 - 2.1 * bright) / 20) / energy
        # Soft, very short linked gain trim without clipping the leading edge.
        peak = ndimage.maximum_filter1d(abs(x), round(.014 * RATE))
        kernel = np.hanning(round(.011 * RATE))
        trim = .53 / np.maximum(.53, peak)
        return x * signal.fftconvolve(trim, kernel / kernel.sum(), mode='same')
