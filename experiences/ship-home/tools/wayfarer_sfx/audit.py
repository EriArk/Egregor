#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Check the decoded bank and optionally concatenate the actual Ogg takes."""
import argparse
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy import signal

from render import LOOPS, MONO, ROOT, SHOTS
from synth import RATE, rms, smooth


def db(x):
    return 20 * np.log10(max(1e-10, x))


def measure(name, path, loop):
    x, rate = sf.read(path, always_2d=True)
    assert rate == RATE and np.all(np.isfinite(x)), name
    assert x.shape[1] == (1 if name in MONO else 2), name
    assert len(x) == round((LOOPS if loop else SHOTS)[name][1] * RATE), name
    peak = db(np.max(np.abs(signal.resample_poly(x, 4, 1, axis=0))))
    mono = db(rms(x.mean(axis=1)) / rms(x))
    level = db(rms(x))
    assert -40 < level < -13 and peak < -3 and mono > -1.5, name
    label = f"{name:10} {len(x)/rate:5.2f}s  {peak:5.1f} dBTP  {level:5.1f} RMS  mono {mono:+4.1f} dB"
    if loop:
        # Compare the wrap to normal inter-sample motion, and the power in
        # a 125 ms window straddling it to a typical window within the take.
        step = np.abs(x[0] - x[-1]).max()
        ratio = step / rms(np.diff(x, axis=0))
        n = rate // 8
        blocks = x[:len(x)//n*n].reshape(len(x)//n, -1)
        typical = np.median(np.sqrt(np.mean(blocks ** 2, axis=1)))
        seam = db(rms(np.vstack([x[-n//2:], x[:n//2]])) / typical)
        assert ratio < 1.5 and abs(seam) < 4 and db(step) < -34, name
        label += f"  wrap {db(step):5.1f} dBFS ({ratio:.2f}×), window {seam:+4.1f} dB"
    else:
        assert db(np.max(np.abs(x[[0, -1]]))) < -44, name
    print(label)
    return x


def audit(root, preview):
    seconds = 0.
    size = 0
    cues = []
    parts = []
    for name in list(LOOPS) + list(SHOTS):
        loop = name in LOOPS
        folder = "ambience" if loop and name not in {"scanner", "rise"} else "effects"
        path = root / folder / (name + ".ogg")
        x = measure(name, path, loop)
        size += path.stat().st_size
        if preview:
            cues.append(f"{seconds:06.2f}  {name}")
            if loop:
                # Include the actual seam in a short excerpt of each loop.
                n = min(len(x)//2, int(RATE * 1.57))
                x = np.vstack([x[-n:], x[:n]])
                fade = smooth(np.arange(RATE//8) / (RATE//8))[:, None]
                x[:len(fade)] *= fade
                x[-len(fade):] *= fade[::-1]
            parts.append(np.broadcast_to(x, (len(x), 2)))
            parts.append(np.zeros((RATE//5, 2)))
            seconds += len(x) / RATE + .2
    print(f"{len(LOOPS)} loops and {len(SHOTS)} one-shots, {size:,} bytes")
    if preview:
        preview.parent.mkdir(parents=True, exist_ok=True)
        sf.write(preview, np.vstack(parts), RATE, subtype="PCM_24")
        preview.with_suffix(".txt").write_text("\n".join(cues) + "\n", encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", default=ROOT, type=Path)
    parser.add_argument("--preview", type=Path, help="Write a stereo WAV and cue sheet")
    args = parser.parse_args()
    audit(args.root, args.preview)
