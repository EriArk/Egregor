#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Inspect the original sole banks. Optional Godot bus captures yield listening files."""
import argparse
from pathlib import Path
import re
import subprocess

import numpy as np
from scipy import signal
import soundfile as sf

from render import BANK, HZ, MODELS, energy, lengths


def db(x):
    return 20*np.log10(np.maximum(1.e-9, x))


def peak(x):
    return db(np.abs(signal.resample_poly(x, 4, 1, axis=0)).max())


def bands(x):
    p = abs(np.fft.rfft(x))**2
    bins = np.fft.rfftfreq(len(x), 1/HZ)
    return np.histogram(bins, [0, 60, 160, 400, 1100, 4000, HZ/2], weights=p)[0]/p.sum()


def inspect(bank):
    total = 0
    unique = set()
    rows = []
    bad = []

    def check(ok, message):
        if not ok:
            bad.append(message)

    print("Surface   RMS250 step/soft/land   dBTP   energy % <60  60–160  160–400  400–1100  1.1–4k  >4k")
    for key in MODELS:
        path = bank / (key+".wav")
        total += path.stat().st_size
        wav, hz = sf.read(path)
        assert hz == HZ and wav.ndim == 1 and sf.info(path).subtype == "PCM_16"
        cuts = np.cumsum([0] + lengths(key))*HZ//1000
        assert cuts[-1] == len(wav)
        levels, peaks, colours = [], [], []
        xcorr = []
        for i, (a, b) in enumerate(zip(cuts, cuts[1:])):
            x = wav[a:b]
            key_i = f"{key}/{i}"
            unique.add(x.tobytes())
            rms = db(energy(x))
            tp = peak(x)
            colour = bands(x)
            front = np.flatnonzero(abs(x) > .06*abs(x).max())[0]*1000/HZ
            tail = db(abs(x[-HZ//200:]).max())
            check(np.all(x[:10] == 0.) and np.all(x[-10:] == 0.), key_i+" PCM edges")
            check(-25.5 < rms < -15., key_i+" energy")
            check(tp <= -2.7, f"{key_i} peak {tp:.2f}")
            check(tail < -37., f"{key_i} tail {tail:.1f}")
            if key != "detail":
                check(front < 21., f"{key_i} onset {front:.1f}")
                check(colour[0] < .073 and colour[-1] < .15, key_i+" extreme bands")
                check(colour[2:5].sum() > .29, key_i+" portable band")
                # Include the heel, weight shift and release of both boots.
                block = x[:int(HZ*.19)]
                xcorr.append(block / np.linalg.norm(block))
            levels.append(rms)
            peaks.append(tp)
            colours.append(colour)
            rows.append([tp, tail, front, *colour])
        if key != "detail":
            cross = np.array(xcorr) @ np.array(xcorr).T
            check(np.max(abs(cross-np.eye(len(cross)))) < .85, key+" duplicate")
        ranges = [(0, 6), (6, 9), (9, 12)] if key != "detail" else [(0, 6), (6, 9), (9, 15)]
        means = " ".join("%5.1f" % np.mean(levels[i:j]) for i, j in ranges)
        if key != "detail":
            check(min(levels[9:]) > max(levels[:9]) + 1.5, key+" weight of landing")
        print(f"{key:8} {means}    {max(peaks):6.2f}   ",
              "  ".join("%5.1f" % v for v in np.mean(colours, axis=0)*100))
    check(total < 2*1024**2, "size exceeded 2 MiB")
    check(len(unique) == len(rows) == 135, "duplicate PCM")
    mx = np.max(np.array(rows[:-len(lengths("detail"))]), axis=0)
    print(f"{total:,} B, {len(unique)} distinct impulses. Detail column groups are cloth, buckle, residue.")
    print(f"Ground bounds {mx[0]:.2f} dBTP, final 5 ms {mx[1]:.2f} dBFS, onset by {mx[2]:.2f} ms.")
    if bad:
        raise SystemExit("\n".join(bad))


def encode(path, x, hz):
    # Only listening copies use Vorbis. Keep raw bus levels, with a short fade
    # for the constant music and surf at the cut edges of the excerpt.
    n = round(hz*.067)
    ramp = np.linspace(0, 1, n)[:, None]
    x[:n] *= ramp
    x[-n:] *= ramp[::-1]
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-threads", "1",
                    "-f", "f32le", "-ac", "2", "-ar", str(hz), "-i", "pipe:0",
                    "-c:a", "libvorbis", "-q:a", "6", "-threads", "1", str(path)],
                   input=x.astype("<f4").tobytes(), check=True)


def guide(bank, out):
    """Controlled A/B sequence with identical pace and no additional layers."""
    stride = HZ*5//2
    order = [key for key in MODELS if key != "detail"]
    reel = np.zeros((len(order)*stride, 2), dtype=np.float32)
    cues = ["", "## Material comparison", "",
            "Each 2.5 s block of materials.ogg has the same dry sequence. "
            "Two heel rolls at 0.06 and 0.51 s, a soft placement at 0.96 s and "
            "a landing at 1.77 s use fixed gains of −11, −11, −15.4 and −7 dB. "
            "This is an offline reference before spatialisation, clothing or scene gain.",
            "", "| Seconds | Surface |", "| ---: | --- |"]
    for i, key in enumerate(order):
        raw, hz = sf.read(bank/(key+".wav"))
        assert hz == HZ
        cuts = np.cumsum([0]+lengths(key))*HZ//1000
        cues.append(f"| {2.5*i:.1f} | {key} |")
        for at, pick, level in ((.06, 1, -11), (.51, 4, -11), (.96, 7, -15.4), (1.77, 10, -7)):
            y = raw[cuts[pick]:cuts[pick+1]]
            start = i*stride+round(HZ*at)
            reel[start:start+len(y)] = y[:, None]*10**(level/20.)
    encode(out/"materials.ogg", reel, HZ)
    print(f"Comparison {len(reel)/HZ:.1f} s · {len(order)} materials")
    return cues


def listen(source, log, out, bank):
    text = log.read_text()
    assert re.search(r"SOLES \d+ checks, 0 failures", text)
    duration = re.search(r"ROUTE (\d+) Hz (\d+) frames", text)
    hz, n = map(int, duration.groups())
    cues = re.findall(r"CUE ([\d.]+) \| ([^\n]+)", text)
    lines = ["# Pilot field walk", "", "Continuous stereo through the game's bus layout. "
             "The Effects tap isolates the soles including the return from Engineering.",
             "", "| Bus | RMS dBFS | Peak dBTP |", "| --- | ---: | ---: |"]
    for bus in ("Master", "Effects"):
        x = np.fromfile(source/f"soles-{bus}-{hz}.f32", dtype="<f4").reshape(-1, 2)
        assert len(x) == n and np.isfinite(x).all()
        tp = peak(x)
        rms = db(np.sqrt(np.mean(x*x)))
        assert -49 < rms < -21 and tp < -4.
        print(f"{bus} {n/hz:.2f} s, {rms:.2f} dBFS, {tp:.2f} dBTP")
        lines.append(f"| {bus} | {rms:.2f} | {tp:.2f} |")
        if bus == "Effects":
            for i, (start, label) in enumerate(cues):
                end = float(cues[i+1][0]) if i+1 < len(cues) else n/hz
                part = x[round(float(start)*hz):round(end*hz)]
                assert db(abs(part).max()) > -45., label
        encode(out/("walk.ogg" if bus == "Master" else "contacts.ogg"), x, hz)
    lines += ["", "| Seconds | Contact |", "| ---: | --- |"]
    lines += [f"| {float(t):.2f} | {label} |" for t, label in cues]
    lines += guide(bank, out)
    (out/"cues.md").write_text("\n".join(lines)+"\n")


if __name__ == "__main__":
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("--bank", type=Path, default=BANK)
    args.add_argument("--listen", nargs=3, type=Path, metavar=("USER_DIR", "LOG", "OUT"))
    opts = args.parse_args()
    if opts.listen:
        listen(*opts.listen, opts.bank)
    else:
        inspect(opts.bank)
