# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline mono stems, working loops and individual physical contacts."""
import argparse
from pathlib import Path
import subprocess
import zlib

import numpy as np
import soundfile as sf

from loft import RATE
import shutters

ROOT = Path(__file__).resolve().parents[2]/"assets/frontier/guildsong"


def recording(folder, key):
    music = key in shutters.PARTS
    if music:
        x = shutters.render(key)
    else:
        import trades
        x = trades.render(key)
    assert x.ndim == 1 and np.isfinite(x).all() and np.max(abs(x)) <= .79
    p = folder/(key+".ogg")
    serial = zlib.crc32(("When the Shutters Rise / "+key).encode()) & 0x7fffffff
    cmd = ["ffmpeg", "-nostdin", "-v", "error", "-threads", "1", "-f", "f32le",
           "-ac", "1", "-ar", str(RATE), "-i", "pipe:0", "-threads", "1",
           "-filter_threads", "1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
           "-map_metadata", "-1", "-metadata", "license=GPL-3.0-or-later",
           "-metadata", "title=When the Shutters Rise / "+key, "-c:a", "libvorbis",
           "-q:a", "4.2" if music else "3.9", "-serial_offset", str(serial),
           "-page_duration", "178000" if music else "340000", "-y", str(p)]
    subprocess.run(cmd, input=x.astype("<f4").tobytes(), check=True)
    y, rate = sf.read(p, dtype="float32")
    assert rate == RATE and len(y) == len(x) and np.isfinite(y).all()
    print(f"{key:15s} {len(y)/RATE:6.3f} s · {p.stat().st_size:7d} B · "
          f"peak {np.max(abs(y)):.5f} · splice {abs(y[0]-y[-1]):.6f}", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=ROOT)
    parser.add_argument("--only", choices=["music", "work", "imports"])
    parser.add_argument("takes", nargs="*")
    args = parser.parse_args()
    keys = shutters.PARTS
    if args.only != "music":
        import trades
        keys = trades.TAKES if args.only == "work" else keys+trades.TAKES
    if args.only == "imports":
        for key in keys:
            p = args.out/(key+".ogg.import")
            old = p.read_text()
            assert 'type="AudioStreamOggVorbis"' in old and old.count("\nloop=") == 1
            before, after = old.split("\nloop=")
            flag = key in shutters.PARTS or key in trades.BEDS
            new = before+"\nloop="+str(flag).lower()+"\n"+after.split("\n", 1)[1]
            if old != new:
                p.write_text(new)
        return
    args.out.mkdir(parents=True, exist_ok=True)
    for key in args.takes or keys:
        if key not in keys:
            parser.error("Unknown take "+key)
        recording(args.out, key)
    print("Vorbis bytes", sum(p.stat().st_size for p in args.out.glob("*.ogg")))


if __name__ == "__main__":
    main()
