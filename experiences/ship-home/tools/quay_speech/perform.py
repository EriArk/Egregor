#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Close little voices for the quay. Render a mono bank without any recordings."""
import argparse
from pathlib import Path
import wave

import numpy as np
from scipy import signal

RATE = 48000
TAU = 2*np.pi
# In milliseconds. Each motion has its own shape and room to decay.
MS = [190, 132, 225, 268, 224, 150, 246]
MOTIONS = ("round", "tap", "curl", "chuckle", "hum", "tip", "wonder")

# Fundamental, tract scale, open quotient, breath, roughness, favoured open
# and narrow postures. The ratios of the formants differ even at equal F0.
PEOPLE = [
    ("botanist",     253, 1.10, .75, .067, .022, "oa", "ee"),
    ("fitter",       164,  .94, .65, .035, .105, "uh", "o"),
    ("cartographer", 205, 1.04, .69, .041, .047, "e",  "u"),
    ("baker",        187,  .97, .76, .049, .054, "aa", "oa"),
    ("courier",      282, 1.15, .66, .046, .032, "ae", "ee"),
    ("astronomer",   226, 1.01, .79, .078, .038, "oo", "e"),
]

# Oral resonances (Hz) and coupling to the nose. These are positions on a
# continuous path, never phoneme labels chosen from the displayed words.
MOUTH = {
    "m":  (294, 1150, 2250, .94),
    "n":  (327, 1620, 2550, .79),
    "u":  (382,  924, 2400, .25),
    "o":  (478, 1010, 2520, .16),
    "oo": (388, 1220, 2390, .44),
    "oa": (609, 1140, 2510, .12),
    "uh": (535, 1390, 2450, .26),
    "aa": (812, 1290, 2560, .07),
    "ae": (705, 1870, 2740, .11),
    "e":  (516, 1890, 2570, .16),
    "ee": (361, 2220, 2910, .21),
}


def smooth(t):
    u = np.clip(t, 0, 1)
    return u*u*(3 - 2*u)


def outline(t, points):
    """Ease through score knots without sharpening the corners."""
    anchors, values = np.array(points).T
    i = np.clip(np.searchsorted(anchors, t, side="right") - 1, 0, len(points)-2)
    u = smooth((t - anchors[i]) / (anchors[i+1] - anchors[i]))
    return values[i] + u*(values[i+1] - values[i])


def gesture(kind, wide, narrow):
    # Pitch in semitones, pressure and three or four vocal tract poses.
    return {
        "round": (
            [(0, -2.2), (.28, .4), (.49, 1.7), (.92, -.7), (1, -2.1)],
            [(0, 0), (.19, .68), (.41, 1), (.72, .81), (1, 0)],
            [(0, "m"), (.2, "m"), (.48, wide), (1, "oo")]),
        "tap": (
            [(0, -.7), (.21, 2.5), (.73, -.7), (1, -1.8)],
            [(0, 0), (.175, .96), (.48, .83), (.85, .24), (1, 0)],
            [(0, "u"), (.18, wide), (.7, narrow), (1, "m")]),
        "curl": (
            [(0, -1), (.31, -1.55), (.54, 2.45), (.72, 2.85), (1, .3)],
            [(0, 0), (.13, .71), (.39, .59), (.65, 1), (1, 0)],
            [(0, "n"), (.29, narrow), (.64, wide), (1, "u")]),
        "chuckle": (
            [(0, -.4), (.14, 2.9), (.43, -.75), (.61, 1.8), (.95, -2.3), (1, -2.7)],
            [(0, 0), (.17, 1), (.4, .11), (.6, .88), (.83, .44), (1, 0)],
            [(0, narrow), (.22, wide), (.41, "u"), (.64, wide), (1, "m")]),
        "hum": (
            [(0, -.7), (.24, .86), (.58, -.65), (1, -3.85)],
            [(0, 0), (.2, .89), (.53, .95), (.82, .37), (1, 0)],
            [(0, narrow), (.26, "oo"), (.52, "m"), (1, "n")]),
        "tip": (
            [(0, -2.35), (.32, .8), (.73, 2.2), (1, 1.36)],
            [(0, 0), (.26, 1), (.63, .78), (1, 0)],
            [(0, "n"), (.22, narrow), (.54, "e"), (1, "n")]),
        "wonder": (
            [(0, -1.5), (.27, -2.4), (.48, -1.5), (.8, 3.95), (1, 3.15)],
            [(0, 0), (.13, .52), (.47, .93), (.69, .85), (1, 0)],
            [(0, "m"), (.37, wide), (.73, narrow), (1, "oo")]),
    }[kind]


def air(rng, t, lo, hi):
    filt = signal.butter(2, [lo, hi], fs=RATE, output="sos", btype="bandpass")
    grain = signal.sosfilt(filt, rng.normal(size=len(t)))
    return grain / np.std(grain)


def larynx(rng, t, f0, opening, rough, breath, pressure):
    """Asymmetric glottal flow, a faster closure and air between pulses."""
    flutter = rng.uniform(4.2, 6.8)
    drift = .01*np.sin(TAU*flutter*t + 1.7) + .004*np.sin(TAU*11.3*t)
    marks = np.arange(0., t[-1]+.004, .004)
    jitter = np.interp(t, marks, rng.normal(0, .005 + .041*rough, len(marks)))
    cycles = np.cumsum(f0 * (1 + drift + jitter)) / RATE
    phase = cycles % 1.
    shut = opening + .055*(1 - pressure) + .017*np.sin(TAU*8.1*t)
    crest = shut * (.697 + .014*np.sin(39*t))
    # The folds open gently. The shorter, steeper return at closure
    # supplies the harmonics that feed the changing vocal tract.
    up = np.minimum(phase/crest, 1.)
    down = np.clip((phase-crest)/(shut-crest), 0., 1.)
    flow = .5*(np.cos(np.pi*down) - np.cos(np.pi*up))
    pulse = np.diff(flow, prepend=0.) * (RATE / f0) * .27
    shimmer = np.interp(t, marks, rng.normal(0, .033, len(marks)))
    pulse *= 1 + shimmer + rough*(np.cos(np.pi*cycles) + .6*np.sin(134*t))
    leak = breath*air(rng, t, 640, 6310) * (.37 + 1.34*flow)
    return pulse + leak, flow


def mouth(source, u, poses, scale):
    """Move four damped resonances and a nasal branch as the lips part."""
    times = np.array([at for at, _ in poses])
    positions = np.array([MOUTH[key] for _, key in poses])
    pose = np.array([outline(u, list(zip(times, column))) for column in positions.T])
    nose = pose[3]
    # A brief open nostril reinforces the fundamental and damps the
    # tone above it. Impose the oral formants with moving pole pairs.
    b, a = signal.iirnotch(920*scale, 1.65, fs=RATE)
    src = source*(1 - nose) + signal.lfilter(b, a, source)*nose
    sound = .155 * src
    for centre, width, amp in [
        (pose[0], 112, 1.10), (pose[1], 149, .71), (pose[2], 237, .44),
        (3360 + .4*pose[0], 402, .28),
    ]:
        # Two overlapping responses remain in flight during each change of
        # aperture. The source is continuous across all the filter knots.
        current = centre * scale
        branch = np.zeros_like(u)
        knots = np.linspace(0, len(u)-1, 16).astype(int)
        old = None
        for i, k in enumerate(knots):
            hz = current[k]
            b, a = signal.iirpeak(hz, hz / width, fs=RATE)
            new = signal.lfilter(b, a, src)
            if i:
                segment = slice(knots[i-1], k+1)
                weight = smooth(np.linspace(0., 1., k-knots[i-1]+1))
                branch[segment] = old[segment]*(1-weight) + new[segment]*weight
            old = new
        sound += amp*branch
    b, a = signal.iirpeak(315*scale, 1.95, fs=RATE)
    return sound*(1 - .64*nose) + .47*nose*signal.lfilter(b, a, source)


def take(person, index):
    rng = np.random.default_rng(740300 + 100*person + index)
    _, root, scale, opening, breath, rough, wide, narrow = PEOPLE[person]
    kind = MOTIONS[index]
    melody, effort, poses = gesture(kind, wide, narrow)
    t = np.arange(MS[index] * (RATE//1000)) / RATE
    u = t / t[-1]
    # Each throat turns towards the vowel at a slightly different time.
    warp = u + (.019*np.sin(2.1*person + index) + rng.uniform(-.017, .017))*np.sin(np.pi*u)
    pressure = outline(warp, effort)
    pitch = outline(warp, melody) * (.77 + .055*person)
    f0 = root * 2**((pitch + rng.uniform(-.32, .32))/12)
    src, flow = larynx(rng, t, f0, opening, rough, breath, pressure)
    if kind == "curl" or (person == 1 and kind == "round"):
        # A short flutter of the tongue breaks just the front of the note.
        src *= 1 - .58*np.exp(-((u-.24)/.17)**2)*(.5 + .5*np.cos(TAU*32*t))
    # A breath on the lip and a soft tongue release excite the same cavity.
    puff = np.exp(-((t-.019)/.011)**2)
    edge = .165 if kind in ("tap", "tip") else .048
    src += edge*air(rng, t, 470, 3910)*puff
    sound = mouth(src, warp, poses, scale) * pressure
    sigh = air(rng, t, 860, 4820)
    sound += .132*breath*sigh*(puff + .7*np.exp(-((u-.79)/.16)**2))*(.7 + flow)
    if kind == "chuckle":
        sound += .015*sigh*np.exp(-((u-.412)/.07)**2)
    # A close, damp surface. A pair of very small reflections round out
    # the body without leaving a room tail after a stop or a reveal skip.
    for ms, gain in [(4.8, .105), (8.3, -.066)]:
        frames = round(ms*RATE/1000)
        sound[frames:] += gain*sound[:-frames]
    sound = signal.sosfilt(signal.butter(2, [83, 6900], btype="bandpass", fs=RATE, output="sos"), sound)
    sound = signal.resample_poly(sound, 1, 2)
    end = np.arange(len(sound))
    sound *= smooth(end/148) * smooth(end[::-1]/285)
    # Quiet gestures keep their natural relative level. Round only the
    # largest excursions before 16-bit delivery.
    db = [-18.5, -19., -18.7, -19., -20., -19.3, -18.7][index]
    sound *= 10**(db/20) / np.sqrt(np.mean(sound**2))
    return .61 * np.tanh(sound/.61)


def bank():
    return np.concatenate([take(p, i) for p in range(len(PEOPLE)) for i in range(len(MS))])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    out = parser.parse_args().directory
    out.mkdir(exist_ok=True, parents=True)
    result = bank()
    with wave.open(str(out / "quay.wav"), "wb") as file:
        file.setparams((1, 2, RATE//2, 0, "NONE", "PCM"))
        file.writeframes(np.rint(32767 * result).astype("<i2").tobytes())
    print(f"{len(PEOPLE)} voices · {len(MS)} poses · {len(result)} frames · {20*np.log10(abs(result).max()):.1f} dBFS")
