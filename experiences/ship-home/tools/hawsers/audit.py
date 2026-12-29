#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Check imported takes and optionally assemble a private listening pair."""
import argparse
from pathlib import Path
import re
import subprocess

import numpy as np
from scipy import signal
import soundfile as sf

from render import BANK, LOOPS
from yard import RATE, rms

AUDIO = Path(__file__).resolve().parents[2] / "assets" / "audio" / "hawsers"
BENCHES = ["sieve", "chuck", "press"]


def db(value):
    return 20 * np.log10(max(value, 1.e-6))


def true_peak(x):
    return np.max(np.abs(signal.resample_poly(x, 4, 1, axis=0)))


def audit(folder):
    assert set(p.stem for p in folder.glob("*.ogg")) == set(BANK)
    sizes = {}
    uids = set()
    print("Take          RMS   4x dBTP    seam / typical slope    > 4 kHz")
    for key in BANK:
        path = folder / (key + ".ogg")
        data = path.read_bytes()
        assert b"license=gpl-3.0-or-later" in data.lower(), key
        sizes[key] = len(data)
        cfg = path.with_suffix(".ogg.import")
        if cfg.exists() or folder == AUDIO:
            text = cfg.read_text()
            assert f'source_file="res://assets/audio/hawsers/{key}.ogg"' in text
            assert "loop=" + str(key in LOOPS).lower() in text and "loop_offset=0" in text
            uid = re.search(r'^uid="(uid://\w+)"', text, re.M)[1]
            assert uid not in uids
            uids.add(uid)
        x, sr = sf.read(path)
        assert x.ndim == 1 and sr == RATE and np.isfinite(x).all(), key
        peak = true_peak(x)
        slope = abs(x[0]-x[-1]) / rms(np.diff(x))
        f, power = signal.welch(x, sr, nperseg=4096)
        top = power[f > 4000].sum() / power.sum()
        print(f"{key:10s} {db(rms(x)):6.1f} {db(peak):8.2f} {slope:14.3f}"
              f" {100*top:18.2f} %", flush=True)
        assert .04 < rms(x) < .18 and .23 < peak < .83 and top < .2, key
        if key in LOOPS:
            assert slope < 1.5 and abs(x[-1] - x[0]) < .04, key
        else:
            assert max(abs(x[0]), abs(x[-1])) < .001, key
    total = sum(sizes.values())
    trades = [sizes[k] for k in BENCHES]
    print(f"Bank {total:,} B, max per landing {total - sum(trades) + max(trades):,} B"
          f" before import. {len(uids)} distinct import UIDs.")
    assert total < 1024**2


def encode(path, audio, sr):
    channels = 1 if audio.ndim == 1 else audio.shape[1]
    cmd = ["ffmpeg", "-nostdin", "-v", "error", "-threads", "1",
           "-f", "f32le", "-ac", str(channels), "-ar", str(sr), "-i", "pipe:0",
           "-filter_threads", "1", "-threads", "1", "-c:a", "libvorbis", "-q:a", "6",
           "-metadata", "license=GPL-3.0-or-later", "-y", str(path)]
    subprocess.run(cmd, input=audio.astype("<f4").tobytes(), check=True)
    decoded, check_rate = sf.read(path)
    assert check_rate == sr and decoded.shape == audio.shape and np.max(np.abs(decoded)) < .94


def isolation(folder, dest, sheet):
    """Individual decoded contacts and loop excerpts with just end fades."""
    items = [("wash", 3.7), ("fenders", 6.), ("cast", 0), ("screw", 2.8), ("dock", 0),
             ("clutch", 0), ("motor", 2.25), ("hoist", 2.3), ("taut", 0), ("turn", 2.7),
             ("pin", 0), ("lower", 2.1), ("skid", 0), ("release", 0), ("open", 0),
             ("sieve", 3.5), ("chuck", 3.5), ("press", 3.5)]
    pieces = []
    offset = 0
    sheet.extend(["", "## isolated.ogg", "", "Mono source takes, no game gain. Loops are excerpts.",
                  "", "| Start | Take | Duration |", "| ---: | --- | ---: |"])
    for key, seconds in items:
        x, _ = sf.read(folder / (key + ".ogg"))
        if seconds > 0:
            x = x[:round(seconds*RATE)]
            fade = np.linspace(0., 1., round(.055 * RATE))
            x[:len(fade)] *= fade
            x[-len(fade):] *= fade[::-1]
        gap = np.zeros(round(.36*RATE))
        pieces.extend([x, gap])
        sheet.append(f"| {offset/RATE:.2f} | {key} | {len(x)/RATE:.2f} |")
        offset += len(x) + len(gap)
    encode(dest / "isolated.ogg", np.concatenate(pieces), RATE)


def route(folder, capture, log, dest):
    report = log.read_text()
    sr, frames = map(int, re.search(r"REEL (\d+) Hz (\d+) frames", report).groups())
    sheet = ["# Hawsers · listening notes", "", "## landing.ogg", "",
             "Actual 3D Master capture, stereo, isolated landing and short crossing. "
             "The pilot looks out to sea. No voice, global tide, music or visual scene is mounted. "
             "Times are seconds at the host tick. The buffers add a little latency.", "",
             "| Bus | RMS dBFS | 4× peak dBTP |", "| --- | ---: | ---: |"]
    taps = {}
    for name in ("Master", "Effects", "Ambience"):
        path = capture / f"hawsers-{name}-{sr}.f32"
        x = np.fromfile(path, dtype="<f4").reshape((-1, 2))
        assert len(x) == frames and np.isfinite(x).all()
        taps[name] = x
        peak = true_peak(x)
        print(f"{name:12s} {db(rms(x)):.2f} dBFS, {db(peak):.2f} dBTP")
        assert .01 < peak < .68
        sheet.append(f"| {name} | {db(rms(x)):.2f} | {db(peak):.2f} |")
    cues = [(float(t), label) for t, label in re.findall(r"^CUE ([.\d]+) \| (.+)$", report, re.M)]
    sheet.extend(["", "| Start | Action | Master peak dBFS | Effects RMS | Ambience RMS |",
                  "| ---: | --- | ---: | ---: | ---: |"])
    stereo = []
    for (at, title), end in zip(cues, [p[0] for p in cues[1:]]+[frames/sr]):
        span = slice(round(at*sr), round(end*sr))
        master, effects, air = (taps[k][span] for k in ("Master", "Effects", "Ambience"))
        left, right = (db(rms(master[:, ch])) for ch in [0, 1])
        stereo.append(right - left)
        sheet.append(f"| {at:.2f} | {title} | {db(np.max(abs(master))):.1f}"
                     f" | {db(rms(effects)):.1f} | {db(rms(air)):.1f} |")
        print(f"{at:5.2f}  {title:40s}  FX {db(rms(effects)):6.1f}  "
              f"AIR {db(rms(air)):6.1f}  R-L {right-left:5.1f} dB")
    assert len(cues) == 15 and stereo[5] > 1. and stereo[13] < -1.
    dest.mkdir(parents=True, exist_ok=True)
    encode(dest / "landing.ogg", taps["Master"], sr)
    isolation(folder, dest, sheet)
    (dest / "cues.md").write_text("\n".join(sheet) + "\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", nargs="?", type=Path, default=AUDIO)
    parser.add_argument("--listen", nargs=3, type=Path, metavar=("CAPTURES", "LOG", "DEST"))
    args = parser.parse_args()
    audit(args.folder)
    if args.listen:
        route(args.folder, *args.listen)
