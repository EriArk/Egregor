#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Measure decoded Atlas loops and optionally cut a reel across their splices."""
import argparse
from pathlib import Path

import numpy as np
from scipy import signal
import soundfile as sf

from dsp import RATE, ease, rms
from render import BEDS, ROOT


def db(value):
    return 20 * np.log10(max(value, 1e-10))


def check(name, path):
    _, duration, target = BEDS[name]
    x, rate = sf.read(path, always_2d=True, dtype="float32")
    assert rate == RATE and x.shape == (round(duration * RATE), 2), name
    assert np.isfinite(x).all(), name
    level = db(rms(x))
    peak = db(np.max(np.abs(signal.resample_poly(x, 4, 1, axis=0))))
    mono = db(rms(x.mean(axis=1))) - level
    balance = db(rms(x[:, 0])) - db(rms(x[:, 1]))
    # Check the sample boundary AND perceptual energy across the cut.
    delta = np.max(np.abs(x[-1] - x[0]))
    ratio = delta / rms(np.diff(x, axis=0))
    n = RATE // 8
    windows = x[:len(x)//n*n].reshape(-1, 2*n)
    levels = np.sqrt(np.mean(windows ** 2, axis=1))
    seam = db(rms(np.vstack((x[-n//2:], x[:n//2])))) - db(np.median(levels))
    print(f"{name:9} {duration:5.2f}s  {level:5.1f} RMS  {peak:4.1f} dBTP  mono {mono:+5.2f} dB"
          f"  L/R {balance:+5.2f} dB  step {db(delta):5.1f} dBFS ({ratio:.2f}x)  seam {seam:+4.1f} dB")
    assert abs(level - target) < .65 and peak < -3., name
    assert -1.5 < mono < -.2 and abs(balance) < 1., name
    assert db(delta) < -40. and ratio < 1.1 and abs(seam) < 3., name
    return x


def audit(folder, reel):
    size = 0
    cues = []
    clips = []
    for name in BEDS:
        path = folder / f"atlas_{name}.ogg"
        x = check(name, path)
        size += path.stat().st_size
        if reel:
            # Identical gain across all stems. The splice is at +4 seconds.
            excerpt = np.vstack((x[-4*RATE:], x[:4*RATE]))
            fade = ease(np.arange(RATE//4) / (RATE//4))[:, None]
            excerpt[:len(fade)] *= fade
            excerpt[-len(fade):] *= fade[::-1]
            cues.append(f"{len(clips)*8:03d}s  {name}")
            clips.append(excerpt)
    duration = sum(row[1] for row in BEDS.values())
    print(f"{len(BEDS)} stereo loops, {duration:.2f} s, {size:,} bytes")
    assert size <= 4 * 1024**2
    if reel:
        reel.parent.mkdir(parents=True, exist_ok=True)
        sf.write(reel, np.vstack(clips), RATE, subtype="PCM_24")
        reel.with_suffix(".txt").write_text("\n".join(cues) + "\n", encoding="utf-8")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--root", default=ROOT, type=Path, help="Folder containing atlas_*.ogg")
    cli.add_argument("--preview", type=Path, help="Write stereo audition WAV and cue sheet")
    args = cli.parse_args()
    audit(args.root, args.preview)
