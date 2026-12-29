# SPDX-License-Identifier: GPL-3.0-or-later
"""Pier desk, crate and restraint. All times in seconds, all contacts synthesised."""
from math import cos, exp, fsum, sin, sqrt, tanh, tau
from random import Random

from vorbis import RATE


# Each row is a group of flexural modes (Hz, amplitude e-folding time, weight).
# Pressure damps the upper modes of the card and rubber pad very quickly.
PAD = [(181,.025,1), (284,.018,.81), (426,.016,.53), (705,.009,.35), (1163,.006,.17)]
DESK = [(134,.049,.7), (249,.041,1), (391,.026,.54), (628,.024,.31), (958,.012,.28)]
CARD = [(316,.016,.51), (531,.013,.88), (839,.010,1), (1274,.008,.58), (2121,.005,.34)]
STEEL = [(364,.05,.65), (617,.043,1), (929,.027,.42), (1426,.052,.52),
         (1572,.021,.37), (2318,.032,.21), (3401,.014,.19)]
PANEL = [(91,.099,.72), (147,.079,1), (206,.057,.81), (321,.047,.6),
         (477,.034,.32), (719,.02,.19)]
BUSH = [(128,.039,.7), (218,.034,1), (358,.022,.76), (554,.017,.43), (803,.013,.32)]


def rms(x):
    return sqrt(fsum(v*v for v in x) / len(x))


def linear(x):
    return 10.**(x/20.)


def smooth(x):
    return x*x*(3.-2.*x)


def curve(points):
    """Interpolate the pressure between landmarks, without overshoot."""
    out = []
    offset = round(points[0][0]*RATE)
    start = points[0][1]
    for t, value in points[1:]:
        n = round(t*RATE) - offset - len(out)
        if n <= 0:
            raise ValueError("Contact times must increase")
        out.extend(start + (value-start)*smooth(j/n) for j in range(n))
        start = value
    return out


def filter2(x, kind, hz, q=.7071):
    w = tau*hz/RATE
    a = sin(w)/(2*q)
    k = cos(w)
    if kind == "low":
        num = (1-k)/2, 1-k, (1-k)/2
    elif kind == "high":
        num = (1+k)/2, -1-k, (1+k)/2
    else:
        raise ValueError(kind)
    b, d, e = (v/(1+a) for v in num)
    f, g = 2*k/(1+a), (a-1)/(a+1)
    u = v = 0.
    out = []
    for sample in x:
        y = sample*b + u
        u, v = sample*d + f*y + v, sample*e + g*y
        out.append(y)
    return out


def strongest(power, samples):
    """Largest sliding RMS, with no dependence on the analysis block boundary."""
    value = top = fsum(power[:samples])
    for i in range(samples, len(power)):
        value += power[i] - power[i-samples]
        if value > top:
            top = value
    return sqrt(top/samples)


class Pier:
    def __init__(self, name, seconds):
        self.rng = Random("pier hardware 79 / " + name)
        self.n = round(RATE*seconds)
        self.left = [0.]*self.n
        self.right = [0.]*self.n

    def add(self, at, x, pan):
        offset = round(at*RATE)
        a, b = sqrt(1.-pan), sqrt(1.+pan)
        for i, y in enumerate(x[:self.n-offset], offset):
            self.left[i] += a*y
            self.right[i] += b*y

    def touch(self, at, modes, gain, pan=0., *, scale=1., damp=1., attack=.0015):
        """Several nearby contact points excite one body, with finger damping."""
        n = min(self.n-round(at*RATE), round(7*RATE*damp*max(m[1] for m in modes)))
        x = [0.]*n
        for hz, decay, weight in modes:
            # Irregular contact location, polarity and pressure on the same object.
            w = tau*hz*scale*self.rng.uniform(.985,1.015)/RATE
            t = decay*damp*RATE
            radius = exp(-1/t)
            a, b = 2*radius*cos(w), -radius*radius
            y = weight*self.rng.choice((-1.,1.))*self.rng.uniform(.79,1.16)*sin(w)
            last = 0.
            for i in range(self.rng.randrange(max(1, round(.6*attack*RATE))), min(n,round(7*t))):
                x[i] += y
                y, last = a*y+b*last, y
        slope = round(attack*RATE)
        for i in range(slope):
            x[i] *= smooth(i/slope)
        amp = gain/rms(x[:round(.023*RATE)])
        self.add(at, [amp*v for v in x], pan)

    def rub(self, points, low, high, pan=0., grain=.002, depth=.35):
        """Stochastic friction. The roughness scale sets the spacing of fibre groups."""
        pressure = curve(points)
        n = len(pressure)
        source = [self.rng.uniform(-1.,1.) for _ in range(n)]
        texture = filter2(filter2(source, "high", low), "low", high)
        scale = 1/rms(texture)
        start = 0
        p = 1.
        while start < n:
            span = max(1,round(grain*RATE*self.rng.uniform(.45,1.63)))
            target = 1. + depth*self.rng.uniform(-1.,1.)
            for i in range(start,min(n,start+span)):
                texture[i] *= scale*pressure[i]*(p+(target-p)*smooth((i-start)/span))
            p = target
            start += span
        self.add(points[0][0], texture, pan)

    def tap(self, at, gain, hz, pan, length=.027):
        self.rub([(at,0.), (at+.0018,gain), (at+length*.36,gain*.39), (at+length,0.)],
                 hz*.41, hz*1.35, pan, grain=.0009)

    def room(self):
        # Dark first reflections from the counter, wall, opposite bulkhead and beams.
        # Keep the common body centred. There is no stereo delay on the direct hit.
        mid = [(l+r)*.5 for l,r in zip(self.left,self.right)]
        wall = filter2(filter2(mid,"high",225),"low",3150)
        for side, taps in [(self.left, [(5.3,.137),(14.2,-.082),(22.4,.06),(41.5,.04)]),
                           (self.right,[(7.8,.12),(11.3,.092),(26.6,-.064),(38.1,.044)])]:
            for ms, gain in taps:
                offset = round(ms*RATE/1000)
                for i, y in enumerate(wall[:-offset],offset):
                    side[i] += gain*y
            # The distant return diffuses into a short, irregular cluster.
            for j in range(16):
                offset = round(RATE*(.044 + .0067*j + self.rng.uniform(0.,.004)))
                level = .031*exp(-j*.146)*self.rng.choice((-1.,1.))
                for i,y in enumerate(wall[:-offset],offset):
                    side[i] += level*y

    def finish(self, level, attack_level, limit):
        self.room()
        pair = []
        for side in (self.left,self.right):
            x = filter2(filter2(side,"high",68),"low",5410)
            x = filter2(filter2(x,"high",57),"low",6120)
            for i in range(round(.04*RATE)):
                x[-i-1] *= smooth(i/(.04*RATE))
            pair.append(x)
        power = [(l*l+r*r)*.5 for l,r in zip(*pair)]
        gain = min(linear(level)/sqrt(fsum(power)/len(power)),
                   linear(attack_level)/strongest(power,round(.15*RATE)))
        # Soft shoulder only on the highest contact velocities, no AGC or hard cut.
        bound = linear(limit)
        def shoulder(v):
            u = gain*v/bound
            if abs(u) <= .64:
                return u*bound
            y = .64 + .36*tanh((abs(u)-.64)/.36)
            return bound*(y if u > 0 else -y)
        return [[shoulder(v) for v in x] for x in pair]
