#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Author the pilot's mono PCM banks. Render to the requested directory only."""
import argparse
from pathlib import Path
import wave

import numpy as np
from scipy import signal

from contact import Foot, band, clock, window, RATE
from surfaces import SURFACES, detail

HZ = 24000
GROUND_MS = [272]*6 + [312]*3 + [448]*3
CLOTH_MS = [196]*6 + [328]*3 + [212]*6
MODELS = {fn.__name__: fn for fn in SURFACES}
MODELS["detail"] = detail
BANK = Path(__file__).resolve().parents[2] / "assets/audio/soles"


def lengths(name):
    return CLOTH_MS if name == "detail" else GROUND_MS


def energy(x, hz=HZ):
    """Equivalent RMS over 250 ms, including all of a single contact."""
    return np.sqrt(np.sum(x*x)*4./hz)


def master(x, target, soft):
    # Keep transients but lessen the presence band for the quieter gait.
    direct = band(x, 51, 5410 if soft else 7930)
    direct *= window(clock(len(x)/RATE), .0017, .039)
    y = signal.resample_poly(direct, 3, 4, window=("kaiser", 7.7))
    # A bright attack reads louder at equal energy on a small speaker.
    presence = signal.sosfilt(signal.butter(2, 1060, "highpass", fs=HZ, output="sos"), y)
    measured = np.hypot(energy(y), .91*energy(presence))
    drive = 10.**(target/20) / measured
    for _ in range(2):
        z = .68*np.tanh(y*drive/.68)
        drive *= energy(y)*drive / energy(z)
    z[:12] = 0.
    z[-12:] = 0.
    return np.rint(z*32767.).astype("<i2")


def perform(key, index, ms):
    r = np.random.default_rng([76721, list(MODELS).index(key), index])
    if key == "detail":
        x = detail(r, index, ms)
        goal = -21.8 if index < 6 or index >= 9 else -19.4
        soft = False
    else:
        step = Foot(r, index, ms)
        MODELS[key](step)
        x = step.x
        goal = -16.4 if step.land else (-21. if step.soft else -19.8)
        soft = step.soft
    return master(x, goal + r.uniform(-.45, .45), soft)


def render(out, key):
    data = np.concatenate([perform(key, i, ms) for i, ms in enumerate(lengths(key))])
    assert len(data) == sum(lengths(key))*HZ//1000
    path = out / (key+".wav")
    with wave.open(str(path), "wb") as f:
        f.setparams((1, 2, HZ, 0, "NONE", "not compressed"))
        f.writeframes(data.tobytes())
    print(f"{key:7} {len(lengths(key))} takes, {path.stat().st_size} bytes", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    parser.add_argument("names", nargs="*")
    opts = parser.parse_args()
    opts.out.mkdir(parents=True, exist_ok=True)
    for name in opts.names or MODELS:
        if name not in MODELS:
            parser.error("unknown material")
        render(opts.out, name)
