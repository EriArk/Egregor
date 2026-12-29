# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline instruments for Paper Suns. No samples, MIDI device or runtime DSP.

A small bank of modal, additive and stochastic voices. Times inside instruments
are seconds. Concert pitch is A4 = 440 Hz. Every note gets its own excitation.
"""
import math

import numpy as np
from scipy import fft, signal

RATE = 44100
TAU = 2 * math.pi


def midi(name):
    letter = "C D EF G A B".index(name[0])
    return 12 * (int(name[-1]) + 1) + letter - int("b" in name) + int("#" in name)


def seconds(length):
    return np.arange(round(length * RATE)) / RATE


def smooth(x):
    u = np.clip(x, 0, 1)
    return u * u * (3 - 2 * u)


def envelope(t, attack, hold, tail):
    return smooth(t / attack) * (1 - smooth((t - hold) / tail))


def noise(rng, size, low, high):
    taps = signal.butter(2, [low, high], btype="bandpass", fs=RATE, output="sos")
    air = signal.sosfilt(taps, rng.normal(size=size))
    return air / np.std(air)


def body(hz, bands):
    """Smooth resonances. Widths are in octaves, so the body stays put as notes change."""
    return sum(weight * math.exp(-.5 * (math.log2(hz / center) / width) ** 2)
               for center, width, weight in bands)


# Instrument, strike position, string stiffness, loss and high partial damping.
STRINGS = {
    "felt": (.132, .00014, .64, .086),
    "harp": (.241, .000058, .96, .137),
    "pizz": (.284, .000085, 2.53, .29),
    "pulse": (.178, .000015, 2.82, .43),
}
BOARD = [(188, .36, .32), (445, .24, .27), (1060, .42, .21), (2480, .37, .13)]


def string(rng, kind, f, hold, strength):
    """Independent detuned piano wires, nylon harp, plucked bass and filtered pulse."""
    strike, stiffness, loss, damping = STRINGS[kind]
    felt = kind == "felt"
    synthetic = kind == "pulse"
    tail = .66 if felt else .38
    t = seconds(hold + tail)
    result = np.zeros_like(t)
    strike += rng.uniform(-.012, .012)
    loss *= (f / 270) ** .33
    # The bridge first drains the vertical mode. A slowly beating transverse
    # mode takes over. High partials vanish sooner than the soundboard ring.
    phase = TAU * f * t
    if not felt:
        phase -= (.14 if synthetic else .33) * np.exp(-t * 28)
    for h in range(1, min(22, int(15200 / f) + 1)):
        ratio = h * math.sqrt((1 + stiffness * h*h) / (1 + stiffness))
        pickup = math.sin(math.pi * h * strike) / math.sin(math.pi * strike)
        weight = pickup * h ** (-1.38 if synthetic else -1.54)
        weight *= rng.uniform(.92, 1.08) * (.71 + body(f * h, BOARD))
        weight *= math.exp(-(h - 1) * (.24 - .17 * strength))
        if synthetic:
            weight *= .15 if h % 2 == 0 else 1.
        angle = phase * ratio + rng.uniform(-.22, .22)
        mode = np.sin(angle)
        if felt:
            beats = TAU * f * ratio * rng.uniform(.00072, .00154)
            mode *= .62 + .38 * np.cos(beats * t)
            mode += .32 * np.sin(angle * .99963 + .41) * np.exp(-5.5 * t)
        speed = loss + damping * (h - 1) ** 1.45
        result += weight * mode * np.exp(-speed * t)
    attack = .007 if felt else .014 if synthetic else .0036
    if not synthetic:
        # Damp hammer, nail, or finger touching the string.
        grain = noise(rng, len(t), 310 if felt else 670, 2400 if felt else 5270)
        result += grain * (.073 if felt else .09) * np.exp(-t * 65)
        result += .19 * np.sin(TAU * rng.uniform(94, 128) * t) * np.exp(-t * 51)
    return result * envelope(t, attack, hold, tail)


def mallet(rng, kind, f, hold, strength):
    # A hollow wood bar has the octave + two octaves near its first overtone.
    if kind == "wood":
        partials = [(1, 1, 3.9), (3.97, .29, 9), (9.35, .11, 21), (14.4, .06, 43)]
        strike, tail = .003, .21
    else:
        partials = [(1, 1, .86), (2.007, .35, 1.24), (3.015, .11, 2), (4.16, .052, 2.6),
                    (5.408, .086, 1.49), (7.019, .05, 3.2)]
        strike, tail = .023, 1.15
    t = seconds(hold + tail)
    result = np.zeros_like(t)
    for h, amp, rate in partials:
        if f * h >= 15000:
            break
        angle = TAU * f * h * t + rng.uniform(0, TAU)
        wobble = .78 + .22 * np.cos(TAU * rng.uniform(.35, 1.4) * t)
        result += amp * wobble * np.sin(angle) * np.exp(-rate * t)
    if kind == "wood":
        result += .081 * noise(rng, len(t), 1150, 4100) * np.exp(-64 * t)
    return result * envelope(t, strike, hold, tail)


# Attack, release, cents of vibrato, aspiration and low harmonic spectrum.
WINDS = {
    "horn": (.163, .39, 6, .009, [1, .79, .52, .31, .25, .19, .145, .097, .081, .06, .045]),
    "reed": (.085, .185, 10, .021, [1, .22, .54, .13, .29, .071, .192, .052, .104, .03, .064]),
    "flute": (.133, .32, 12, .041, [1, .31, .095, .051, .022, .018]),
    "cello": (.182, .398, 14, .018, [1, .86, .66, .49, .33, .28, .26, .19, .17, .13, .13, .09,
                                       .077, .068, .06, .058, .043]),
}


def solo(rng, kind, f, hold, strength):
    """Breath and bow follow the player, with a delayed, wandering vibrato."""
    attack, tail, cents, hiss, weights = WINDS[kind]
    t = seconds(hold + tail)
    length = min(attack, .67 * hold)
    sweep = envelope(t, length, hold, tail)
    vibrato = np.sin(TAU * rng.uniform(4.47, 5.38) * t + .53 * np.sin(6 * t))
    deviation = (-rng.uniform(9, 22) * np.exp(-t / length * 3)
                 + cents * vibrato * smooth((t - .126) / .45)
                 + 2 * np.sin(9 * t) + rng.uniform(-2.4, 2.4))
    phase = (TAU * f / RATE) * np.cumsum(1 + deviation * math.log(2) / 1200)
    pressure = sweep * (.85 + .11 * np.sin(t * 3.84) + .04 * vibrato)
    result = np.zeros_like(t)
    for h, amp in enumerate(weights, 1):
        hz = h * f
        if hz > 14700:
            break
        if kind == "cello":
            amp *= .41 + body(hz, [(228, .34, .8), (465, .19, .64),
                                   (904, .27, .43), (2410, .45, .51)])
        if kind == "reed":
            amp *= .68 + body(hz, [(556, .57, .29), (1450, .31, .64)])
        if kind == "horn":
            amp *= (.77 + body(hz, [(482, .71, .38)])) * math.exp(-hz / 4920)
        # Brightness opens with pressure instead of scaling a static waveform.
        colour = (.16 + .84 * pressure * strength) ** (min(5, h-1) * .28)
        breath = vibrato * .032 * h
        result += amp * colour * np.sin(h * phase + breath + rng.uniform(-.56, .56))
    grain = noise(rng, len(t), 1080, 4970 if kind != "cello" else 3260)
    result += hiss * grain * (1 + 2.2 * np.exp(-t * 17))
    return result * sweep * (.71 + .29 * pressure)


BED = {
    "bows": [(195, .52, .65), (490, .44, .69), (947, .31, .51), (2140, .55, .57)],
    "vowel": [(422, .32, 1), (849, .19, .57), (2690, .26, .105)],
    "halo": [(318, .67, .56), (1060, .42, .32), (3300, .37, .13)],
}


def ensemble(rng, kind, f, hold, strength):
    """A desk of players with slightly different pitch and bow speeds.

    Synthesize narrow Gaussian bands around harmonic centres. The instrument
    body, widening overtones and a separate transient follow each note.
    """
    attack, tail, spread, falloff = {
        "bows": (.49, .84, .0043, .94),
        "vowel": (.83, 1.18, .0057, .86),
        "halo": (1.12, 1.69, .0033, 1.51),
    }[kind]
    t = seconds(hold + tail)
    size = fft.next_fast_len(len(t))
    spectrum = np.zeros(size // 2 + 1, dtype=np.complex64)
    f *= rng.uniform(.9987, 1.0013)
    for harmonic in range(1, min(36, int(13700 / f) + 1)):
        hz = f * harmonic
        width = 1.16 + spread * hz * (1 + .013 * harmonic)
        first = max(1, int((hz - 4 * width) * size / RATE))
        last = int((hz + 4 * width) * size / RATE) + 1
        band = np.arange(first, last) * RATE / size
        amp = (.14 + body(hz, BED[kind])) * harmonic ** -falloff
        if kind == "halo" and harmonic % 2 == 0:
            amp *= .24
        amp *= strength ** (harmonic * .084)
        cloud = np.exp(-.5 * ((band - hz) / width) ** 2) / math.sqrt(width)
        spectrum[first:last] += amp * cloud * np.exp(1j * rng.random(len(band)) * TAU)
    result = fft.irfft(spectrum, n=size)[:len(t)]
    result *= .53 / np.std(result)
    if kind == "bows":
        result += .013 * noise(rng, len(t), 960, 6300)
    swell = .85 + .15 * np.sin(t * TAU / (hold + .4) - 1.4)
    return result * swell * envelope(t, min(.7 * hold, attack), hold, tail)


def percussion(rng, kind, f, hold, strength):
    if kind == "brush":
        t = seconds(.208)
        grain = noise(rng, len(t), 4450, 10960)
        return grain * envelope(t, .023, .035, .17) * np.exp(-8 * t)
    if kind == "air":
        t = seconds(hold + .63)
        grain = noise(rng, len(t), 1680, 8420)
        return grain * envelope(t, hold, hold, .63) ** 2
    # A low, soft beater. Tuned membrane plus a much shorter second mode.
    t = seconds(1.33)
    phase = TAU * f * t - 2.56 * np.exp(-30 * t)
    result = np.sin(phase) * np.exp(-5.75 * t)
    result += .52 * np.sin(phase * 1.568) * np.exp(-9.2 * t)
    result += .26 * np.sin(phase * 2.146) * np.exp(-11 * t)
    result += .17 * noise(rng, len(t), 168, 820) * np.exp(-32 * t)
    return result * envelope(t, .005, .82, .51)


def note(rng, kind, pitch, hold, strength):
    hz = 440 * 2 ** ((pitch - 69) / 12) * rng.uniform(.99941, 1.00059)
    if kind in STRINGS:
        instrument = string
    elif kind in WINDS:
        instrument = solo
    elif kind in BED:
        instrument = ensemble
    elif kind in ("glass", "wood"):
        instrument = mallet
    elif kind in ("brush", "drum", "air"):
        instrument = percussion
    else:
        raise ValueError(kind)
    return instrument(rng, kind, hz, hold, strength).astype(np.float32)
