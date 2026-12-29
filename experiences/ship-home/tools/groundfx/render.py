#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Render the Egregore field gear from oscillator, contact and air models."""
import argparse
from pathlib import Path
import subprocess

import numpy as np

from metal import RATE, TAU, Take, gate, phase, ramp

BANK = Path(__file__).resolve().parents[2] / 'assets/groundfx'


def rotor(a, bison):
    """Periodic shaft orders and bands. The host supplies the throttle curve."""
    a.loop = True
    turn = TAU * a.t / a.length
    drift = a.noise(.6, 2.6) * .34 + .09 * a.noise(3, 9)
    flutter = .11 * a.noise(2, 7.1) + .055 * a.noise(12, 21)
    if bison:
        # Two uneven compressor banks leaning into the same broad frame.
        shaft = 36 * turn + .23 * drift
        knock = (.5 + .5 * np.cos(shaft)) ** 7
        ripple = knock + .74 * (.5 + .5 * np.cos(shaft + 2.28)) ** 5
        a.air(77, 146, .81 + ripple * .66 + flutter, .56)
        a.air(220, 410, ripple + .32, .32)
        a.air(1200, 2600, knock + .08, .15)
        a.x += .32 * np.sin(4 * shaft) + .23 * np.sin(7 * shaft + .57 * drift)
        a.x += .24 * np.sin(14 * shaft + 1.76 * drift) * (.35 + ripple)
        a.air(430, 830, .17 + ripple, .21)
        a.x += .15 * np.sin(15 * shaft + .34 * np.sin(shaft)) * (.45 + ripple)
        a.x += .14 * np.sin(26 * shaft + .63 * a.noise(3, 12))
    else:
        # Wayfarer has a smooth annular drive and a slowly precessing return.
        shaft = 46 * turn + .21 * drift
        throat = .5 + .5 * np.sin(shaft + .42 * np.sin(5 * turn))
        a.air(75, 119, .72 + .23 * throat + flutter, .54)
        a.air(230, 330, .7 + .24 * np.cos(3 * shaft), .28)
        a.x += .29 * np.sin(4 * shaft) + .17 * np.sin(4 * shaft + 5 * turn + drift)
        a.x += .151 * np.sin(9 * shaft + drift) + .18 * np.sin(12 * shaft + .48 * throat)
        a.air(480, 710, .74 + .26 * throat + flutter, .16)
        a.x += .085 * np.sin(22 * shaft + .27 * np.sin(7 * turn)) * (.6 + throat)
        a.x += .112 * np.sin(31 * shaft + .44 * a.noise(2, 11)) * (.49 + throat)
    blades = .68 + .27 * np.sin(3 * shaft + drift) + flutter
    a.air(380, 920, blades, .17)
    a.air(890, 1960, .78 + flutter, .099)
    a.air(2400, 4900, blades, .063)


def wash(a):
    # A sideways, turbulent blast. Its distance from the ground is live.
    env = gate(a.t, 0., .26, 1.94, 2.3)
    eddy = a.noise(1, 8)
    sheet = np.clip(1. + .28 * eddy + .17 * a.noise(13, 45), .13, 1.8)
    a.air(120, 270, env * sheet, .46)
    a.air(378, 811, env * (1.15 - .1 * eddy), .28)
    a.air(1420, 3110, env * sheet, .24)
    a.air(3600, 7950, env * sheet ** 2, .073)


def receiver(a):
    # Pressure comes off the locking dogs before the long sleeves move.
    a.impulse(.012, 217, .067, .39, 1.16)
    a.impulse(.053, 114, .114, .63)
    a.valve(.047, .55, .34, 1100)
    a.motor(.134, 1.02, 19., .27, 23)
    a.impulse(.298, 176, .093, .21)
    a.impulse(.948, 167, .047, .22, .72)
    a.impulse(1.012, 118, .086, .34, .85)
    a.valve(.969, .255, .082, 1560)


def stroke(a):
    a.impulse(.012, 139, .075, .46, 1.17)
    a.valve(.03, .86, .23, 860)
    a.motor(.058, 1.32, 24.7, .29, 19)
    # Three lengths of nested tube pass the same retaining ring.
    for at, tone in [(.339, 369), (.742, 327), (1.187, 255)]:
        a.valve(at - .047, .126, .106, 2310)
        a.impulse(at, tone, .037, .203, 1.04)
        a.impulse(at + .022, tone * .53, .059, .194)
    a.impulse(1.315, 124, .098, .565, .82)
    a.valve(1.34, .314, .099, 1660)


def lower(a):
    a.impulse(.013, 302, .056, .41)
    a.impulse(.071, 174, .063, .36)
    a.motor(.041, 1.415, 23.84, .41, 29, cable=True)
    a.valve(.109, .47, .134, 1430)
    # Hinge drag once the boarding tongue starts to open.
    rub = gate(a.t, .622, .784, 1.216, 1.46)
    a.air(1060, 1450, rub * (.8 + .23 * a.noise(26, 63)), .16)
    a.impulse(1.348, 191, .068, .35, 1.27)
    a.impulse(1.39, 286, .062, .18)


def seat(a):
    # A close, small metal-on-felt latch at the transition to the walker.
    a.impulse(.014, 254, .038, .54, .88)
    a.impulse(.041, 148, .054, .61, .71)
    a.impulse(.112, 426, .049, .21)
    a.valve(.078, .28, .119, 1170)


def weight(a):
    a.impulse(.012, 124, .178, .74, .88)
    a.impulse(.026, 214, .089, .49, 1.16)
    a.hammer(.012, 52, 1.04)
    a.air(118, 281, gate(a.t, .009, .029, .085, .33), .42)
    a.valve(.063, .548, .229, 877)
    # Compression passes through the torque links before the return stroke.
    strain = gate(a.t, .086, .154, .24, .504)
    bend = phase(322 - 104 * ramp(a.t, .096, .42) + 4 * a.noise(9, 36))
    a.x += .116 * strain * (np.sin(bend) + .65 * np.sin(bend * 2.79))
    a.impulse(.207, 182, .102, .335)
    a.impulse(.345, 268, .083, .149)
    a.impulse(.481, 194, .052, .141)
    a.valve(.416, .387, .062, 1320)
    a.air(110, 159, gate(a.t, .218, .268, .31, .76), .106)


def ground(a, kind):
    # Smaller diagonal strike shares the load with the first shoe. Its
    # material response is deliberately lighter below the speaker range.
    a.impulse(.013, 141, .078, .436, .76)
    a.impulse(.057, 254, .048, .172)
    age = a.t
    a.air(142, 313, gate(age, .011, .034, .068, .283), .27)
    if kind == 'shale':
        a.air(690, 2800, gate(age, .013, .03, .068, .26), .145)
        for _ in range(19):
            at = .019 + a.rng.random() ** 2 * .39
            hz = a.rng.uniform(440, 1870)
            amp = a.rng.uniform(.044, .145) * np.exp(-at * 3.85)
            a.impulse(at, hz, .022, amp)
            a.impulse(at + a.rng.uniform(.032, .093), hz, .014, .48 * amp)
    elif kind == 'mire':
        a.air(399, 940, gate(age, .018, .084, .126, .387), .188)
        a.air(1740, 3900, gate(age, .018, .042, .108, .282), .085)
        # Little air pockets close in succession under the loaded edge.
        for _ in range(23):
            at = a.rng.uniform(.036, .412)
            t = np.maximum(0., age - at)
            hz = a.rng.uniform(364, 1440)
            bubble = TAU * hz * (t + 6 * t * t)
            a.x += .16 * np.sin(bubble) * ramp(t, 0, .0014) * np.exp(-116 * t - 2 * at)
    else:
        a.air(293, 1180, gate(age, .018, .046, .11, .294), .148)
        fibres = np.clip(a.noise(18, 63) + .75, .0, 2.)
        a.air(2290, 5800, gate(age, .012, .061, .11, .36) * fibres, .125)
        a.air(564, 2040, gate(age, .058, .14, .211, .481) * fibres, .101)
        for _ in range(21):
            a.impulse(a.rng.uniform(.03, .293), a.rng.uniform(320, 1090), .009, .083, .63)


def recover(a):
    a.impulse(.011, 242, .072, .48)
    a.impulse(.062, 147, .105, .56)
    a.valve(.046, .57, .202, 1340)
    a.motor(.082, 1.317, 27.6, .352, 26, cable=True)
    # A spring catch takes the folded tongue, then the boom takes the car.
    a.impulse(.776, 363, .059, .29, 1.19)
    a.impulse(1.257, 131, .065, .52)
    a.impulse(1.301, 232, .071, .28)


def ignite(a):
    a.impulse(.009, 184, .073, .53)
    a.valve(.014, .431, .34, 715)
    a.hammer(.064, 59, 1.14)
    a.impulse(.094, 92, .193, .63, .66)
    a.impulse(.157, 211, .098, .26, .93)
    flame = gate(a.t, .046, .089, .22, 1.28) * np.exp(-1.48 * a.t)
    jet = flame * (1. + .172 * a.noise(12, 63))
    a.air(73, 188, jet, .91)
    a.air(198, 430, jet, .48)
    a.air(430, 1480, jet, .28)
    a.air(2010, 5040, jet, .13)
    run = gate(a.t, .122, .382, .52, 1.46)
    blade = phase(62 + 52 * ramp(a.t, .142, 1.416) + .67 * a.noise(2., 7.))
    a.x += .187 * run * (np.sin(blade) + .63 * np.sin(3.01 * blade) + .28 * np.sin(6 * blade))
    # The flame front is short. A discharge from the same port follows it
    # up, rich in the middle bands where small speakers can carry the pull.
    rev = ramp(a.t, .191, 2.56)
    sweep = gate(a.t, .327, 1.323, 2.242, 3.224)
    inlet = phase(13.1 + 18.4 * rev + .24 * a.noise(2., 12.))
    wake = 1. + .17 * np.cos(2 * inlet) + .166 * a.noise(3., 10.)
    a.air(143, 291, wake * sweep, .207)
    a.air(437, 835, wake * sweep, .114)
    a.air(979, 2360, wake * sweep * rev, .104)
    a.air(2510, 4950, wake * sweep, .048)
    a.x += sweep * wake * (.122 * np.sin(6 * inlet) + .08 * np.sin(11 * inlet + .45 * np.sin(inlet)))
    a.x += sweep * .065 * np.sin(19 * inlet + .72 * a.noise(3., 18.))


def retract(a):
    # Bleed the cylinders, collect three stages, then move the receivers.
    a.valve(.01, .55, .255, 1450)
    a.motor(.041, .959, 26, .28, 21)
    for at, hz in [(.121, 179), (.416, 248), (.762, 319)]:
        a.impulse(at, hz, .047, .302)
        a.impulse(at + .021, hz * 1.51, .037, .172)
        a.valve(at - .082, .22, .096, 1080)
    a.impulse(.959, 116, .088, .47)
    a.motor(.977, 1.76, 19.46, .25, 17)
    a.valve(1.39, .484, .123, 781)


def stow(a):
    a.impulse(.011, 133, .116, .59)
    a.impulse(.072, 173, .113, .536)
    a.impulse(.139, 287, .069, .227)
    a.valve(.087, .426, .197, 970)


# Duration in seconds, target dBFS RMS before peak trim, instrument and arguments.
TAKES = {
    'crown':    (2.56, -18.8, rotor, False),
    'manifold': (2.56, -18.8, rotor, True),
    'wash':     (2.30, -20.0, wash),
    'receiver': (1.28, -20.0, receiver),
    'stroke':   (1.68, -20.2, stroke),
    'lower':    (1.66, -20.7, lower),
    'seat':     ( .40, -22.8, seat),
    'weight':   ( .86, -19.3, weight),
    'shale':    ( .63, -21.5, ground, 'shale'),
    'mire':     ( .63, -21.5, ground, 'mire'),
    'turf':     ( .63, -21.5, ground, 'turf'),
    'recover':  (1.55, -20.1, recover),
    'ignite':   (3.26, -20.4, ignite),
    'retract':  (1.92, -20.4, retract),
    'stow':     ( .59, -21.2, stow),
}


def bake(key, target):
    length, db, instrument, *args = TAKES[key]
    take = Take(key, length)
    instrument(take, *args)
    pcm = take.master(db)
    encoded = subprocess.run([
        'ffmpeg', '-nostdin', '-loglevel', 'error', '-f', 'f32le', '-ar', str(RATE),
        '-ac', '1', '-i', '-', '-threads', '1', '-filter_threads', '1', '-fflags', '+bitexact',
        '-flags:a', '+bitexact', '-c:a', 'libvorbis', '-q:a', '6', '-serial_offset', str(take.seed),
        '-f', 'ogg', '-'
    ], input=pcm.tobytes(), stdout=subprocess.PIPE, check=True).stdout
    (target / (key + '.ogg')).write_bytes(encoded)
    print(f'{key:9s} {length:4.2f} s {len(encoded):6,d} bytes')
    return len(encoded)


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--out', type=Path, default=BANK)
    cli.add_argument('keys', nargs='*')
    args = cli.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    print(f'{sum(bake(key, args.out) for key in args.keys or TAKES):,d} bytes total')
