# SPDX-License-Identifier: GPL-3.0-or-later
"""Soloists and percussion for Departure. Acoustic models in concert pitch."""
import math

import numpy as np

from frontier_voices import play as frontier_voice
from orchestra import RATE, TAU, body, envelope, noise, note, seconds, smooth

# Formants stay in place as fingers move and as the player changes register.
BANDS = {
    "alto": [(358, .61, .61), (905, .38, .28), (2160, .48, .14)],
    "anglais": [(305, .44, .55), (597, .34, .41), (1190, .26, .71), (2228, .28, .33)],
    "cor": [(247, .47, .57), (454, .36, .76), (825, .54, .41), (1682, .36, .21)],
    "cello": [(181, .36, .72), (291, .16, .68), (485, .32, .69),
              (935, .25, .41), (2120, .34, .67), (2930, .29, .27)],
}
# Attack, release, vibrato in cents and mechanical/breath noise.
PLAYER = {
    "alto": (.106, .229, 10.4, .038),
    "anglais": (.084, .205, 9.2, .018),
    "cor": (.189, .317, 4.8, .009),
    "cello": (.15, .283, 14., .023),
    "tenuto": (.163, .223, 6.5, .017),
}


def shape(kind, f, h, pressure):
    """Radiation of a soft and a full tone from the same instrument."""
    hz = f * h
    gain = .32 + body(hz, BANDS[kind])
    if kind == "alto":
        # The second octave opens a little as the jet speeds up.
        gain *= h ** (-2.42 + 1.08 * pressure) * (1. if h % 2 else .83)
    elif kind == "anglais":
        gain *= h ** (-1.39 + .65 * pressure) * (.82 if h % 2 == 0 else 1.)
        gain *= math.exp(-(hz / 3560) ** 2)
    elif kind == "cor":
        gain *= h ** (-.85 + .39 * pressure)
        gain *= math.exp(-(hz / (865 + 1790 * pressure)) ** 1.9)
    else:
        # Bow towards the fingerboard at low pressure.
        gain *= (.7 + .3 * abs(math.cos(h * (.62 - .32 * pressure))))
        gain *= h ** (-1.38 + .6 * pressure) * math.exp(-hz / 7160)
    return gain


def tone(rng, kind, f, cycles, drive):
    """Two phase-locked spectra per note. Open the upper partials with air or bow speed."""
    size = 2048
    harmonics = range(1, min(35, int(13200 / f) + 1))
    phases = rng.uniform(-.74, .74, len(harmonics)) - math.pi / 2
    phasors = np.exp(1j * phases) * rng.uniform(.914, 1.086, len(harmonics))
    phase = size * (cycles - np.floor(cycles))
    table = np.arange(size + 1)
    result = np.zeros_like(cycles)
    for pressure, amount in ((.14, 1-drive), (.96, drive)):
        partials = [shape(kind, f, h, pressure) for h in harmonics]
        wave = np.fft.irfft(np.r_[0, partials * phasors], n=size)
        wave *= (.598 + .105 * pressure) / np.std(wave)
        result += amount * np.interp(phase, table, np.r_[wave, wave[0]])
    return result


def solo(rng, kind, pitch, hold, strength, previous):
    attack, tail, vibrato, breath = PLAYER[kind]
    bowed = kind in ("tenuto", "cello")
    section = kind == "tenuto"
    f = 440 * 2 ** ((pitch-69)/12)
    slide = previous - pitch if previous is not None else 0
    slur = previous is not None and abs(slide) <= (7 if bowed else 4)
    attack *= rng.uniform(.89, 1.14) * (.41 if slur else 1.)
    attack = min(.62 * hold, attack)
    tail = min(tail, .54 * hold)
    t = seconds(hold + tail)
    env = envelope(t, attack, hold, tail)

    # Breathing and bow changes are independently timed. The centre of
    # pitch firms up before the vibrato starts. Relax just before release.
    depth = smooth((t - (.07 if slur else .16)) / rng.uniform(.23, .47))
    spin = TAU * t * rng.uniform(4.37, 5.56) + .62*np.sin(6*t) + rng.uniform(0, TAU)
    vib = np.sin(spin) * depth * (1 - .32*smooth((t-hold)/tail))
    bend = slide * (19 if bowed else 10) if slur else rng.uniform(-28, -8)
    cents = bend * np.exp(-2.73*t/attack) + rng.uniform(-2.3, 2.3)
    cents += vibrato * vib + 2.1*np.sin(t*9.7 + rng.uniform(0, TAU))
    if not bowed:
        cents -= (6 if kind == "anglais" else 13) * smooth((t-hold)/tail)
    phase = np.cumsum(1 + cents * math.log(2)/1200) * f/RATE
    swell = np.sin(math.pi * np.clip((t-.023)/hold, 0, 1))
    arc = .758 + .232*swell + .051*vib + .022*np.sin(t*18.5)
    if section:
        arc = (.65 + .35*np.exp(-2*t)) * (1 + .055*vib)
    drive = np.clip(strength * env * arc, 0., 1.)
    voice = "cello" if section else kind
    x = tone(rng, voice, f, phase, drive)
    if section:
        # A neighbour on the adjacent chair with a slightly later bow.
        x += .78 * tone(rng, voice, f, phase*1.0037 + .28 + .071*np.sin(13*t), drive)
        x *= .78
    if bowed:
        grain = noise(rng, len(t), 1010, 5270)
        grain *= 1 + .3*np.cos(TAU*phase)
        grain += .53 * noise(rng, len(t), 370, 1290)
    else:
        grain = noise(rng, len(t), 1020, 4570 if kind == "alto" else 2820)
        grain *= .77 + .18*np.sin(TAU*phase)
        if kind == "alto":
            grain += .32 * noise(rng, len(t), 323, 920)
    grain *= breath * (1 + (1.24 if slur else 3.74)*np.exp(-t*21))
    return (x + grain) * env * arc


def timpani(rng, pitch, hold):
    """Alternate soft mallets, easing into a last open stroke at the barline."""
    f = 440 * 2 ** ((pitch-69)/12)
    drum = seconds(1.46)
    out = np.zeros(len(drum) + round(hold * RATE))
    # Damp the inharmonic rim modes earlier than the tuned head.
    hits = round(hold * 8.8)
    for i in range(hits + 1):
        u = i / hits
        delay = rng.uniform(-.013, .013) if 0 < i < hits else 0.
        start = round((hold * (u + .176*u*(1-u)) + delay) * RATE)
        phase = TAU * drum * f * rng.uniform(.994, 1.006) - 1.75*np.exp(-41*drum)
        hit = np.zeros_like(drum)
        for ratio, weight, speed in [(1, 1., 3.7), (1.497, .63, 4.4), (2.008, .39, 5.1),
                                      (2.457, .23, 8.), (2.876, .15, 9.1), (3.61, .11, 13.)]:
            hit += weight * np.sin(ratio*phase + rng.uniform(-.3, .3)) * np.exp(-speed*drum)
        hit += .19 * noise(rng, len(drum), 150, 692) * np.exp(-28*drum)
        pressure = (.16 + .57*u*u) * (.82 if i % 2 else 1.) if i < hits else 1.
        out[start:start+len(hit)] += pressure * hit * envelope(drum, .011, .99, .47)
    return out


def play(rng, kind, pitch, hold, pressure, previous):
    if kind in PLAYER:
        return solo(rng, kind, pitch, hold, pressure, previous).astype(np.float32)
    if kind == "kettle":
        return timpani(rng, pitch, hold).astype(np.float32)
    if kind == "bows":
        return frontier_voice(rng, kind, pitch, hold, pressure, previous)
    return note(rng, kind, pitch, hold, pressure)
