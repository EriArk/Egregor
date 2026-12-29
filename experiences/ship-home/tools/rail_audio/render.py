#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Render Counterweight in a scratch directory, one local performance at a time."""
import argparse
from pathlib import Path
import subprocess

import numpy as np
import soundfile as sf

from carriage import escort, inductor, passenger, saloon
from studio import RATE, loudest, rms, seed
from terminals import FAMILIES, berth, cast_off, mast


BANK = {
    "inductor": (inductor, ()), "saloon": (saloon, ()), "escort": (escort, ()),
    **{f"seat_{i}": (passenger, (i,)) for i in range(3)},
    **{f"leave_{mat}": (cast_off, (mat,)) for mat in FAMILIES},
    **{f"berth_{mat}": (berth, (mat,)) for mat in FAMILIES},
    **{f"mast_{mat}_{i}": (mast, (mat, i)) for mat in FAMILIES for i in range(2)},
}


def render(folder, key):
    instrument, args = BANK[key]
    wave = instrument(key, *args)
    channels = 1 if wave.ndim == 1 else 2
    path = folder / (key + ".ogg")
    # Short pages keep a cold mid-ride seek close to its target.
    command = [
        "ffmpeg", "-nostdin", "-v", "error", "-threads", "1",
        "-f", "f32le", "-ac", str(channels), "-ar", str(RATE), "-i", "pipe:0",
        "-filter_threads", "1", "-threads", "1", "-flags:a", "+bitexact", "-fflags", "+bitexact",
        "-map_metadata", "-1", "-metadata", "license=GPL-3.0-or-later",
        "-metadata", "title=Counterweight / " + key.replace("_", " "),
        "-c:a", "libvorbis", "-q:a", "5.2" if channels == 2 else "6.2",
        "-serial_offset", str(seed(key)), "-page_duration", "136000", "-f", "ogg", "pipe:1",
    ]
    data = subprocess.run(command, input=wave.astype("<f4").tobytes(),
                          stdout=subprocess.PIPE, check=True).stdout
    path.write_bytes(data)
    take, rate = sf.read(path)
    assert rate == RATE and wave.shape == take.shape and np.isfinite(take).all(), key
    top, when = loudest(take)
    print(f"{key:15} {len(data):8,d} bytes · {len(take)/rate:6.3f} s · "
          f"{20*np.log10(rms(take)):5.1f} dBFS · {20*np.log10(top):5.1f} dB at {when:5.3f} s",
          flush=True)
    return len(data)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("keys", nargs="*")
    options = parser.parse_args()
    options.folder.mkdir(parents=True, exist_ok=True)
    print(f"{sum(render(options.folder, k) for k in options.keys or BANK):,d} bytes")
