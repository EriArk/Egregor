#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Measure the delivered files, including their fold-down and overlap headroom."""
from itertools import combinations
from pathlib import Path
import sys

import numpy as np
import soundfile as sf

from orchestra import RATE
from render import FRAMES, TARGET, meter
from suite import BAR, CHART, QUAVER, SCORES


def check(folder):
    peaks = {}
    total = 0
    for name in SCORES:
        path = folder / (name + ".ogg")
        total += path.stat().st_size
        x, rate = sf.read(path, dtype="float32", always_2d=True)
        assert rate == RATE and x.shape == (FRAMES, 2), (name, rate, x.shape)
        assert np.isfinite(x).all() and np.max(abs(x)) < 1., name
        assert np.max(abs(x[[0, -1]])) < .001, name
        mono = x.mean(axis=1)
        fold = 10 * np.log10(np.mean(mono**2) / np.mean(x**2))
        assert -2.9 < fold < -.01, (name, "mono loss", fold)
        bar = round(BAR * QUAVER * rate)
        phrases = mono[:bar * len(CHART)].reshape(len(CHART), bar)
        assert np.min(np.mean(phrases**2, axis=1)) > .00001, (name, "missing bar")
        level, span, peak = meter(path)
        assert abs(level - TARGET) <= .4 and peak <= -2.5, (name, level, peak)
        print(f"{name}: {level} LUFS, {span} LU range, {peak} dBTP, mono {fold:.2f} dB")
        peaks[name] = 10 ** ((peak + .05) / 20)  # allow for FFmpeg rounding

    # sin(t)*a + cos(t)*b is bounded by hypot(a, b), even if both true
    # peaks align exactly. Check this before the quieter in-game deck gain.
    bound = max(np.hypot(a, b) for a, b in combinations(peaks.values(), 2))
    assert bound < 1., bound
    print(f"{total:,} bytes, {FRAMES / RATE:.1f} s each, "
          f"any equal-power pair at most {20*np.log10(bound):.2f} dBTP before deck gain")


if __name__ == "__main__":
    check(Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[2] / "assets/audio/music")
