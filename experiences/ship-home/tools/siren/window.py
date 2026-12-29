# SPDX-License-Identifier: GPL-3.0-or-later
"""Measure the actual two-position Godot take from frontier_siren_pane.gd."""
from pathlib import Path
import sys

import numpy as np
from scipy import signal

from audit import db, encode, rms


def measure(folder):
    master, = folder.glob("pane-Master-*.f32")
    rate = int(master.stem.split("-")[-1])
    audio = np.fromfile(master, dtype="<f4").reshape((-1, 2))
    assert np.isfinite(audio).all() and len(audio) >= 4.4*rate
    encode(folder/"pane.ogg", audio, rate)
    early = audio[round(.43*rate):round(2.1*rate)]
    late = audio[round(2.63*rate):round(4.3*rate)]
    measured = []
    for low, high in [(100., 355.), (820., 1460.), (3200.,7800.)]:
        sos = signal.butter(3, [low, high], btype="bandpass", fs=rate, output="sos")
        a, b = [db(rms(signal.sosfilt(sos, x, axis=0))) for x in (early, late)]
        print(f"{low:.0f}–{high:.0f} Hz · pane {a:.2f} dBFS · frame {b:.2f} dBFS · loss {a-b:.2f} dB")
        measured.append(a-b)
    assert 4. < measured[0] < 10.
    assert measured[2] > measured[0]+5., "Pressure frame should also attenuate the valve hiss"


if __name__ == "__main__":
    measure(Path(sys.argv[1]))
