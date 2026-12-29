#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Render and audit Brine. Write into a scratch directory outside the live game."""
import argparse
from functools import partial
from pathlib import Path
import subprocess
import zlib

import numpy as np
from scipy import signal
import soundfile as sf

from strand import BAYS, RATE, band, breaker, clock, hollow, put, rms, window
from instrument import colony, hands, pool, stone, wade

LOOPS = {"hollow_"+key: partial(hollow, biome=key) for key in BAYS}
BANK = {
    **LOOPS,
    **{key: partial(breaker, shape=key) for key in ("wrack", "shelf", "fold", "rush")},
    **{key: partial(pool, shape=key) for key in ("seep", "beads", "sip", "dive")},
    **{"call_"+key: partial(colony, habitat=key) for key in BAYS},
    **{"wade"+str(i): partial(wade, index=i) for i in range(3)},
    **{key+str(i): partial(hands, action=key)
       for key in ("observe", "gather", "release") for i in range(2)},
    **{"stone"+str(i): partial(stone, shade=i) for i in range(2)},
}


def finish(x, loop, stone_voice):
    # Carry the filter history and earliest reflections across the splice.
    n = round(.37*RATE) if loop else 0
    dry = np.concatenate((x[-n:], x)) if loop else x.copy()
    reflected = band(dry, 158, 2918)
    for lag, level in ((.0051, .113), (.0123, -.094), (.0216, .076), (.036, -.048),
                       (.051, .032), (.092, -.021)):
        put(dry, lag, reflected, level*(1.72 if stone_voice else 1.))
    dry = band(dry, 57, 8610)[n:]
    if loop:
        # Choose the head inside the quiet overlap after filtering. A loop
        # start should not be the loudest wave on every entry to a cove.
        run = dry[:round(.64*RATE)]
        floating = np.convolve(run[::32]**2, np.ones(81)/81, "same")
        at = 32*(45+np.argmin(floating[45:-45]))
        at += np.argmin(np.abs(run[at:at+240]) + np.abs(np.diff(run[at-1:at+240])))
        dry = np.roll(dry, -at)
    else:
        dry *= window(clock(len(dry)/RATE), .002, .061)
    target = -19.6 if loop else (-19. if stone_voice else -20.)
    gain = min(10**(target/20) / rms(dry), .895/np.max(np.abs(dry)))
    return .83 * np.tanh(dry * gain / .83)


def encode(path, key, seed, wave):
    flags = ["ffmpeg", "-nostdin", "-v", "error", "-threads", "1",
             "-f", "f32le", "-ac", "1", "-ar", str(RATE), "-i", "pipe:0",
             "-filter_threads", "1", "-threads", "1", "-flags:a", "+bitexact",
             "-fflags", "+bitexact", "-map_metadata", "-1",
             "-metadata", "license=GPL-3.0-or-later", "-metadata", "title=Brine / "+key,
             "-c:a", "libvorbis", "-q:a", "5.8", "-serial_offset", str(seed),
             "-page_duration", "122000", "-f", "ogg", "pipe:1"]
    data = subprocess.run(flags, input=wave.astype("<f4").tobytes(),
                          stdout=subprocess.PIPE, check=True).stdout
    path.write_bytes(data)


def db(value):
    return 20*np.log10(max(value, 1e-10))


def render(dest, key, audit):
    path = dest / (key+".ogg")
    expected = None
    if not audit:
        seed = zlib.crc32(("Tidelands / Brine / "+key).encode()) & 0x7fffffff
        y = BANK[key](np.random.default_rng(seed))
        wave = finish(y, key in LOOPS, key.startswith("stone"))
        expected = len(wave)
        encode(path, key, seed, wave)
    x, rate = sf.read(path)
    assert rate == RATE and x.ndim == 1 and np.isfinite(x).all(), key
    assert expected is None or expected == len(x), key
    peak = db(np.max(np.abs(signal.resample_poly(x, 4, 1))))
    level = db(rms(x))
    small = db(rms(band(x, 178, 4570)))-level
    edge = abs(x[0]-x[-1])
    slope = edge/rms(np.diff(x))
    n = len(x)//3200
    motion = np.sqrt(np.mean(x[:n*3200].reshape(n,-1)**2, axis=1))
    swing = db(np.percentile(motion, 93))-db(np.percentile(motion, 15))
    print(f"{key:17} {path.stat().st_size:7} B   {len(x)/rate:6.3f} s   "
          f"RMS {level:5.1f}   4x {peak:4.1f}   small {small:5.1f}   swing {swing:4.1f}   "
          f"edge {edge:.5f}   step {slope:.2f}", flush=True)
    assert peak < -2. and -33 < level < -17 and small > -10., key
    if key in LOOPS:
        assert slope < 1.5 and swing > 6., key
    else:
        assert abs(x[0]) < .006 and abs(x[-1]) < .006, key
    return path.stat().st_size


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dest", type=Path)
    parser.add_argument("keys", nargs="*")
    parser.add_argument("--audit", action="store_true", help="only decode and measure")
    args = parser.parse_args()
    if not args.audit:
        args.dest.mkdir(parents=True, exist_ok=True)
    keys = args.keys or list(BANK)
    print(f"{len(keys)} takes, {sum(render(args.dest, k, args.audit) for k in keys):,} bytes")
