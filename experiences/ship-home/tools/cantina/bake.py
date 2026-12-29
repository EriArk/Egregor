# SPDX-License-Identifier: GPL-3.0-or-later
"""Bake the original chamber parts and kitchen sounds to mono Vorbis."""
import argparse
import hashlib
from pathlib import Path
import subprocess
import zlib

import numpy as np
import soundfile as sf

import ensemble
import kitchen
from resonance import RATE, energy

KEYS = ensemble.MUSIC + kitchen.TAKES
LOOPS = ensemble.MUSIC + kitchen.BEDS
ROOT = Path(__file__).resolve().parents[2] / "assets/audio/cantina"


def encode(dest, key):
    raw = (ensemble if key in ensemble.MUSIC else kitchen).render(key)
    assert np.isfinite(raw).all() and max(abs(raw.min()), abs(raw.max())) < .85
    path = dest / (key + ".ogg")
    cmd = ["ffmpeg", "-nostdin", "-v", "error", "-threads", "1",
           "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "pipe:0",
           "-filter_threads", "1", "-threads", "1", "-flags:a", "+bitexact",
           "-fflags", "+bitexact", "-map_metadata", "-1",
           "-metadata", "license=GPL-3.0-or-later",
           "-metadata", "title=A Cup Kept Warm / " + key,
           "-c:a", "libvorbis", "-q:a", "4.4", "-page_duration", "160000",
           "-serial_offset", str(zlib.crc32(("cantina/"+key).encode()) & 0x7fffffff),
           "-y", str(path)]
    subprocess.run(cmd, input=raw.astype("<f4").tobytes(), check=True)
    decoded, rate = sf.read(path)
    assert rate == RATE and decoded.shape == raw.shape and np.isfinite(decoded).all()
    print("%-11s %7.3f s  peak %.4f  rms %6.2f dB  join %.6f  %7d B  %s" %
          (key, len(raw)/RATE, max(abs(decoded.min()), abs(decoded.max())),
           20.*np.log10(energy(decoded)), abs(decoded[0]-decoded[-1]),
           path.stat().st_size, hashlib.sha256(path.read_bytes()).hexdigest()[:16]), flush=True)


def imports(dest):
    """After a first Godot import, retain assigned resource IDs and set loop flags."""
    for key in KEYS:
        path = dest / (key + ".ogg.import")
        data = path.read_text()
        assert 'type="AudioStreamOggVorbis"' in data and data.count("\nloop=") == 1
        before, after = data.split("\nloop=")
        data = before+"\nloop="+str(key in LOOPS).lower()+"\n"+after.split("\n", 1)[1]
        if path.read_text() != data:
            path.write_text(data)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=ROOT)
    parser.add_argument("--imports", action="store_true", help="set loop flags only")
    parser.add_argument("keys", nargs="*")
    args = parser.parse_args()
    if args.imports:
        imports(args.out)
        return
    args.out.mkdir(parents=True, exist_ok=True)
    keys = args.keys or KEYS
    for key in keys:
        if key not in KEYS:
            parser.error("unknown take " + key)
        encode(args.out, key)
    print("Vorbis bytes", sum((args.out / (k+".ogg")).stat().st_size for k in keys))


if __name__ == "__main__":
    main()
