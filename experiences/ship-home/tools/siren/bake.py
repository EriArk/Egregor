# SPDX-License-Identifier: GPL-3.0-or-later
"""Encode the Skyharbour gallery as standalone, named mono Vorbis resources."""
import argparse
from pathlib import Path
import subprocess
import zlib

import numpy as np
import soundfile as sf

import watchsong
from workbench import RATE, rms

ROOT = Path(__file__).resolve().parents[2] / "assets/frontier/siren"


def sample_rate(key):
    # These three receiver feeds carry energy primarily below 1.5 kHz.
    # Keep the airy hatch, control transients and score at full bandwidth.
    return 12000 if key in ("drive", "bearing", "linkage") else RATE


def render(dest, key, music):
    # The narrow pressure feeds and air loops can use larger pages
    # and fewer bits. Preserve the fine attacks of the handheld levers.
    bed = False
    if music:
        x = watchsong.render(key)
    else:
        import foundry
        bed = key in foundry.BEDS
        x = foundry.render(key)
    assert x.ndim == 1 and np.isfinite(x).all() and np.max(abs(x)) < .79
    hz = sample_rate(key)
    quality = "3.4" if music else "1.75" if bed else "4.1"
    if hz != RATE:
        from scipy.signal import resample_poly
        x = resample_poly(x, hz, RATE, padtype="wrap")
        quality = "3.2"
    p = dest/(key+".ogg")
    serial = zlib.crc32(("The Last Span / "+key).encode()) & 0x7fffffff
    cmd = ["ffmpeg", "-v", "error", "-nostdin", "-threads", "1", "-f", "f32le",
           "-ac", "1", "-ar", str(hz), "-i", "pipe:0", "-threads", "1",
           "-filter_threads", "1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
           "-map_metadata", "-1", "-metadata", "license=GPL-3.0-or-later",
           "-metadata", "title=The Last Span / "+key, "-c:a", "libvorbis",
           "-q:a", quality, "-serial_offset", str(serial),
           "-page_duration", "480000" if bed else "162000", "-y", str(p)]
    subprocess.run(cmd, input=x.astype("<f4").tobytes(), check=True)
    y, rate = sf.read(p, dtype="float32")
    assert x.shape == y.shape and rate == hz and np.isfinite(y).all()
    print(f"{key:14s} {len(y)/hz:6.3f}s peak {np.max(abs(y)):.5f} "
          f"rms {20*np.log10(rms(y)):5.2f} dBFS edge {abs(y[0]-y[-1]):.6f}  {p.stat().st_size:7d} B",
          flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=ROOT)
    parser.add_argument("--only", choices=["music", "machinery", "imports"])
    parser.add_argument("takes", nargs="*")
    args = parser.parse_args()
    keys = watchsong.PARTS
    if args.only != "music":
        import foundry
        keys = foundry.TAKES if args.only == "machinery" else keys+foundry.TAKES
    if args.only == "imports":
        for key in keys:
            p = args.out/(key+".ogg.import")
            text = p.read_text()
            assert 'type="AudioStreamOggVorbis"' in text and text.count("\nloop=") == 1
            head, tail = text.split("\nloop=")
            state = "true" if key in watchsong.PARTS+tuple(foundry.BEDS) else "false"
            updated = head+"\nloop="+state+"\n"+tail.split("\n", 1)[1]
            if text != updated:
                p.write_text(updated)
        return
    args.out.mkdir(parents=True, exist_ok=True)
    for key in args.takes or keys:
        if key not in keys:
            parser.error("Unknown take "+key)
        render(args.out, key, key in watchsong.PARTS)
    print("Vorbis bytes", sum(p.stat().st_size for p in args.out.glob("*.ogg")))


if __name__ == "__main__":
    main()
