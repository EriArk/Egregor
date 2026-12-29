#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Play the two 48-bar arrangements to seamless stereo Vorbis."""
import argparse
import math
from pathlib import Path
import subprocess

import numpy as np
from scipy import signal

from frontier import BARS, SCORES, TITLES
from frontier_voices import play
from orchestra import RATE, smooth
from render import FFMPEG, RAW, band, meter, room
from suite import BAR, QUAVER

FRAMES = round(RATE * BARS * BAR * QUAVER)
# Leave room for the quieter trades and the carriage glide before deck gain.
TARGET = {"cedar_and_thread": -22.4, "windows_in_motion": -21.6}
# The two arches crest on different bars. The last pickup at the seam
# leads back into the first downbeat without a change of tempo.
SHAPE = [
    .76, .81, .89, .71, .75, .79, .89, .69,
    .81, .89, .95, .83, .93, 1., .95, .72,
    .63, .73, .79, .72, .83, .76, .65, .53,
    .72, .83, .89, .76, .78, .86, .9, .74,
    .84, .92, .99, .86, .96, 1., 1.03, .77,
    .66, .71, .79, .75, .78, .73, .63, .58,
]


def timber(side):
    """Tighter, warmer reflections from the woodwork in the small room."""
    rng = np.random.default_rng(972 + side)
    t = np.arange(2 * RATE) / RATE
    response = np.zeros(len(t))
    for lo, hi, level, decay in ((141, 1564, 1., 1.95), (1250, 6550, .73, 1.03)):
        diffuse = rng.normal(size=len(t)) * smooth((t-.01)/.039) * np.exp(-6.91*t/decay)
        response += level * band(diffuse / np.linalg.norm(diffuse), lo, hi)
    for delay, gain in ((7, .37), (13, -.31), (17, .22), (23, -.19), (35, .16), (49, .18)):
        response[round((delay + rng.uniform(-2, 2)) * RATE / 1000)] += gain
    return band(response, 117, 8540)


class Mix:
    def __init__(self, name):
        self.rng = np.random.default_rng(60825 if name == "cedar_and_thread" else 60826)
        self.room = timber if name == "cedar_and_thread" else room
        self.stereo = np.zeros((FRAMES, 2), dtype=np.float32)
        self.send = np.zeros(FRAMES, dtype=np.float32)
        self.count = 0

    def play(self, kind, bar, at, pitch, beats, level, pan, wet, previous=None):
        rng = self.rng
        # The low instruments lean into the downbeat. The soloists stay a
        # fraction behind them. Keep the same 68 ms lead-in as Paper Suns.
        delay = -.007 if kind in ("bass", "spiccato") else .012 if previous else 0.
        delay += rng.uniform(-.01, .01) + .011 * math.sin((bar * BAR + at) * math.pi / 6)
        frame = round((.068 + (bar * BAR + at) * QUAVER + delay) * RATE) % FRAMES
        strength = SHAPE[bar] * rng.uniform(.945, 1.055)
        pressure = min(1., .32 + .35 * strength + .62 * level)
        wave = play(rng, kind, pitch, beats * QUAVER, pressure, previous)
        wave *= level * strength
        theta = (1 + pan + rng.uniform(-.037, .037)) * math.pi / 4
        self.count += 1
        while len(wave):
            n = min(len(wave), FRAMES-frame)
            self.stereo[frame:frame+n, 0] += wave[:n] * math.cos(theta)
            self.stereo[frame:frame+n, 1] += wave[:n] * math.sin(theta)
            self.send[frame:frame+n] += wave[:n] * wet
            frame, wave = 0, wave[n:]

    def finish(self):
        # Wrap notes, reflections, filter history and the level rider. No
        # duplicated pickup, zero padding, abrupt release or fade at the join.
        for side in (0, 1):
            tail = signal.oaconvolve(self.send, self.room(side))
            self.stereo[:, side] += .86 * tail[:FRAMES]
            self.stereo[:len(tail)-FRAMES, side] += .86 * tail[FRAMES:]
        audio = band(np.pad(self.stereo, ((RATE, 0), (0, 0)), mode="wrap"), 35, 15000)
        difference = (audio[:, 0] - audio[:, 1]) * .5
        bass = signal.sosfilt(signal.butter(2, 134, fs=RATE, output="sos"), difference)
        audio[:, 0] -= bass
        audio[:, 1] += bass
        audio = audio[RATE:]
        block = RATE // 50
        energy = np.mean(audio.reshape(-1, block * 2)**2, axis=1)
        window = signal.windows.gaussian(101, 17)
        power = np.convolve(np.pad(energy, 50, mode="wrap"), window/window.sum(), mode="valid")
        gain = (1 + power / np.median(power)) ** -.176
        ride = np.interp(np.arange(FRAMES) / block, np.arange(len(gain)) + .5, gain, period=len(gain))
        audio *= ride[:, None]
        # Put the codec boundary at a quiet crossing within 3 ms of beat one.
        radius = round(.003 * RATE)
        cut = min(range(-radius, radius), key=lambda i: abs(audio[i]).max())
        return np.roll(audio, -cut, axis=0)


def render(name, directory):
    print("Playing", TITLES[name], flush=True)
    mix = Mix(name)
    SCORES[name](mix)
    audio = mix.finish()
    audio *= 10 ** ((TARGET[name] - meter(audio)[0]) / 20)
    # Soft knee on isolated peaks. No processing on the game audio thread.
    peaks = abs(audio) > .43
    audio[peaks] = np.sign(audio[peaks]) * (.43 + .17 * np.tanh((abs(audio[peaks]) - .43) / .17))
    path = directory / (name + ".ogg")
    # An eighth of a second per Ogg page keeps random-access pre-roll
    # short when the player joins an arrangement several bars in.
    args = FFMPEG + RAW + ["-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "3.5",
        "-page_duration", "125000",
        "-threads", "1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
        "-metadata", "title=" + TITLES[name], "-metadata", "license=GPL-3.0-or-later", "-y", str(path)]
    subprocess.run(args, input=audio.astype("<f4", copy=False).tobytes(), stderr=subprocess.PIPE, check=True)
    loudness, span, peak = meter(path)
    print(f"{name} · {mix.count} strokes · {path.stat().st_size:,} bytes · {loudness} LUFS · "
          f"{span} LU range · {peak} dBTP · {100*peaks.mean():.3f}% rounded", flush=True)
    if abs(loudness - TARGET[name]) > .4 or peak > -3.5:
        raise ValueError(f"Check encoded level of {path}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--only", choices=SCORES)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    for track in [args.only] if args.only else SCORES:
        render(track, args.output)
