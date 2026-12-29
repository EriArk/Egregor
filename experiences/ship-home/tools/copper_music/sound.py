#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Render site acoustics into a scratch folder, one performance at a time."""
import argparse
from functools import partial
from pathlib import Path
import subprocess
import zlib

import numpy as np
import soundfile as sf

from hydraulics import airspace, bypass, flume, hand, machine, siphon
from yard import RATE, finish, rms

ROLES = ("port", "garden", "dam", "drive", "mine")
MACHINES = ("axles", "wheel", "rings", "guides")
LOOPS = {
    "siphon": siphon, "flume": flume, "bypass": bypass,
    **{"air_"+k: partial(airspace, key=k) for k in ROLES},
    **{k: partial(machine, key=k) for k in MACHINES},
}
TAKES = {**LOOPS, **{"hand_"+k: partial(hand, key=k) for k in (*ROLES, "stop")}}


def write(dest, key):
    seed = zlib.crc32(("Copper Gardens / " + key).encode()) & 0x7fffffff
    x = TAKES[key](np.random.default_rng(seed))
    data = finish(x, key in LOOPS, -18.3 if key in LOOPS else -18.9)
    path = dest / (key + ".ogg")
    cmd = ["ffmpeg", "-nostdin", "-v", "error", "-threads", "1",
           "-f", "f32le", "-ac", "1", "-ar", str(RATE), "-i", "pipe:0",
           "-filter_threads", "1", "-threads", "1", "-flags:a", "+bitexact",
           "-fflags", "+bitexact", "-map_metadata", "-1",
           "-metadata", "license=GPL-3.0-or-later", "-metadata", "title=Copper Gardens / " + key,
           "-c:a", "libvorbis", "-q:a", "5.2", "-serial_offset", str(seed),
           "-page_duration", "184000", "-y", str(path)]
    subprocess.run(cmd, input=data.astype("<f4").tobytes(), check=True)
    decoded, sr = sf.read(path)
    assert sr == RATE and decoded.shape == data.shape and np.isfinite(decoded).all(), key
    print(f"{key:14s} {path.stat().st_size:6,d} B   {len(decoded)/sr:5.2f} s"
          f"   rms {20*np.log10(rms(decoded)):5.1f}   peak {20*np.log10(np.max(abs(decoded))):5.1f}"
          f"   join {abs(decoded[-1]-decoded[0]):.5f}", flush=True)
    return path.stat().st_size


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dest", type=Path)
    parser.add_argument("keys", nargs="*")
    args = parser.parse_args()
    args.dest.mkdir(parents=True, exist_ok=True)
    print(f"{sum(write(args.dest, k) for k in args.keys or TAKES):,} bytes")
