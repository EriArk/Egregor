# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline instruments for the Wayfarer. No sample inputs."""
import subprocess
from zlib import crc32

import numpy as np
from scipy import signal

RATE = 32000
TAU = np.pi * 2


def rms(x):
    return np.sqrt(np.mean(x * x))


def smooth(t):
    u = np.clip(t, 0, 1)
    return u * u * (3 - 2 * u)


def band(x, lo, hi, order=2):
    sos = signal.butter(order, [lo, hi], btype="bandpass", fs=RATE, output="sos")
    return signal.sosfilt(sos, x, axis=0)


def overlap(x, count):
    """Splice two live ends, then choose a codec boundary quiet on both channels."""
    a = smooth(np.arange(count) / count) * np.pi / 2
    x[:count] = x[:count] * np.sin(a[:, None]) + x[-count:] * np.cos(a[:, None])
    x = x[:-count]
    cost = np.sum(x[1:] ** 2 + 3 * np.diff(x, axis=0) ** 2, axis=1)
    # Penalize slope over several samples, including the interpolation neighbours.
    joint = np.argmin(np.convolve(cost, [1, 2, 4, 2, 1], mode="valid")) + 3
    return np.roll(x, -joint, axis=0)


class Take:
    def __init__(self, name, seconds, overlap_seconds=0):
        self.name = name
        self.rng = np.random.default_rng(crc32(("wayfarer/" + name).encode()))
        self.overlap = round(overlap_seconds * RATE)
        self.t = np.arange(round(seconds * RATE) + self.overlap) / RATE
        self.mix = np.zeros((len(self.t), 2))

    def curve(self, *knots):
        """Piecewise envelope with zero slopes at the knots (time, value, ...)."""
        times = knots[::2]
        f = np.interp(self.t, times, np.arange(len(times)))
        i = f.astype(int)
        y = np.array(knots[1::2] + (knots[-1],))
        return y[i] + (y[i + 1] - y[i]) * smooth(f - i)

    def drift(self, hz):
        count = int(self.t[-1] * hz) + 2
        y = self.rng.uniform(-1, 1, count)
        return np.interp(self.t * hz, np.arange(count), y)

    def noise(self, lo, hi, size=None):
        n = len(self.t) if size is None else size
        x = band(self.rng.standard_normal(n), lo, hi)
        return x / rms(x)

    def add(self, wave, pan=0, start=0):
        end = start + len(wave)
        self.mix[start:end, 0] += wave * np.sqrt(1 - pan)
        self.mix[start:end, 1] += wave * np.sqrt(1 + pan)

    def air(self, lo, hi, level, width=0):
        self.add(level * self.noise(lo, hi))
        if width:
            # Different flow over each side. The low end stays on the centre line.
            for side in [-.89, .89]:
                self.add(level * width * self.noise(lo, hi), side)

    def rotor(self, hz, level, spread, pan=0, core=.32):
        """Two quadrature noise bands swept by one shaft, plus a hint of its pitch."""
        phase = TAU * np.cumsum(np.broadcast_to(hz, self.t.shape)) / RATE
        phase += self.rng.uniform(0, TAU)
        i = self.noise(.3, spread)
        q = self.noise(.3, spread)
        self.add(level * ((i + core) * np.cos(phase) + q * np.sin(phase)), pan)

    def knock(self, at, hz, level, decay, pan=0, edge=.35):
        """Frame modes after a brief contact, with less sustain in the upper modes."""
        start = round(at * RATE)
        t = self.t[:start + round(decay * 7 * RATE)][start:] - start / RATE
        wave = np.zeros_like(t)
        for ratio, amp in [(1, 1), (1.58, .65), (2.31, .4), (3.87, .29), (6.2, .17), (9.15, .11)]:
            freq = hz * ratio * self.rng.uniform(.978, 1.022)
            if freq > 11500:
                continue
            phase = TAU * freq * (t + .00037 * (1 - np.exp(-165 * t)))
            wave += amp * np.sin(phase) * np.exp(-t * np.sqrt(ratio) / decay)
        wave += edge * self.noise(960, 6900, len(t)) * np.exp(-t / (.004 + decay * .06))
        self.add(level * wave * smooth(t / .0009), pan, start)

    def weight(self, at, hz, level, decay):
        """Short pressure displacement and a softer, slightly late, turbulent tail."""
        t = np.maximum(self.t - at, 0)
        phase = TAU * hz * (t + .023 * (1 - np.exp(-57 * t)))
        body = np.sin(phase) + .47 * np.sin(2.04 * phase) + .18 * np.sin(3.1 * phase)
        body += .37 * self.noise(hz * .87, hz * 3.8) * smooth(t / .026)
        self.add(level * body * smooth(t / .006) * np.exp(-t / decay))

    def room(self, amount, seconds):
        """Short steel reflections followed by a damped, decorrelated return."""
        dry = self.mix.mean(axis=1)
        t = self.t[:round(seconds * RATE)]
        for i in range(2):
            ir = self.noise(175, 3300, len(t)) * np.exp(-6.5 * t / seconds) * smooth(t / .028)
            ir *= .83 / np.linalg.norm(ir)
            for delay, gain in [(.008, .63), (.015, -.45), (.023, .34), (.038, .24)]:
                ir[round((delay + self.rng.uniform(-.002, .002)) * RATE)] += gain
            self.mix[:, i] += amount * signal.fftconvolve(dry, ir)[:len(dry)]

    def master(self, target, peak, mono=False):
        mid = self.mix.mean(axis=1)
        side = band(self.mix[:, 0] - mid, 165, 11500)
        x = np.stack([mid + side, mid - side], axis=1) if not mono else mid[:, None]
        x = band(x, 31, 11700, order=4)
        if self.overlap:
            x = overlap(x, self.overlap)
        else:
            x *= (smooth(self.t / .003) * smooth((self.t[-1] - self.t) / .046))[:, None]
        # Calibrate the strongest 150 ms of effects, the whole bed for loops.
        # A soft knee catches isolated contact spikes. No normalization of tails.
        if self.overlap:
            level = rms(x)
        else:
            energy = np.cumsum(np.mean(x * x, axis=1))
            n = min(len(x) - 1, round(.15 * RATE))
            level = np.sqrt(np.max(energy[n:] - energy[:-n]) / n)
        x *= 10 ** (target / 20) / level
        ceiling = 10 ** (peak / 20)
        return x / (1 + (x / ceiling) ** 4) ** .25


def encode(path, x):
    """Stable Ogg stream serial and metadata as well as a stable waveform."""
    serial = crc32(path.stem.encode()) & 0x7fffffff
    args = ["ffmpeg", "-nostdin", "-loglevel", "error", "-f", "f32le",
            "-ar", str(RATE), "-ac", str(x.shape[1]), "-i", "pipe:0",
            "-fflags", "+bitexact", "-flags:a", "+bitexact", "-threads", "1",
            "-c:a", "libvorbis", "-q:a", "4", "-serial_offset", str(serial),
            "-f", "ogg", "pipe:1"]
    data = subprocess.run(args, input=x.astype("<f4").tobytes(), check=True,
                          stdout=subprocess.PIPE).stdout
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
