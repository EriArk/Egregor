#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Render one Paper Suns arrangement at a time to local stereo Vorbis files."""
import argparse
from math import cos, pi, sin
from pathlib import Path
import re
import subprocess

import numpy as np
from scipy import signal

from orchestra import RATE, note, smooth
from suite import LENGTH, QUAVER, SCORES, TITLES

TARGET = -19.2
FRAMES = round(RATE * LENGTH)
FFMPEG = ["ffmpeg", "-hide_banner", "-loglevel", "info", "-nostdin", "-nostats",
          "-threads", "1", "-filter_threads", "1"]
RAW = ["-f", "f32le", "-ac", "2", "-ar", str(RATE), "-i", "-"]


def band(x, lo, hi):
    sos = signal.butter(2, [lo, hi], btype="bandpass", output="sos", fs=RATE)
    return signal.sosfilt(sos, x, axis=0).astype(np.float32)


def room(channel):
    """Early lateral reflections and an increasingly dark, diffuse hall."""
    rng = np.random.default_rng(7130 + channel)
    t = np.arange(RATE * 5) / RATE
    response = np.zeros(len(t))
    for decay, level, low, high in [(4.36, .86, 198, 1340), (2.67, .76, 1060, 3820),
                                    (1.28, .57, 3520, 8650)]:
        diffuse = rng.normal(size=len(t)) * smooth((t - .023) / .064) * np.exp(-6.91 * t / decay)
        response += band(diffuse * (level / np.linalg.norm(diffuse)), low, high)
    for ms, gain in [(13, .27), (19, -.23), (29, .19), (41, .16), (56, -.146), (72, .113)]:
        response[round(RATE * (ms + rng.uniform(-3, 3)) / 1000)] += gain
    return band(response, 142, 12100)


class Mix:
    def __init__(self, seed):
        self.rng = np.random.default_rng(seed)
        self.stereo = np.zeros((FRAMES, 2), dtype=np.float32)
        self.send = np.zeros(FRAMES, dtype=np.float32)
        self.count = 0

    def add(self, kind, at, pitch, duration, level, pan, wet=.35, echo=0.):
        # The drums hold time. The other players breathe on either side.
        rng = self.rng
        jitter = .004 if kind in ("pulse", "drum") else .014
        offset = round((.068 + at * QUAVER + rng.uniform(-jitter, jitter)) * RATE)
        level *= rng.uniform(.938, 1.061)
        pan += rng.uniform(-.042, .042)
        data = note(rng, kind, pitch, duration * QUAVER, min(1., .48 + level * 1.12))
        data *= level
        self.count += 1
        if offset < 0:
            data = data[-offset:]
            offset = 0
        self.place(data, offset, pan, wet)
        if echo:
            # Two- and three-quaver echoes cross the field.
            reflection = band(data, 275, 4980)
            for delay, gain, position in [(2, .78, -.48), (3, .52, .5), (5, .31, -.33), (8, .19, .38)]:
                self.place(reflection * (echo * gain), offset + round(delay * QUAVER * RATE),
                           position, .59)

    def place(self, data, offset, pan, wet):
        if offset >= FRAMES:
            return
        data = data[:FRAMES-offset]
        out = slice(offset, offset + len(data))
        angle = pi * (1 + pan) / 4
        self.stereo[out, 0] += data * cos(angle)
        self.stereo[out, 1] += data * sin(angle)
        self.send[out] += data * wet

    def finish(self):
        for ch in (0, 1):
            reflections = signal.oaconvolve(self.send, room(ch))[:FRAMES]
            self.stereo[:, ch] += .79 * reflections
        audio = band(self.stereo, 33, 16100)
        # Anchor the low end in the middle. Keep the note attacks and the
        # moving upper reflections intact when folding to one speaker.
        side = .5 * (audio[:, 0] - audio[:, 1])
        bass = signal.sosfilt(signal.butter(2, 126, fs=RATE, output="sos"), side)
        audio[:, 0] -= bass
        audio[:, 1] += bass
        # A gentle ride over the bigger swells. A long window keeps the
        # compressor from following individual drum or hammer transients.
        block = RATE // 50
        energy = np.mean(audio.reshape(-1, block * 2) ** 2, axis=1)
        window = signal.windows.gaussian(81, 13)
        power = np.convolve(energy, window / window.sum(), mode="same")
        gain = (1 + power / np.median(power)) ** -.221
        ride = np.interp(np.arange(len(audio)) / block, np.arange(len(gain)) + .5, gain)
        audio *= ride[:, None]
        # The final bar rings into the tail. No loops or padded silence.
        audio[:2205] *= smooth(np.linspace(0, 1, 2205))[:, None]
        audio[-RATE*3:] *= smooth(np.linspace(1, 0, RATE*3))[:, None]
        return audio


def meter(source):
    samples = None
    if isinstance(source, Path):
        args = ["-i", str(source)]
    else:
        args = RAW
        samples = source.astype("<f4", copy=False).tobytes()
    proc = subprocess.run(FFMPEG + args + ["-af", "ebur128=peak=true:framelog=verbose",
                          "-threads", "1", "-f", "null", "-"],
                          input=samples, stderr=subprocess.PIPE, check=True)
    summary = proc.stderr.decode().split("Summary:")[-1]
    return tuple(float(re.search(rf"{key}:\s+(-?[.0-9]+)", summary)[1])
                 for key in ("I", "LRA", "Peak"))


def render(name, directory):
    out = directory / (name + ".ogg")
    mix = Mix(205712 + list(SCORES).index(name))
    print(f"Playing {TITLES[name]}…", flush=True)
    SCORES[name](mix)
    audio = mix.finish()
    loudness, _, _ = meter(audio)
    audio *= 10 ** ((TARGET - loudness) / 20)
    # Round isolated crests before encoding. Avoid a limiter on playback.
    peaks = np.abs(audio) > .43
    audio[peaks] = np.sign(audio[peaks]) * (.43 + .195 * np.tanh((np.abs(audio[peaks]) - .43) / .195))
    args = FFMPEG + RAW + ["-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "3.5",
                            "-threads", "1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                            "-metadata", "title=" + TITLES[name], "-y", str(out)]
    subprocess.run(args, input=audio.astype("<f4", copy=False).tobytes(), stderr=subprocess.PIPE, check=True)
    loudness, span, peak = meter(out)
    print(f"{out.name} · {mix.count} notes · {out.stat().st_size:,} B · {loudness} LUFS · "
          f"{span} LU range · {peak} dBTP · {100*peaks.mean():.3f}% rounded", flush=True)
    if abs(loudness - TARGET) > .4 or peak > -2.5:
        raise ValueError(f"Check encoded level of {out}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--only", choices=SCORES)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    for track in [args.only] if args.only else SCORES:
        render(track, args.output)
