# SPDX-License-Identifier: GPL-3.0-or-later
"""The observation car. Small offline instruments for cloth, pressure and metal."""
from zlib import crc32

import numpy as np
from scipy.signal import butter, iirpeak, lfilter, sosfilt


RATE = 32000
TAU = 2*np.pi


def seed(label):
    return crc32(("Egregore / Counterweight / " + label).encode()) & 0x7fffffff


def times(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def rms(x):
    return np.sqrt(np.mean(x*x))


def loudest(x, seconds=.125):
    """RMS and midpoint of the strongest window in a mono or stereo take."""
    n = round(seconds * RATE)
    squares = np.mean(x.reshape(len(x), -1)**2, axis=1)
    total = np.r_[0., np.cumsum(squares)]
    energy = (total[n:] - total[:-n]) / n
    i = int(np.argmax(energy))
    return np.sqrt(energy[i]), (i + .5*n) / RATE


def unit(x):
    return x / max(1.e-10, rms(x))


def band(x, lo, hi, order=2):
    return sosfilt(butter(order, (lo, hi), "bandpass", fs=RATE, output="sos"), x, axis=0)


def ramp(t, a, b):
    x = np.clip((t-a)/(b-a), 0., 1.)
    return x*x*(3.-2.*x)


def swell(t, a, b, c, d):
    return ramp(t, a, b)*ramp(t, d, c)


def cycle(f):
    return np.sin((TAU/RATE)*np.cumsum(f))


def body(x, hz, q):
    b, a = iirpeak(hz, q, fs=RATE)
    return unit(lfilter(b, a, x))


# Resonant modes in Hz, e-folding seconds and amplitude. A rail bolted to
# a deck has short high modes. The suspended plate keeps ringing a little.
MATERIAL = {
    "deck": ((77, .074, .96), (125, .061, .94), (196, .044, .65),
             (316, .027, .5), (522, .017, .38), (792, .009, .18)),
    "wood": ((171, .055, .81), (267, .058, .93), (514, .046, .74),
             (871, .033, .55), (1492, .013, .3), (2017, .008, .2)),
    "iron": ((107, .13, 1.), (218, .076, .64), (332, .088, .83),
             (551, .097, .53), (923, .089, .41), (1860, .044, .26), (2733, .019, .18)),
    "glass": ((248, .081, .82), (412, .093, .77), (634, .134, .66),
              (991, .187, .32), (1005, .14, .21), (1748, .083, .29), (3201, .04, .09)),
    "water": ((110, .136, 1.), (185, .092, .75), (277, .102, .71),
              (398, .105, .36), (716, .065, .32), (1271, .021, .31)),
    "brass": ((386, .057, .82), (641, .046, .84), (1127, .075, .7),
              (1551, .048, .67), (2317, .024, .29), (3491, .016, .16)),
}


class Room:
    def __init__(self, name, seconds):
        self.rng = np.random.default_rng(seed(name))
        self.t = times(seconds)
        self.lr = np.zeros((len(self.t), 2))

    def wind(self, t, lo, hi):
        return unit(band(self.rng.standard_normal(len(t)), lo, hi))

    def flutter(self, t, hz):
        # Soft, independent fluctuations. No repeated table or common LFO.
        knots = np.arange(-1, int(t[-1]*hz)+3)
        y = self.rng.uniform(-1., 1., len(knots))
        x = t*hz
        k = x.astype(int)+1
        m = ramp(x-k+1, 0., 1.)
        return y[k]*(1.-m) + y[k+1]*m

    def put(self, at, y, gain=1., pan=0.):
        i = round(at*RATE)
        n = min(len(self.lr)-i, len(y))
        if n <= 0:
            return
        wave = y*gain
        for side in (0, 1):
            signal = wave*np.sqrt(1.+(2*side-1)*pan)
            self.lr[i:i+n, side] += signal[:n]

    def knock(self, at, material, gain, pan=0., pitch=1., felt=.45):
        # Short striker across a bank of imperfectly mounted plates.
        # A softer stop also damps their upper modes and delays contact.
        modes = MATERIAL[material]
        t = times(max(d for _, d, _ in modes)*5.)
        bias = self.rng.uniform(.972, 1.028)*pitch
        attack = ramp(t, 0., .0006 + .004*felt)
        hit = np.zeros_like(t)
        for f, decay, power in modes:
            amp = power*self.rng.uniform(.81, 1.16) / (1.+felt*f/940.)
            tails = np.exp(-t*(1.+.8*felt)/decay)
            phase = t + .00038*(1.-np.exp(-80.*t))
            hit += amp*tails*np.sin(TAU*f*bias*phase + self.rng.uniform(-.43, .43))
        grain = self.wind(t, 340., 5800.-3100.*felt)
        hit += (.59-.33*felt)*grain*np.exp(-t/(.007+.005*felt))
        self.put(at, hit*attack, gain, pan)

    def valve(self, at, length, gain, pan, tube, closing=False):
        # Brief intake and longer exhaust through a changing aperture.
        t = times(length)
        u = t/length
        x = self.wind(t, 175, 7800)
        g = (1.+.29*self.flutter(t, 19)+.11*self.flutter(t, 71))
        early = body(x, tube*.69, 3.9)
        reed = body(x, tube*1.07, 4.7)
        vent = body(x, tube*2.51, 2.1)
        jet = unit(band(x, 1390, 5930))
        opening = ramp(u, .0, .52) if closing else ramp(u, .69, .025)
        pressure = swell(u, 0., .17, .36, 1.) if closing else swell(u, 0., .042, .124, 1.)**1.46
        self.put(at, (early*(1.-opening)+(.74*reed+.45*vent)*opening+.39*jet)*g*pressure, gain, pan)

    def rub(self, at, length, gain, pan, fabric=False, rate=1.):
        # Friction at a cuff or a sprung suspension joint. Discrete catches
        # surface inside the slower stroke. No recorded or synthesized words.
        t = times(length)
        u = t/length
        rough = (1.+.58*self.flutter(t, 27)+.38*self.flutter(t, 81))
        strain = swell(u, .0, .31, .51, 1.)
        if fabric:
            snaps = self.rng.standard_normal(len(t))*(self.rng.random(len(t)) < .048)
            folds = unit(band(snaps, 560*rate, 2710*rate)) + .45*self.wind(t, 2900, 6650)
            y = .73*folds + self.wind(t, 204, 760)
        else:
            periods = (66.+52.*strain+23.*self.flutter(t, 18))*rate
            clicks = np.diff(np.floor(np.cumsum(periods)/RATE), prepend=0.)
            clicks *= self.rng.uniform(.13, 1., len(t))
            y = .51*body(clicks, 449*rate, 7.3)+.36*body(clicks, 812*rate, 9.1)
            y += .52*self.wind(t, 95., 530.) + .29*self.wind(t, 650., 3140.)
        self.put(at, y*rough*strain, gain, pan)

    def print_take(self, target, mono=False, room=.11):
        # The far pane, the roof and two returns through the saloon. Retain
        # localisation of the direct contact. Centre deep floor vibrations.
        wet = band(self.lr, 127, 3570)
        y = self.lr.copy()
        for i, (ms, amp) in enumerate(((5.2, 1.), (12.1, .78), (17.4, .51),
                                       (28.5, -.53), (39.8, .34), (69.3, .17))):
            delay = round(RATE*ms*.001)
            y[delay:] += wet[:-delay, ::(1 if i % 2 else -1)] * (amp*room)
        y = band(y, 39, 10500)
        middle = y.mean(axis=1)
        if mono:
            y = middle
        else:
            side = band((y[:, 0]-y[:, 1])*.5, 139, 11000, 1)
            y = np.column_stack((middle+side, middle-side))
        fade = ramp(self.t, 0., .012)*ramp(self.t, self.t[-1], self.t[-1]-.055)
        y *= fade if mono else fade[:, None]
        # Keep the room dynamic. Only the tips of hard stops round off.
        ref = 10.**(target/20.)
        for _ in range(2):
            y *= ref/loudest(y)[0]
            y = y / (1.+(y/.55)**4)**.25
        return y
