#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Verify Counterweight after Vorbis decoding. Does not invoke a game or an editor."""
import argparse
from itertools import product
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import resample_poly

from render import BANK
from studio import RATE, loudest, rms
from terminals import FAMILIES


def db(x):
    return 20*np.log10(max(x, 1.e-10))


def bounds(sizes):
    """Upper bounds for the selected bank and simultaneous compressed files."""
    def route(src, dst, seat):
        fixed = {"saloon", "inductor", "escort", seat, "leave_"+src, "berth_"+dst}
        return fixed | {f"mast_{family}_{v}" for family in (src, dst) for v in (0, 1)}

    seats = ["seat_0", "seat_1", "seat_2"]
    runs = product(FAMILIES, FAMILIES, seats)
    prepared = max(sum(sizes[k] for k in route(*leg)) for leg in runs)
    # A guide can overlap the near-window cut or a terminal. The two
    # terminals and seated passengers never play over one another.
    active = sizes["inductor"]+sizes["saloon"]+sizes["escort"]+max(
        s for k, s in sizes.items() if k.startswith("mast_"))+max(
        s for k, s in sizes.items() if k.startswith(("berth_", "seat_", "leave_")))
    return sum(sizes.values()), prepared, active


def audit(folder):
    sizes = {}
    legs = {"inductor": 15.38, "saloon": 15.5, "escort": 7.96, "leave": 2.32,
            "berth": 4.90, "seat": 3.66, "mast": .984}
    assert set(BANK) == {p.stem for p in folder.glob("*.ogg")}
    for key in BANK:
        file = folder / (key+".ogg")
        sizes[key] = file.stat().st_size
        kind = key.split("_")[0]
        x, rate = sf.read(file, always_2d=True)
        channels = 1 if kind in ("mast", "escort") else 2
        assert x.shape == (round(legs[kind]*RATE), channels) and rate == RATE, file
        assert np.isfinite(x).all(), key
        assert np.max(abs(x[[0, -1], :])) < .008, key
        crest, moment = loudest(x)
        true_peak = db(np.max(abs(resample_poly(x, 4, 1, axis=0))))
        mono = db(rms(np.mean(x, axis=1))/rms(x))
        print(f"{key:15} RMS {db(rms(x)):5.1f} · peak {true_peak:5.1f} dBTP · "
              f"mono {mono:5.2f} · strongest 125 ms {db(crest):5.1f} at {moment:5.3f}")
        assert -23. < db(crest) < -14. and -16. < true_peak < -2., key
        assert mono > -2.1, key
        if kind == "mast":
            assert abs(moment-.38) < .035, key
        if kind == "berth":
            assert 4.30 < moment < 4.46, key
            assert db(rms(x[-round(.035*RATE):])) < -49., key
        stamp = file.with_suffix(".ogg.import")
        if stamp.exists():
            assert "loop=false" in stamp.read_text(), stamp
    total, prepared, active = bounds(sizes)
    print(f"{len(sizes)} performances · {total:,} bytes · selected ≤ {prepared:,} · playing ≤ {active:,}")
    assert total <= 2*1024*1024


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    root = Path(__file__).resolve().parents[2]
    cli.add_argument("folder", type=Path, nargs="?", default=root/"assets/audio/rail_audio")
    audit(cli.parse_args().folder)
