#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Render original Undercurrent clips offline, one clip at a time."""
import argparse
from io import BytesIO
from pathlib import Path
import subprocess

import numpy as np
import soundfile as sf

from voices import FALLS, SPACES, accent, afterglow, air, cascade, foot, sing
from water import RATE, master, rms, seed

# Loop levels are whole-take dBFS. For impulses use the strongest 125 ms.
LOOPS = {**{f"fall_{b}": (cascade, (b,), -20.8) for b in FALLS},
         **{f"air_{s}": (air, (s,), -21.3) for s in SPACES}}
TAKES = {
    **{f"vein_{s}": (sing, (s, False), -14.6) for s in SPACES},
    **{f"spring_{s}": (sing, (s, True), -14.9) for s in SPACES},
    **{f"drop_{s}": (accent, (s, False), -16.8) for s in SPACES},
    **{f"rill_{s}": (accent, (s, True), -17.6) for s in SPACES},
    **{f"sole_{i}": (foot, (i,), -18.1) for i in range(3)},
    "land": (foot, (3,), -15.4), "memory": (afterglow, (), -16.9),
}
BANK = {**LOOPS, **TAKES}


def encode(name, pcm):
    channels = 2 if pcm.ndim == 2 else 1
    args = [
        "ffmpeg", "-nostdin", "-hide_banner", "-v", "error", "-threads", "1",
        "-f", "f32le", "-ac", str(channels), "-ar", str(RATE), "-i", "pipe:0",
        "-filter_threads", "1", "-threads", "1", "-flags:a", "+bitexact", "-fflags", "+bitexact",
        "-map_metadata", "-1", "-metadata", "license=GPL-3.0-or-later",
        "-metadata", "title=Undercurrent / " + name.replace("_", " "),
        "-c:a", "libvorbis", "-q:a", "3.6" if channels == 2 else "4.5",
        "-page_duration", "185000", "-serial_offset", str(seed(name)), "-f", "ogg", "pipe:1",
    ]
    return subprocess.run(args, input=pcm.astype("<f4").tobytes(), stdout=subprocess.PIPE, check=True).stdout


def cuts(x):
    # Move the recording boundary to a quiet moment in the already periodic
    # waveform. Test the *decoded* edges, which differ from the PCM input.
    step = RATE//10
    level = np.max(abs(x.reshape(len(x), -1)), axis=1)
    for i in range(0, len(x)-step, step):
        at = i + np.argmin(level[i:i+step])
        yield np.roll(x, -at, axis=0)


def render(key, out):
    perform, args, db = BANK[key]
    loop = key in LOOPS
    source = master(perform(*args), db, .51 if loop else .54, loop)
    for x in cuts(source) if loop else (source,):
        data = encode(key, x)
        y, rate = sf.read(BytesIO(data))
        assert rate == RATE and source.shape == y.shape
        if not loop or np.max(abs(y[-1]-y[0])) < min(.009, .88*rms(np.diff(y, axis=0))):
            break
    else:
        raise ValueError(f"Check the loop join in {key}")
    (out / (key + ".ogg")).write_bytes(data)
    print(f"{key:19} {len(data):8,d} B  {len(y)/rate:6.2f} s  RMS {20*np.log10(rms(y)):5.1f}"
          f"  peak {20*np.log10(abs(y).max()):5.1f}", flush=True)
    return len(data)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("output", type=Path)
    cli.add_argument("keys", nargs="*")
    options = cli.parse_args()
    options.output.mkdir(parents=True, exist_ok=True)
    size = sum(render(key, options.output) for key in options.keys or BANK)
    print(f"{size:,d} bytes")
