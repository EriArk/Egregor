#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Decode Undercurrent, measure joins and check its voicing and residency."""
import argparse
from itertools import product
from pathlib import Path
import re
import sys

import numpy as np
from scipy import signal
import soundfile as sf

from render import BANK, LOOPS
from voices import SPACES, FALLS
from water import RATE, rms

HOME = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(HOME / "tools/music"))
from suite import CHART


def db(value):
    return 20*np.log10(max(1e-12, value))


def fifths():
    script = (HOME / "scripts/undercurrent/echo.gd").read_text()
    voices = [int(v) for v in re.search(r"const FIFTH := \[([^]]+)\]", script)[1].split(",")]
    assert len(voices) == len(CHART) == 24
    for i, (bar, shift) in enumerate(zip(CHART, voices)):
        root = 53+shift  # F3
        assert {root % 12, (root+7) % 12} <= {n % 12 for n in bar}, (i+1, shift, bar)
    print("24 open fifths checked against Paper Suns")


def clip(path, key):
    x, rate = sf.read(path, dtype="float32", always_2d=True)
    assert rate == RATE and x.shape[1] == 1 + int(key.startswith("air_")) and np.isfinite(x).all(), path
    peak = db(np.max(abs(signal.resample_poly(x, 4, 1, axis=0))))
    power = np.cumsum(np.r_[0., np.mean(x*x, axis=1)], dtype=float)
    length = RATE // 8
    short = db(np.sqrt(np.max(power[length:]-power[:-length])/length))
    level = db(rms(x))
    assert peak <= -3.9 and -36 < level < -17, (key, level, peak)
    extra = ""
    if key in LOOPS:
        n = RATE // 14
        step = db(rms(x[:n])/rms(x[-n:]))
        near = np.concatenate([x[-n:], x[:n]])
        jump = np.max(abs(x[-1]-x[0]))
        gradient = jump / rms(np.diff(near, axis=0))
        assert gradient < 2.6 and abs(step) < 5. and jump < .01, (key, gradient, step, jump)
        assert len(x) >= 12*RATE and abs(level-BANK[key][2]) < .7, (key, level)
        extra = f" join {gradient:.2f}× local slope, {step:+.2f} dB"
        if x.shape[1] == 2:
            fold = db(rms(x.mean(1))/rms(x))
            assert -2.8 < fold < -.025 and abs(db(rms(x[:, 0])/rms(x[:, 1]))) < .65, (key, fold)
            extra += f" mono {fold:+.2f}"
    else:
        assert abs(short-BANK[key][2]) < 3., (key, short)
        assert np.max(abs(x[[0, -1]])) < .023, (key, x[0], x[-1])
    imp = path.with_suffix(".ogg.import")
    if imp.exists():
        metadata = imp.read_text()
        assert ("loop=true" in metadata) == (key in LOOPS) and "loop_offset=0" in metadata, key
    print(f"{key:17s} RMS {level:5.1f} dBFS, 125 ms {short:5.1f}, peak {peak:5.1f} dBTP" + extra)
    return path.stat().st_size


def limits(sizes):
    sets, active = [], []
    for biome, space in product(FALLS, SPACES):
        fixed = [f"fall_{biome}", f"air_{space}", f"vein_{space}", f"spring_{space}"]
        wet = [f"drop_{space}", f"rill_{space}"]
        feet = ["land", "sole_0", "sole_1", "sole_2"]
        layers = sum(sizes[p] for p in fixed)
        sets.append(layers + sum(sizes[p] for p in wet+feet))
        active.append(layers + max(sizes[p] for p in wet) + max(sizes[p] for p in feet))
    mouth = sizes["memory"] + max(sizes["fall_"+b] for b in FALLS)
    print(f"{len(sizes)} clips · {sum(sizes.values()):,} bytes · compressed upper bounds "
          f"room ready {max(sets):,}, active {max(active):,}, portal {mouth:,}")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("source", nargs="?", type=Path, default=HOME / "assets/audio/undercurrent")
    source = cli.parse_args().source
    fifths()
    assert set(BANK) == {p.stem for p in source.glob("*.ogg")}
    limits({key: clip(source/(key+".ogg"), key) for key in BANK})
