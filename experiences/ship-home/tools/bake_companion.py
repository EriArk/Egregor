#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Render the companion's mechanical cues from scratch with Python and FFmpeg.

    python3 tools/bake_companion.py assets/audio/companion

No microphone recordings, voice engine, external samples or live game RNG.
"""
import argparse
import math
import random
import struct
import subprocess
from pathlib import Path


RATE = 24000
TAU = math.tau


def ease(u):
    u = max(0., min(1., u))
    return u * u * (3. - 2. * u)


class Part:
    def __init__(self, length):
        self.data = [0.] * round(length * RATE)
        self.rng = random.Random(296)

    def servo(self, start, length, hz, end_hz, level, *, breath=.12, tremolo=0.):
        """Accelerating rotor with a flexible coupling and filtered air noise."""
        phase = air = 0.
        for i in range(round(length * RATE)):
            t = i / RATE
            w = t / length
            speed = hz + (end_hz - hz) * ease(w)
            phase += TAU * speed / RATE
            air += .154 * (self.rng.uniform(-1, 1) - air)
            env = ease(w / .19) * ease((1 - w) / .33)
            ripple = 1. if not tremolo else .74 + .26 * math.cos(TAU * tremolo * t)
            tone = math.sin(phase + .095 * math.sin(phase / 8))
            tone += .28 * math.sin(2 * phase) + .093 * math.sin(3.02 * phase)
            self.data[round(start * RATE) + i] += level * env * ripple * (tone + breath * air)

    def touch(self, start, hz, level):
        """A resilient foot pad followed by the short brass end-stop."""
        for i in range(round(.106 * RATE)):
            t = i / RATE
            phase = TAU * hz * t
            pad = math.exp(-84 * t) * math.sin(.47 * phase)
            edge = math.exp(-97 * t) * math.sin(2.17 * phase)
            brush = math.exp(-177 * t) * self.rng.uniform(-1, 1)
            sample = pad + .23 * edge + .86 * brush
            self.data[round(start * RATE) + i] += level * ease(t / .0021) * sample

    def chime(self, start, hz, level):
        """Two slightly detuned resonators in the tips of the horns."""
        for i in range(round(.265 * RATE)):
            t = i / RATE
            phase = TAU * hz * (t - .00042 * ease(t / .045))
            ring = math.sin(phase) + .37 * math.sin(1.008 * phase)
            ring += .24 * math.exp(-21 * t) * math.sin(2.07 * phase)
            env = ease(t / .009) * math.exp(-13.5 * t) * ease((.265 - t) / .055)
            self.data[round(start * RATE) + i] += level * env * ring

    def encode(self, path):
        # Leave headroom before the spatial gain and the Effects bus.
        rms = math.sqrt(sum(v * v for v in self.data) / len(self.data))
        gain = min(.135 / rms, .78 / max(map(abs, self.data)))
        pcm = struct.pack(f"<{len(self.data)}h", *(round(32767 * gain * v) for v in self.data))
        subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-n", "-f", "s16le",
                        "-ar", str(RATE), "-ac", "1", "-i", "-", "-fflags", "+bitexact",
                        "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "5", str(path)],
                       input=pcm, check=True)


def bake(target):
    target.mkdir(parents=True, exist_ok=True)
    wake = Part(.625)
    wake.touch(.013, 941, .28)
    wake.touch(.068, 1061, .23)
    wake.servo(.019, .252, 162, 219, .204, breath=2.8)
    wake.chime(.171, 523.25, .33)
    wake.chime(.321, 659.26, .39)
    wake.encode(target / "wake.ogg")

    purr = Part(1.08)
    purr.servo(.014, .72, 82, 91, .64, breath=.48, tremolo=24)
    purr.servo(.45, .59, 89, 74, .48, breath=.56, tremolo=22)
    purr.encode(target / "purr.ogg")

    takeoff = Part(.48)
    takeoff.touch(.017, 762, .21)
    takeoff.servo(.021, .414, 116, 196, .27, breath=4.69)
    takeoff.servo(.105, .29, 148, 218, .105, breath=1.44)
    takeoff.encode(target / "takeoff.ogg")

    perch = Part(.314)
    perch.servo(.006, .131, 143, 111, .105, breath=3.16)
    for start, hz, level in [(.075, 729, .8), (.117, 622, .52), (.183, 1130, .27)]:
        perch.touch(start, hz, level)
    perch.encode(target / "perch.ogg")

    chirp = Part(.453)
    chirp.servo(.017, .139, 312, 349, .107, breath=.37)
    chirp.chime(.012, 659.26, .52)
    chirp.chime(.162, 783.99, .58)
    chirp.encode(target / "chirp.ogg")

    # Four tips take the load in sequence during one change of support.
    step = Part(.172)
    for i, hz in enumerate([722, 834, 634, 846]):
        step.touch(.005 + i * .015, hz, .53 - .09 * i)
    step.encode(target / "step.ogg")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    bake(parser.parse_args().output)
