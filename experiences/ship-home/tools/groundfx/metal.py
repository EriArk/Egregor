# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline mono instruments for Egregore. Spatialisation belongs to the ship."""
from zlib import crc32

import numpy as np
from scipy import signal
from scipy.ndimage import maximum_filter1d, gaussian_filter1d

RATE = 44100
TAU = 2 * np.pi


def ramp(t, start, end):
    u = np.clip((t - start) / (end - start), 0, 1)
    return u * u * (3 - 2 * u)


def gate(t, start, attack, release, end):
    return ramp(t, start, attack) * ramp(t, end, release)


def phase(hz):
    return TAU / RATE * np.cumsum(hz)


def rms(x):
    return np.mean(x * x) ** .5


class Take:
    def __init__(self, name, seconds):
        self.seed = crc32(name.encode()) & 0x7fffffff
        self.rng = np.random.default_rng(self.seed)
        self.length = seconds
        self.t = np.arange(round(seconds * RATE)) / RATE
        self.x = np.zeros_like(self.t)
        self.loop = False

    def noise(self, lo, hi):
        # Circular filtering keeps even the lowest pressure band continuous.
        f = np.fft.rfftfreq(len(self.t), 1 / RATE)
        curve = ramp(f, .57 * lo, lo) * ramp(f, hi * 1.42, hi)
        curve[0] = 0
        wave = np.fft.irfft(curve * np.fft.rfft(self.rng.standard_normal(len(self.t))), len(self.t))
        return wave / rms(wave)

    def air(self, lo, hi, env, gain):
        self.x += self.noise(lo, hi) * env * gain

    def impulse(self, start, body, width, gain, bite=1.):
        """A struck casting. Stagger radiation from ribs, shell and a loose pin."""
        first = round(RATE * start)
        n = min(len(self.x) - first, round(RATE * width * 6))
        t = np.arange(n) / RATE
        y = np.zeros(n)
        for i, ratio in enumerate((1, 1.421, 2.106, 3.39, 4.75, 7.23, 10.27, 14.3, 21.1, 27.8)):
            hz = ratio * body * self.rng.uniform(.981, 1.019)
            if hz > 13000:
                break
            # The case flexes down as it takes load. Thin pieces ring longer.
            age = np.maximum(t - self.rng.uniform(0., .0024), 0.)
            drift = hz * .00068 * (1 - np.exp(-age * 63))
            life = width * self.rng.uniform(.48, 1.08) / ratio ** .21
            amp = (1 if i == 0 else bite * self.rng.uniform(.52, 1.05)) / ratio ** .52
            y += amp * np.sin(TAU * (hz * age + drift)) * np.exp(-age / life)
        # Nearby shell and fasteners have different dimensions. Give each
        # casting its own cluster of short, inharmonic modes. The very small
        # stones and fibres already have individual impacts.
        if width >= .035:
            y *= .82 if body < 235 else .61
            for _ in range(13):
                ratio = self.rng.uniform(.64, 6.7)
                life = width * self.rng.uniform(.12, .74)
                ring = np.sin(TAU * body * ratio * t + self.rng.uniform(0, TAU))
                y += .36 * ring * np.exp(-t / life) / np.sqrt(ratio)
        # Short, broadband excitation of the contact patch.
        hit = signal.sosfilt(signal.butter(2, [410, 8800], 'bandpass', fs=RATE, output='sos'),
                             self.rng.standard_normal(n))
        y += hit * bite * .72 * np.exp(-t / .007)
        if width >= .035:
            skin = signal.sosfilt(signal.butter(2, [120, 790], 'bandpass', fs=RATE, output='sos'),
                                  self.rng.standard_normal(n))
            y += skin * 3.8 * np.exp(-t / .027)
        self.x[first:first+n] += gain * y * ramp(t, 0, .00055) * ramp(t, width * 6, width * 5)

    def valve(self, start, length, gain, throat):
        """A pressure gradient heard first at the seal, then through the vent."""
        t = (self.t - start) / length
        jet = gate(t, 0, .037, .12, 1.) * np.exp(-1.28 * np.maximum(0, t))
        flow = jet * np.clip(1 + .14 * self.noise(5, 26), .45, 1.5)
        self.air(throat, throat * 1.63, flow, gain)
        self.air(2600, 7900, flow * ramp(t, .76, .01), gain * .48)
        self.air(242, 630, gate(t, .03, .19, .21, 1.), gain * .55)

    def motor(self, start, end, hz, gain, teeth, cable=False):
        """Variable gear mesh. A noisy slip field shares the capstan's rotation."""
        t = (self.t - start) / (end - start)
        speed = gate(t, 0, .26, .71, 1.) ** .58
        slip = .017 * self.noise(2, 12) + .008 * self.noise(18, 58)
        angle = phase(hz * (.29 + speed * .71 + slip))
        mesh = teeth * angle + .24 * np.sin(2 * angle) + .13 * self.noise(20, 60)
        teeth_hit = (.5 + .5 * np.cos(mesh)) ** 5 - .2461
        drag = .7 + .3 * np.sin(angle) + .27 * np.sin(2.41 * angle)
        grind = self.noise(95, 234) * .44 + .32 * self.noise(370, 1300)
        rotor = .38 * np.sin(4 * angle) + .23 * np.sin(7 * angle) + .29 * np.sin(mesh)
        skid = .5 - .5 * np.cos(angle + .27 * np.sin(angle * .32))
        self.x += gain * speed * ((rotor + .81 * teeth_hit) * drag + grind * (.6 + .93 * skid))
        self.air(840, 2390, speed * skid ** 5, gain * .22)
        if cable:
            # Wire rubbing in the sheave and two stays under unequal tension.
            strand = .5 + .5 * np.sin(angle * 3.1)
            self.air(1700, 5900, speed * (.22 + strand ** 6), .39 * gain)
            for ratio in (1., 1.055, 2.17):
                line = phase((327 + 136 * t + 49 * speed + slip * 235) * ratio)
                self.x += .16 * gain * np.sin(line) * speed * strand / ratio

    def hammer(self, start, hz, gain):
        age = np.maximum(0, self.t - start)
        angle = TAU * hz * (age + .019 * (1 - np.exp(-age * 54)))
        piston = np.sin(angle) + .47 * np.sin(angle * 2.03) + .28 * np.sin(angle * 3.95)
        self.x += gain * piston * ramp(age, 0., .005) * np.exp(-age * 12.1)
        self.air(69, 131, gate(age, .001, .018, .058, .31), gain * .41)

    def master(self, db):
        x = self.x.copy()
        if not self.loop:
            # Short returns from underside, opposite leg and ground. No room.
            filtered = signal.sosfilt(signal.butter(2, 4300, fs=RATE, output='sos'), self.x)
            for ms, amp in [(6.7, .169), (17.8, -.112), (39.5, .076), (64.3, .044)]:
                lag = round(RATE * .001 * ms)
                x[lag:] += amp * filtered[:-lag]
            x *= gate(self.t, .003, .009, self.length - .073, self.length - .014)
        # Roll off infrasonics and the top octave. Use a periodic filter on beds.
        sos = signal.butter(3, [33 if self.loop else 30, 13500], 'bandpass', fs=RATE, output='sos')
        x = signal.sosfiltfilt(sos, np.tile(x, 3))[len(x):2*len(x)]
        x *= 10 ** (db / 20) / rms(x)
        # Control isolated pin transients, retaining their shape. Smooth the
        # gain on either side of a peak, including across the rotor seam.
        peak = maximum_filter1d(abs(x), 1161, mode='wrap')
        trim = np.minimum(1., .525 / np.maximum(peak, .001))
        x *= gaussian_filter1d(trim, 124, mode='wrap')
        if self.loop:
            # Place the Vorbis join at a quiet, shallow zero crossing.
            slope = abs(np.gradient(x))
            i = np.argmin(abs(x) + 2 * slope + .12 * maximum_filter1d(abs(x), 95, mode='wrap'))
            x = np.roll(x, -i)
        else:
            # Suppress low-frequency pre-ringing from the mastering filter.
            x *= gate(self.t, .005, .009, self.length - .04, self.length - .018)
        return x.astype('<f4')
