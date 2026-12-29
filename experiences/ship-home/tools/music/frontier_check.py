#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Audit Cedar and Thread and Windows in Motion. Optional native join check."""
import argparse
from itertools import combinations
from pathlib import Path

import numpy as np
from scipy import signal
import soundfile as sf

from frontier_render import FRAMES, TARGET
from orchestra import RATE
from render import meter
from suite import BAR, QUAVER, SCORES

MUSIC = Path(__file__).resolve().parents[2] / "assets/audio/music"


def rms(x):
    return np.sqrt(np.mean(x*x))


def db(value):
    return 20 * np.log10(max(1e-12, value))


def join(name, x, capture):
    """Match independent head and tail excerpts against Godot's playback.

    This catches decoder padding, a dropped buffer and off-by-one seeks that
    a granule count or a player loop counter alone would miss.
    """
    rate = int(capture.stem.split("-")[-1])
    sound = np.fromfile(capture, dtype="<f4").reshape(-1, 2).mean(axis=1, dtype=np.float64)
    energy = np.cumsum(np.r_[0., sound**2])
    n = RATE // 4
    offsets = []
    for excerpt in (x[-n:], x[:n]):
        ref = signal.resample_poly(excerpt, rate, RATE)
        # Normalize each window. Otherwise the next, louder guitar attack
        # can score higher than an exact match to the quiet pickup.
        power = energy[len(ref):] - energy[:-len(ref)]
        offset = np.argmax(signal.correlate(sound, ref, mode="valid") / np.sqrt(np.maximum(1e-12, power)))
        r = np.corrcoef(sound[offset:offset+len(ref)], ref)[0, 1]
        assert r > .97, (name, capture, r)
        offsets.append(offset)
    gap = offsets[1] - offsets[0] - len(ref)
    assert abs(gap) <= 2, (name, capture, gap)
    print(f"  Godot {rate} Hz · {gap:+d} frames at wrap")


def audit(name, path, captures):
    x, rate = sf.read(path, dtype="float32", always_2d=True)
    assert rate == RATE and x.shape == (FRAMES, 2) and np.isfinite(x).all(), name
    mono = x.mean(axis=1)
    fold = db(rms(mono)/rms(x))
    assert -2.6 < fold < -.05, (name, fold)
    bars = mono.reshape(48, round(BAR * QUAVER * RATE))
    assert np.min(np.mean(bars**2, axis=1)) > .0001, (name, "missing bar")
    assert abs(np.corrcoef(mono.reshape(2, -1))[0, 1]) < .5, (name, "duplicate second pass")
    n = RATE // 20
    jump = np.abs(x[0] - x[-1])
    near = np.concatenate([x[-n:], x[:n]])
    slope = np.max(jump / np.std(np.diff(near, axis=0), axis=0))
    step = db(rms(x[:n])/rms(x[-n:]))
    assert slope < 4 and abs(step) < 4, (name, slope, step)
    level, span, peak = meter(path)
    assert abs(level - TARGET[name]) <= .4 and peak <= -3.5, (name, level, peak)
    print(f"{name} · {level} LUFS · {span} LU range · {peak} dBTP · mono {fold:+.2f} dB · "
          f"join {slope:.2f}× local RMS slope, 50 ms change {step:+.2f} dB")
    if captures:
        zone = "craft" if name == "cedar_and_thread" else "line"
        files = sorted(captures.glob(f"suite-{zone}-*.f32"))
        assert files, f"Missing {zone} captures in {captures}"
        for file in files:
            join(name, mono, file)
    return peak


def check(directory, captures):
    peaks = {}
    size = 0
    for name in TARGET:
        path = directory / (name + ".ogg")
        size += path.stat().st_size
        peaks[name] = audit(name, path, captures)
    for name in SCORES:
        peaks[name] = meter(MUSIC / (name + ".ogg"))[2]
    # A worst-case bound even if both true peaks have the same sign and
    # coincide. Include half a digit of metering uncertainty for each.
    levels = [10 ** ((peak + .05) / 20) for peak in peaks.values()]
    limit = max(np.hypot(a, b) for a, b in combinations(levels, 2))
    assert limit < 1., limit
    print(f"{size:,} added bytes · all 15 pairs ≤ {db(limit):.2f} dBTP before deck gain, "
          f"≤ {db(.445 * limit):.2f} dBTP at full music volume")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", nargs="?", type=Path, default=MUSIC)
    parser.add_argument("--captures", type=Path, help="Isolated user directory from frontier_suite.gd --save")
    args = parser.parse_args()
    check(args.directory, args.captures)
