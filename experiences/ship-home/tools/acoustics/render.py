#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Bake the original stereo landing loops from physical and spectral models."""
import argparse
from io import BytesIO
from pathlib import Path
import subprocess
from zlib import crc32

import numpy as np
import soundfile as sf

import land
import works
from dsp import Field, RATE, rms

ROOT = Path(__file__).resolve().parents[2] / "assets/audio/ambience"
# Function, period (s), RMS before crest rounding (dBFS).
BEDS = {
    "apron":    (works.apron,    30.47, -19.5),
    "cinder":   (land.cinder,    27.89, -19.0),
    "prism":    (land.prism,     34.61, -20.5),
    "ochre":    (land.ochre,     26.53, -20.0),
    "sward":    (land.sward,     24.79, -20.0),
    "dusk":     (land.dusk,      31.73, -22.0),
    "shower":   (land.shower,    20.83, -21.0),
    "vault":    (works.vault,    36.41, -20.5),
    "fold":     (works.fold,     29.11, -20.0),
    "motor":    (works.motor,    14.63, -19.0),
    "rail":     (works.rail,     17.23, -20.0),
    "filament": (works.filament, 16.97, -21.0),
}


def encode(pcm, serial):
    return subprocess.run([
        "ffmpeg", "-v", "error", "-nostdin", "-f", "f32le", "-ac", "2", "-ar", str(RATE),
        "-i", "pipe:0", "-flags:a", "+bitexact", "-fflags", "+bitexact", "-threads", "1",
        "-c:a", "libvorbis", "-q:a", "3.5", "-serial_offset", str(serial),
        "-f", "ogg", "pipe:1",
    ], input=pcm.astype("<f4").tobytes(), stdout=subprocess.PIPE, check=True).stdout


def render(name, folder):
    play, duration, level = BEDS[name]
    scene = Field(name, duration)
    play(scene)
    path = folder / f"atlas_{name}.ogg"
    serial = crc32(path.stem.encode()) & 0x7fffffff
    # A quiet cut in PCM can get louder through the codec. Check the
    # decoded step against normal sample movement before accepting it.
    for pcm in scene.master(level):
        data = encode(pcm, serial)
        x, _ = sf.read(BytesIO(data))
        step = np.max(np.abs(x[0] - x[-1]))
        if step < min(.009, rms(np.diff(x, axis=0))):
            break
    else:
        raise ValueError(f"No clean Vorbis loop for {name}")
    path.write_bytes(data)
    print(f"{path.name:22} {duration:5.2f} s   {len(data):7,d} bytes", flush=True)
    return len(data)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--out", default=ROOT, type=Path, help="Output directory for atlas_*.ogg")
    cli.add_argument("names", nargs="*", help="Optional subset of takes, e.g. motor rail")
    args = cli.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    size = sum(render(name, args.out) for name in args.names or BEDS)
    print(f"{size:,d} bytes total")
