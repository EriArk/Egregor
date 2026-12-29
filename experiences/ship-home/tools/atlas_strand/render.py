#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Synthesize the two Atlas waterline loops, or inspect the delivered Vorbis files."""
import argparse
from io import BytesIO
from pathlib import Path
import subprocess
import sys
from zlib import crc32

import numpy as np
from scipy import signal
import soundfile as sf

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/acoustics"))
from dsp import Field, RATE, ease, rms, seconds

AMBIENCE = ROOT / "assets/audio/ambience"


def wave(s, start, rise, fall):
    """Asymmetric run-up and drainage, including events straddling the cut."""
    t = (s.t - start) % s.length
    return ease(t / rise) * ease((rise + fall - t) / fall)


def backwash(s):
    # A line of foam reaches the two banks in succession. Loose grains
    # accelerate on the return and settle in small, uneven rattles.
    foam = np.zeros_like(s.t)
    drag = np.zeros_like(s.t)
    for at, height, span in [(0., .71, 3.4), (3.85, 1., 4.7), (7.34, .39, 2.7),
                             (10.04, .87, 4.2), (14.21, .59, 3.1)]:
        foam += height * wave(s, at, .19*span, .49*span)
        drag += height * wave(s, at + .31*span, .35*span, .48*span)
        for _ in range(round(26 * height)):
            start = at + s.rng.triangular(.38, .68, .97) * span
            pan = s.rng.uniform(-.81, .81)
            size = s.rng.uniform(540, 1760)
            gap = s.rng.uniform(.021, .072)
            for j in range(s.rng.integers(2, 6)):
                start += gap
                gap *= .72
                s.strike(start, size * s.rng.uniform(.87, 1.16), height * .37 * .76**j,
                         s.rng.uniform(.003, .012), pan, [(1, 1), (1.73, .57), (3.13, .34)],
                         attack=.00065, bend=-.06)
    s.air(104, 396, .051 + .176*foam, .45)
    s.air(372, 1190, .052 + .129*drag, .77)
    for side in (-.56, .56):
        crest = np.roll(foam, round(side * .53 * RATE))
        pull = np.roll(drag, round(side * .21 * RATE))
        s.grains(164, 780, 3040, .015, (.16 + .18*s.swell(.18)) * crest, side, .22)
        s.grains(490, 2380, 8050, .006, (.036 + .058*s.swell(.08)) * pull, side, .31)
        s.grains(43, 1320, 5800, .011, .28*pull, side, .29)


def blowhole(s):
    # The wave seals a fissure. Air compresses, escapes through a narrowing
    # lip, then the water drains in two or three much smaller spurts.
    push = np.zeros_like(s.t)
    vent = np.zeros_like(s.t)
    for at, height, span in [(.32, .78, 2.9), (4.12, .49, 2.2), (6.51, 1., 3.63),
                             (10.96, .62, 2.78), (13.85, .39, 2.21)]:
        push += height * wave(s, at, .26*span, .61*span)
        vent += height * wave(s, at + .18*span, .09*span, .43*span)
        for _ in range(s.rng.integers(2, 4)):
            vent += height * .36 * wave(s, at + s.rng.uniform(.54, .97)*span, .081, .47)
    s.air(62, 159, .04 + .18*push, .16)
    s.air(160, 494, .044 + .15*push, .56)
    s.sing(208 + 98*push, 57, .146*vent, -.45)
    s.sing(376 + 147*vent, 105, .086*push, .54)
    s.air(530, 1650, .027 + vent * (.106 + .064*s.swell(.19)), .79)
    s.grains(73, 780, 2930, .024, .26*vent)
    s.grains(157, 1920, 6410, .011, .19*vent, -.1, .76)
    s.room(.28, .021, .76, 2680)


# Incommensurate with the existing tide and with one another.
TAKES = {"atlas_backwash": (backwash, 16.87), "atlas_blowhole": (blowhole, 15.43)}


def encode(x, name):
    command = [
        "ffmpeg", "-nostdin", "-v", "error", "-filter_threads", "1", "-threads", "1",
        "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "pipe:0", "-threads", "1",
        "-flags:a", "+bitexact", "-fflags", "+bitexact", "-c:a", "libvorbis", "-q:a", "1.4",
        "-serial_offset", str(crc32(name.encode()) & 0x7fffffff), "-f", "ogg", "pipe:1",
    ]
    return subprocess.run(command, input=x.astype("<f4").tobytes(),
                          stdout=subprocess.PIPE, check=True).stdout


def synth(name, play, duration):
    s = Field(name, duration)
    play(s)
    for pcm in s.master(-20.):
        # Feather the last few milliseconds at a quiet crossing. Leave
        # signal under the splice so both channels keep moving through it.
        n = round(.004 * RATE)
        ramp = .06 + .94 * ease(np.arange(n) / n)[:, None]
        pcm[:n] *= ramp
        pcm[-n:] *= ramp[::-1]
        data = encode(pcm, name)
        x, _ = sf.read(BytesIO(data), dtype="float32")
        if max(abs(x[0] - x[-1])) < min(.009, rms(np.diff(x, axis=0))):
            return data
    raise ValueError(f"No clean Vorbis splice for {name}")


def db(x):
    return 20 * np.log10(max(x, 1e-10))


def inspect(name, duration, data):
    x, rate = sf.read(BytesIO(data), dtype="float32", always_2d=True)
    assert x.shape == (round(duration * RATE), 2) and rate == RATE and np.isfinite(x).all()
    level = db(rms(x))
    peak = db(np.max(np.abs(signal.resample_poly(x, 4, 1, axis=0))))
    mono = db(rms(x.mean(axis=1))) - level
    balance = db(rms(x[:, 0])) - db(rms(x[:, 1]))
    step = np.max(np.abs(x[0] - x[-1]))
    n = RATE // 8
    blocks = x[:len(x)//n*n].reshape(-1, 2*n)
    levels = np.sqrt(np.mean(blocks**2, axis=1))
    seam = db(rms(np.vstack((x[-n//2:], x[:n//2])))) - db(np.median(levels))
    swing = db(np.percentile(levels, 90) / np.percentile(levels, 10))
    hz, energy = signal.welch(x.mean(axis=1), rate, nperseg=2048)
    low = db(np.sqrt(energy[hz < 320].sum() / energy.sum()))
    spray = db(np.sqrt(energy[hz >= 2300].sum() / energy.sum()))
    print(f"{name} {len(data)} B {duration}s  RMS {level:.1f} dBFS  {peak:.1f} dBTP  "
          f"mono {mono:+.2f}  L/R {balance:+.2f}  step {db(step):.1f} dBFS  seam {seam:+.2f}  "
          f"P90/P10 {swing:.1f}  <320 Hz {low:.1f}  >2300 Hz {spray:.1f} dB")
    assert abs(level + 20.) < .8 and peak < -3. and -1.5 < mono < -.2 and abs(balance) < 1.
    assert step < min(.01, rms(np.diff(x, axis=0))) and abs(seam) < 3. and 4. < swing < 18.
    return low, spray


def run(folder, check):
    bank = {}
    bands = {}
    for name, (play, duration) in TAKES.items():
        path = folder / (name + ".ogg")
        data = path.read_bytes() if check else synth(name, play, duration)
        bands[name] = inspect(name, duration, data)
        bank[path] = data
    beach, rock = bands["atlas_backwash"], bands["atlas_blowhole"]
    assert beach[1] > rock[1] + 3. and rock[0] > beach[0] + 3.
    size = sum(map(len, bank.values()))
    print(f"Total {size:,} bytes")
    assert size <= 350_000
    if not check:
        folder.mkdir(parents=True, exist_ok=True)
        for path, data in bank.items():
            path.write_bytes(data)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=AMBIENCE)
    parser.add_argument("--check", action="store_true", help="Only analyse existing Oggs")
    args = parser.parse_args()
    run(args.out, args.check)
