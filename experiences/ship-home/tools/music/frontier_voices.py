# SPDX-License-Identifier: GPL-3.0-or-later
"""Small acoustic group for the two additional Paper Suns parts.

Offline only. Modes are excited independently on each stroke, with the
cabinet, bell and bridge resonances fixed as the musician changes pitch.
"""
import math

import numpy as np

from orchestra import RATE, TAU, body, ensemble, envelope, noise, seconds, smooth

CEDAR = [(106, .16, .79), (204, .25, .86), (381, .22, .54),
         (715, .33, .47), (1270, .36, .25), (2450, .4, .17)]
UPRIGHT = [(91, .34, .71), (183, .27, .82), (294, .42, .75), (681, .36, .34)]
VIOLA = [(246, .19, .83), (417, .21, .76), (596, .19, .55),
         (874, .29, .49), (1740, .34, .28), (2680, .26, .34)]
BELL = [(294, .59, .52), (645, .37, .78), (1050, .32, .43), (1980, .34, .16)]


def plucked(rng, kind, f, hold, pressure):
    """Two planes of vibration, finger release, then damping by the hand."""
    bass = kind == "bass"
    harmonic = kind == "harmonic"
    t = seconds(hold + (.23 if bass else .44))
    lift = rng.uniform(.19, .25) if bass else rng.uniform(.121, .181)
    bend = (.57 if bass else .39) * pressure
    phase = TAU * f * t - bend * np.exp(-t * 23)
    if not bass:
        phase += .034 * np.sin(TAU * t * rng.uniform(4., 5.1)) * smooth((t-.24) / .28)
    stiffness = .000116 if bass else .000034
    wood = UPRIGHT if bass else CEDAR
    loss = (3.3 if bass else 1.12) * (f / 232.) ** .29
    depth = .57 if bass else .47
    x = np.zeros_like(t)
    for h in range(1, min(29, int(13200 / f) + 1)):
        ratio = h * math.sqrt((1 + stiffness * h*h) / (1 + stiffness))
        comb = math.sin(math.pi * h * lift) / math.sin(math.pi * lift)
        weight = comb * h**-1.42 * (.39 + body(ratio * f, wood))
        weight *= math.exp(-(h - 1) * (.285 - .2 * pressure + .41 * harmonic))
        weight *= rng.uniform(.93, 1.07)
        theta = ratio * phase + rng.uniform(-.32, .32)
        # The bridge drains the vertical mode first. The after-ring of the
        # horizontal mode beats slowly against it as the finger comes away.
        ring = loss + .21 * (h - 1)**1.28
        motion = np.sin(theta) * depth * np.exp(-t * ring * 1.74)
        motion += (1-depth) * np.sin(theta * 1.00133 + .27) * np.exp(-t * ring * .74)
        x += weight * motion
    for hz, gain in ((99., .186), (197., .131), (371., .076)):
        x += gain * np.sin(TAU * hz * t) * np.exp(-t * hz * .23)
    touch = noise(rng, len(t), 345 if bass else 650, 1730 if bass else 4590)
    x += (.109 if bass else .064) * pressure * touch * np.exp(-t * (43 if bass else 77))
    return x * envelope(t, .009 if bass else .005, hold, .21 if bass else .43)


def sustained(rng, kind, f, hold, pressure, interval):
    """Lip, mute or bow. Connect small intervals, breathe before leaps."""
    horn = kind == "flugel"
    short = kind == "spiccato"
    tied = interval is not None and abs(interval) <= 4 and not short
    attack = .04 if short else .048 if tied else rng.uniform(.093, .145)
    release = .135 if short else min(.274, hold * .49)
    t = seconds(hold + release)
    env = envelope(t, min(.63 * hold, attack), hold, release)
    roll = rng.uniform(4.54, 5.47)
    centre = rng.uniform(-2.5, 2.5)
    vibrato = np.sin(TAU * roll * t + .29 * np.sin(7.61 * t) + rng.uniform(-1., 1.))
    vibrato *= smooth((t - .105) / .31)
    scoop = interval * 11. if tied else rng.uniform(-28., -10.)
    cents = centre + scoop * np.exp(-t / attack * 2.5) + 2.2 * np.sin(11.4 * t)
    cents += vibrato * (5.2 if horn else 11.8)
    if horn:
        cents -= 9 * smooth((t - hold) / release)
    phase = TAU * f / RATE * np.cumsum(1 + math.log(2) / 1200 * cents)
    # Blowing harder opens the bell. On the viola the bow speed rises
    # through the stroke, then relaxes as the next note approaches.
    swell = .82 + .18 * np.sin(math.pi * np.minimum(1, t / hold))
    if short:
        swell = np.exp(-3.45 * t) * (1 + .27 * np.exp(-23 * t))
    breath = env * swell * (1 + .037 * vibrato)
    shade = (.23 + .77 * pressure * breath)
    x = np.zeros_like(t)
    for h in range(1, 13 if horn else 21):
        hz = h * f
        if hz > 12600:
            break
        if horn:
            gain = (.48 + body(hz, BELL)) * h**-.74 * math.exp(-(hz / 2340)**1.51)
        else:
            gain = (.32 + body(hz, UPRIGHT if short else VIOLA)) * h**-.9
            gain *= .69 + .31 * abs(math.cos(math.pi * h * .127))
        gain *= rng.uniform(.93, 1.07)
        colour = shade ** (.255 * min(h-1, 7))
        x += gain * colour * np.sin(h * phase + rng.uniform(-.63, .63))
    grit = noise(rng, len(t), 755 if horn else 906, 2540 if horn else 4390)
    x += grit * (.011 if horn else .024) * (1 + (1 if tied else 2.8) * np.exp(-t * 24))
    return x * breath


def play(rng, kind, pitch, hold, pressure, previous):
    f = 440 * 2 ** ((pitch-69) / 12) * rng.uniform(.9994, 1.0006)
    if kind in ("nylon", "harmonic", "bass"):
        x = plucked(rng, kind, f, hold, pressure)
    elif kind in ("viola", "spiccato", "flugel"):
        x = sustained(rng, kind, f, hold, pressure, None if previous is None else previous - pitch)
    elif kind == "bows":
        # Existing string section, shorter releases on moving parts.
        x = ensemble(rng, kind, f, hold, pressure)
        if hold < 2:
            x *= 1 - smooth((np.arange(len(x)) / RATE - hold) / min(.54, hold * .88))
    elif kind == "sweep":
        # A wire brush makes an oval on the head. A small forward stroke
        # catches at the far side, then melts back into the longer sweep.
        t = seconds(hold + .2)
        x = noise(rng, len(t), 1070, 5330) * envelope(t, .232, hold, .2) ** 2
        x += noise(rng, len(t), 4570, 9460) * .47 * np.exp(-((t-.25) / .061)**2)
        x += noise(rng, len(t), 195, 376) * .55 * np.exp(-((t-.27) / .046)**2)
    elif kind == "shift":
        t = seconds(hold + .047)
        x = noise(rng, len(t), 738, 2530) * envelope(t, .043, hold, .047)
        x *= .75 + .25 * np.cos(TAU * (49*t + 93*t*t))
    else:
        raise ValueError(kind)
    return x.astype(np.float32)
