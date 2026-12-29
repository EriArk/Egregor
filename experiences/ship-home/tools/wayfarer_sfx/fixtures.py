# SPDX-License-Identifier: GPL-3.0-or-later
"""Close mechanical actions, scanner and short cockpit annunciators."""
import numpy as np

from synth import RATE, TAU


def toggle(s):
    # Spring flick, stop, then the lighter rebound of the cap.
    s.knock(.006, 476, .47, .012, -.13, .58)
    s.knock(.021, 226, .82, .023, .09)
    s.knock(.043, 350, .22, .015, .04)
    s.air(410, 1490, s.curve(0, 0, .008, .24, .058, 0))


def relay(s):
    s.knock(.005, 238, .91, .024, edge=.48)
    s.knock(.029, 167, .71, .034)
    s.knock(.066, 438, .31, .018)
    s.air(710, 3810, s.curve(0, 0, .012, .17, .063, 0))


def rail(s):
    s.knock(.008, 271, .58, .019)
    travel = s.curve(.006, 0, .051, 1, .152, .88, .206, 0)
    s.air(314, 1590, .32 * travel * (1 + s.drift(68) * .21))
    s.air(2140, 5780, .12 * travel)
    s.rotor(s.curve(.01, 280, .088, 501, .199, 316), travel * .25, 21, core=.85)
    s.knock(.19, 211, .67, .027, edge=.26)
    s.knock(.218, 352, .23, .02)


def latch(s):
    s.knock(.008, 183, .93, .055, -.21)
    s.knock(.044, 107, .81, .081, .19)
    s.weight(.04, 76, .74, .093)
    s.air(1150, 5400, s.curve(.01, 0, .052, .2, .139, 0), .37)
    s.knock(.158, 312, .44, .047, .28)
    s.knock(.183, 386, .25, .026, .27)


def lift(s):
    s.knock(.009, 181, .75, .061, .27)
    s.knock(.073, 124, .96, .073, -.22)
    run = s.curve(.03, 0, .2, 1, .73, .71, 1.06, 0)
    hz = s.curve(.05, 71, .29, 110, .75, 107, 1.09, 59)
    s.rotor(hz, .39 * run, 5, core=.76)
    s.rotor(hz * 2.15, .23 * run, 11, -.32, .95)
    s.rotor(hz * 4.71, .13 * run, 26, .34)
    s.air(170, 591, .27 * run, .36)
    s.air(770, 4010, .13 * run, .59)
    s.knock(1.012, 124, .64, .06, -.28)
    s.knock(1.048, 195, .32, .04, .24)


def pressure(s):
    # The clamp closes .45 s into the lock cycle, at the crossing.
    s.knock(.008, 262, .41, .046, .33)
    valve = s.curve(.004, 0, .065, .86, .214, .52, .48, .29, 1.13, 0)
    s.air(153, 640, .46 * valve, .61)
    s.air(780, 3130, .31 * valve, .76)
    s.air(3600, 7300, .08 * valve, .64)
    s.rotor(s.curve(0, 762, .42, 427, 1., 201), .19 * valve, 43, -.38)
    s.weight(.454, 68, 1.13, .159)
    s.knock(.45, 117, .97, .062, -.39)
    s.knock(.507, 185, .78, .056, .28)
    s.knock(.579, 309, .33, .03, .35)


def deck(s, variant):
    # Rubber heel loads the metal plate before the tread rolls forward.
    hz = [109, 128, 117][variant]
    roll = [.083, .107, .068][variant]
    s.weight(.007, hz * .88, .92, .058)
    s.knock(.009, hz, .71, .064, edge=.14)
    s.knock(.027, hz * 2.3, .32, .029, edge=.2)
    s.knock(roll, hz * 1.35, .47, .04, edge=.17)
    s.air(210, 930, s.curve(0, 0, .013, .45, .06, .09, roll, .22, .21, 0))
    s.air(1230, 4300, s.curve(0, 0, .016, .117, .05, .04, roll + .036, .09, .22, 0))


def flex(s):
    bend = s.curve(0, 0, .21, .81, .29, .42, .61, 1, 1.33, 0)
    hz = s.curve(0, 68, .38, 97, .67, 82, 1.1, 63)
    s.rotor(hz, .39 * bend, 5, core=1.35)
    s.rotor(hz * 2.14, .19 * bend, 9, core=1.14)
    s.air(69, 235, .35 * bend)
    s.air(342, 847, .11 * bend * (1 + .4 * s.drift(39)))
    for t, freq in [(.04, 167), (.25, 293), (.327, 218), (.71, 106), (.875, 218)]:
        s.knock(t, freq, .34, .052, edge=.23)


def loose(s):
    for t, hz, strength in [(.005, 187, .89), (.064, 329, .61), (.111, 211, .4),
                             (.269, 185, .78), (.327, 370, .37), (.471, 214, .24)]:
        s.knock(t, hz, strength, .048, edge=.41)


def jet(s):
    s.knock(.01, 273, .53, .027, -.36)
    jetting = s.curve(.013, 0, .093, 1, .22, .6, .61, 0)
    s.air(107, 440, .48 * jetting)
    s.air(541, 3660, .24 * jetting, .58)
    s.rotor(s.curve(.01, 119, .18, 226, .61, 120), .24 * jetting, 18, .26)


def ping(s, clear=False):
    # A short glass response over a physical key. The confirmation shares
    # the second resonator with the scanner but has no scanning movement.
    s.knock(.006, 327, .8, .025, -.12)
    for at, freq, gain, pan in [(.012, 508, .62, -.18), (.085, 759, .36, .16)]:
        if clear:
            at *= 1.42
            freq *= 1.16
        t = np.maximum(s.t - at, 0)
        phase = TAU * freq * t
        modes = np.sin(phase) + .34 * np.sin(1.481 * phase) + .14 * np.sin(2.28 * phase)
        s.add(gain * modes * np.exp(-t / (.127 if clear else .081)) *
              (1 - np.exp(-t * 170)), pan)
    s.air(418, 2410, s.curve(0, 0, .023, .16, .143, .06, .33, 0), .57)
    if clear:
        s.rotor(305, s.curve(0, 0, .125, .24, .66, 0), 8, .08, .76)


def scanner(s):
    # Recurring optical sweeps until the tool releases its lock. No success
    # tone here. Only the existing post-save event plays that response.
    sweep = .5 - .5 * np.cos(TAU * s.t * 2.1)
    pulse = .45 + .55 * sweep ** 2
    s.rotor(304 + 166 * sweep, .31 * pulse, 19, -.48 + .9 * sweep, .63)
    s.rotor(628 + 131 * sweep, .21 * pulse, 23, .26 - .53 * sweep, .57)
    s.air(157, 370, .18)
    s.air(865, 2200, .16 * pulse, .37)
    s.air(2480, 6100, .065 + .018 * s.drift(24), .45)


def warning(s, urgent=False):
    # Deliberate double tap versus a tight three-stroke hazard rhythm.
    timings = [.012, .14, .265] if urgent else [.012, .221]
    for i, at in enumerate(timings):
        s.knock(at, 274 if urgent else 207, .48, .032, edge=.21)
        t = np.maximum(s.t - at, 0)
        length = .092 if urgent else .144
        env = (1 - np.exp(-t * 168)) * np.exp(-(t / length) ** 2.76)
        freq = (537 if urgent else 438) * (1 + .015 * s.drift(13))
        phase = TAU * np.cumsum(freq) / RATE
        bell = np.sin(phase) + .51 * np.sin(1.497 * phase) + .24 * np.sin(2.03 * phase)
        s.add(.54 * env * bell, .12 * (-1) ** i)
        s.air(462, 1930, env * .17, .32)


def pickup(s):
    # Small object taken in hand. Soft contact, brushed fabric, spring catch.
    s.knock(.007, 388, .51, .019, -.16, .31)
    s.knock(.027, 236, .7, .041, .13, .17)
    s.air(330, 1050, s.curve(0, 0, .026, .28, .074, .1, .19, 0), .51)
    s.air(1450, 4430, s.curve(0, 0, .047, .14, .13, .06, .239, 0), .72)
    s.knock(.112, 541, .42, .036, .24, .21)
    s.knock(.127, 711, .17, .021, .25, .18)


def spinner(s):
    # Ratchet teeth accelerate into the bearings. No completion chime.
    for i, at in enumerate([.008, .102, .18, .245, .299, .343, .379, .408, .431]):
        s.knock(at, 237 + 12 * i, .49 - i * .046, .018, -.23 + i * .057, .39)
    spool = s.curve(.025, 0, .19, .53, .57, 1, .74, .63, 1.07, 0)
    rpm = s.curve(.018, 83, .35, 149, .79, 207, 1.12, 214)
    s.rotor(rpm, spool * .36, 9, -.16, .94)
    s.rotor(2.65 * rpm, spool * .21, 14, .24, .68)
    s.air(440, 1740, spool * .16 * (1 + .19 * s.drift(34)), .6)
    s.air(2280, 4930, spool * .071, .57)


def mast(s):
    # Telescoping sections passing through the collar in succession.
    s.knock(.009, 152, .87, .062, -.24)
    s.knock(.053, 274, .47, .036, .21)
    travel = s.curve(.04, 0, .16, .97, .33, .7, .58, 1, .77, .61, 1.09, 0)
    rpm = s.curve(.04, 113, .17, 222, .45, 199, .69, 243, 1.05, 123)
    s.rotor(rpm, travel * .37, 8, -.24, .97)
    s.rotor(rpm * 3.47, travel * .16, 18, .21)
    s.air(141, 538, travel * .26)
    s.air(760, 3620, travel * .2, .61)
    for i, at in enumerate([.293, .545, .811]):
        s.knock(at, 188 + 27 * i, .49, .053, .29 - .23 * i)
        s.knock(at + .027, 316 + 33 * i, .24, .037, .34 - .21 * i)


def freight(s):
    # Load transfers through the pallet before the restraining dogs close.
    s.knock(.008, 121, .9, .095, -.44)
    s.knock(.037, 99, .87, .117, .34)
    s.weight(.028, 61, 1.39, .218)
    slide = s.curve(0, 0, .041, .95, .117, .5, .323, .29, .582, 0)
    s.air(109, 493, slide * .51)
    s.air(543, 2180, slide * .21, .58)
    s.air(2240, 5220, slide * .11, .61)
    for at, hz, pan in [(.159, 284, .29), (.191, 353, .36), (.237, 264, .34)]:
        s.knock(at, hz, .33, .059, pan)
    s.knock(.374, 161, .71, .084, -.41)
    s.knock(.411, 249, .37, .052, -.32)
    s.weight(.386, 91, .6, .106)
