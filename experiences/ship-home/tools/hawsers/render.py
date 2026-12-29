#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Render original mono takes in a scratch directory. No input recordings."""
import argparse
from functools import partial
from pathlib import Path
import subprocess
import zlib

import numpy as np
import soundfile as sf

import quay
import winch
from yard import RATE, finish, rms

LOOPS = {
    "wash": quay.water, "fenders": quay.mooring, "screw": quay.propeller,
    "motor": winch.reduction, "hoist": winch.hoist,
    "turn": winch.traverse, "lower": winch.lower,
    **{k: partial(quay.bench, trade=k) for k in ("sieve", "chuck", "press")},
}
CONTACTS = {
    "cast": quay.cast_off, "dock": quay.dock, "open": quay.open_lid,
    "clutch": winch.clutch, "taut": winch.taut, "pin": winch.pin,
    "skid": winch.skid, "release": winch.release,
}
BANK = {**LOOPS, **CONTACTS}


def render(dest, key):
    seed = zlib.crc32(("Floating Landing / " + key).encode()) & 0x7fffffff
    rng = np.random.default_rng(seed)
    wave = finish(BANK[key](rng), key in LOOPS, -17.5 if key in LOOPS else -18.)
    cmd = ["ffmpeg", "-nostdin", "-v", "error", "-threads", "1",
           "-f", "f32le", "-ac", "1", "-ar", str(RATE), "-i", "pipe:0",
           "-filter_threads", "1", "-threads", "1", "-flags:a", "+bitexact",
           "-fflags", "+bitexact", "-map_metadata", "-1",
           "-metadata", "license=GPL-3.0-or-later", "-metadata", "title=Hawsers / " + key,
           "-c:a", "libvorbis", "-q:a", "5.6", "-serial_offset", str(seed),
           "-page_duration", "182000", "-f", "ogg", "pipe:1"]
    data = subprocess.run(cmd, input=wave.astype("<f4").tobytes(), check=True,
                          stdout=subprocess.PIPE).stdout
    path = dest / (key + ".ogg")
    path.write_bytes(data)
    decoded, sr = sf.read(path)
    assert sr == RATE and decoded.shape == wave.shape and np.isfinite(decoded).all(), path
    print(f"{key:9} {len(data):6} B   {len(decoded)/sr:5.2f} s"
          f"   rms {20*np.log10(rms(decoded)):5.1f}   pk {20*np.log10(max(abs(decoded))):5.1f}"
          f"   edge {abs(decoded[-1]-decoded[0]):.5f}", flush=True)
    return len(data)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dest", type=Path)
    parser.add_argument("keys", nargs="*")
    args = parser.parse_args()
    args.dest.mkdir(parents=True, exist_ok=True)
    print(f"{sum(render(args.dest, k) for k in args.keys or BANK):,} bytes")
