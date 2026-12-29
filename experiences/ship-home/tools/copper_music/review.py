#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Audit the written score, final recordings, acoustic bank and optional native taps."""
import argparse
from pathlib import Path
import re
import subprocess

import numpy as np
from scipy import signal
import soundfile as sf

from music import BARS, CHART, FRAMES, RATE, SCORES, TARGET, check
from frontier import SCORES as FRONTIER
from frontier_check import MUSIC, db, join, rms
from render import meter
from suite import BAR, QUAVER, SCORES as ORIGINALS
from sound import LOOPS, MACHINES, ROLES, TAKES, RATE as SITE_RATE

BARSIZE = round(BAR * QUAVER * RATE)
ZONES = {"cg_watermark": "copper", "cg_small_rivers": "copper_flow"}
EARLIER = [*ORIGINALS, *FRONTIER, "leaves_in_orbit", "a_shared_horizon"]


def metadata(path, loop, ids, require):
    assert b"license=gpl-3.0-or-later" in path.read_bytes().lower(), path
    cfg = path.with_suffix(".ogg.import")
    if not cfg.exists() and not require:
        return
    text = cfg.read_text()
    assert f'source_file="res://assets/audio/{path.parent.name}/{path.name}"' in text
    assert "loop=" + str(loop).lower() in text and "loop_offset=0" in text
    uid = re.search(r'^uid="(uid://\w+)"', text, re.M)[1]
    assert uid not in ids
    ids.add(uid)


def chart(name, mono):
    """Match a chromagram of each rendered pass to every chart rotation."""
    f = np.fft.rfftfreq(BARSIZE, 1./RATE)
    active = (f >= 43.) & (f <= 1250.)
    classes = np.rint(69 + 12*np.log2(f[active]/440.)).astype(int) % 12
    chords = np.array([[k in {p % 12 for p in chord} for k in range(12)] for chord in CHART])
    w = np.hanning(BARSIZE)
    chroma = []
    for segment in mono.reshape(BARS, BARSIZE):
        power = abs(np.fft.rfft(segment*w)[active])**2
        chroma.append(np.bincount(classes, weights=power/power.sum(), minlength=12))
    for i, take in enumerate(np.split(np.asarray(chroma), 2), 1):
        fits = [(take*np.roll(chords, n, axis=0)).sum()/len(CHART) for n in range(len(CHART))]
        print(f"  Pass {i} · {fits[0]:.1%} chord tones · nearest alternative {max(fits[1:]):.1%}")
        assert np.argmax(fits) == 0 and fits[0] > .65, (name, i, fits)


def music(path, caps):
    key = path.stem
    check(key)
    x, sr = sf.read(path, dtype="float32")
    assert sr == RATE and x.shape == (FRAMES, 2) and np.isfinite(x).all()
    mono = x.mean(axis=1)
    fold = db(rms(mono)/rms(x))
    a, b = mono.reshape(2, -1)
    similarity = np.corrcoef(a, b)[0, 1]
    n = sr//20
    diff = np.diff(np.concatenate((x[-n:], x[:n])), axis=0)
    edge = np.max(abs(diff[n-1])/np.std(diff, axis=0))
    level_step = db(rms(x[:n])/rms(x[-n:]))
    quietest = db(min(rms(segment) for segment in mono.reshape(BARS, BARSIZE)))
    level, span, peak = meter(path)
    print(f"  {level} LUFS · {span} LU range · {peak} dBTP · mono {fold:+.2f} dB · "
          f"variation r {similarity:+.3f} · quietest bar {quietest:.1f} dBFS")
    print(f"  Join {edge:.2f}× local RMS slope · 50 ms change {level_step:+.2f} dB")
    assert abs(level-TARGET[key]) <= .4 and peak <= -3.5, key
    assert -2.8 < fold < .0 and abs(similarity) < .6 and quietest > -41., key
    assert edge < 4. and abs(level_step) < 4., key
    chart(key, mono)
    if caps:
        matches = sorted(caps.glob(f"wrap-{ZONES[key]}-*.f32"))
        assert matches, "Missing engine join for " + key
        for file in matches:
            join(key, mono, file)
    return mono, peak


def exchanges(pair):
    """Cross each variation with all eight older arrangements and its twin.

    Compare measured mono power with the power expected from independent
    players. Downbeats 1..48 include the 72 s change and the 144 s wrap.
    """
    changes, bounds = [], []
    gains = []
    for n in (BARSIZE//4, BARSIZE//2, BARSIZE):
        theta = np.linspace(0., np.pi*.5, n, dtype=np.float32)
        gains.append((np.cos(theta), np.sin(theta)))
    for key in [*EARLIER, "cg_small_rivers"]:
        if key in pair:
            x, peak = pair[key]
        else:
            path = MUSIC / (key + ".ogg")
            x, sr = sf.read(path, dtype="float32")
            assert sr == RATE
            x = x.mean(axis=1)
            if key in ORIGINALS:
                x = np.tile(x[:FRAMES//2], 2)
            peak = meter(path)[2]
        for other, (y, other_peak) in pair.items():
            if other == key:
                continue
            bound = np.hypot(10**((peak+.05)/20), 10**((other_peak+.05)/20))
            bounds.append(db(bound*.445))
            for leave, enter in ((x, y), (y, x)):
                for l, r in gains:
                    for end in range(BARSIZE, FRAMES+1, BARSIZE):
                        a = leave[end-len(l):end]*l
                        b = enter[end-len(r):end]*r
                        power = np.sum((a+b)**2)/(np.sum(a*a) + np.sum(b*b))
                        changes.append(db(np.sqrt(power)))
    print(f"{len(changes)} directional mono exchanges · {min(changes):+.2f} to {max(changes):+.2f} dB"
          f" · {len(bounds)} pairs bounded by {max(bounds):.2f} dBTP after deck gain")
    assert min(changes) > -3.5 and max(bounds) < -6.


def sites(folder, ids, require):
    sizes = {}
    assert {p.stem for p in folder.glob("*.ogg")} == set(TAKES)
    for key in TAKES:
        path = folder / (key+".ogg")
        metadata(path, key in LOOPS, ids, require)
        sizes[key] = path.stat().st_size
        x, sr = sf.read(path)
        assert sr == SITE_RATE and x.ndim == 1 and np.isfinite(x).all(), path
        peak = np.max(abs(signal.resample_poly(x, 4, 1)))
        slope = abs(x[0]-x[-1])/rms(np.diff(x))
        f, power = signal.welch(x, sr, nperseg=4096)
        bright = power[f > 4000].sum()/power.sum()
        print(f"{key:14s} {db(rms(x)):5.1f} dBFS · {db(peak):5.2f} dBTP"
              f" · seam {slope:5.2f}× · >4k {bright:.1%}")
        assert .034 < rms(x) < .18 and .22 < peak < .81 and bright < .21, key
        if key in LOOPS:
            assert slope < 1.6 and abs(x[0]-x[-1]) < .04, key
        else:
            assert max(abs(x[0]), abs(x[-1])) < .001, key
    fixed = sum(sizes[k] for k in ("siphon", "flume", "bypass", "hand_stop"))
    largest = max(sizes["air_"+r]+sizes["hand_"+r] for r in ROLES)+max(sizes[k] for k in MACHINES)
    print(f"Site bank {sum(sizes.values()):,} B · per-site upper bound {fixed+largest:,} B")
    return sum(sizes.values())


def encode(path, x, sr):
    cmd = ["ffmpeg", "-v", "error", "-nostdin", "-threads", "1", "-f", "f32le", "-ar", str(sr),
           "-ac", "2", "-i", "pipe:0", "-filter_threads", "1", "-threads", "1", "-c:a", "libvorbis",
           "-q:a", "6", "-metadata", "license=GPL-3.0-or-later", "-y", str(path)]
    subprocess.run(cmd, input=x.astype("<f4").tobytes(), check=True)
    decoded, rate = sf.read(path, dtype="float32")
    assert rate == sr and decoded.shape == x.shape and np.max(abs(decoded)) < .91


def listen(caps, log, dest):
    report = log.read_text()
    sr, frames = map(int, re.search(r"REEL (\d+) Hz (\d+) frames", report).groups())
    cues = [(float(t), label) for t, label in re.findall(r"^CUE ([.\d]+) \| (.+)$", report, re.M)]
    assert len(cues) == 9
    sheet = ["# Copper Gardens · short listening route", "",
             "Real stereo Master, two original movements on the shared transport and live site audio. "
             "The two conversations use the game’s existing Chubrik gestures. "
             "An isolated host moves through the five places without a saved pilot or gameplay clock.", "",
             "| Channel | RMS dBFS | 4× peak dBTP |", "| --- | ---: | ---: |"]
    buses = {}
    for channel in ("Master", "Music", "Ambience", "Effects"):
        path = caps / f"gardens-{channel}-{sr}.f32"
        x = np.fromfile(path, dtype="<f4").reshape((-1, 2))
        assert frames == len(x) and np.isfinite(x).all()
        buses[channel] = x
        peak = np.max(abs(signal.resample_poly(x, 4, 1, axis=0)))
        print(f"{channel:12s} {db(rms(x)):.2f} dBFS · {db(peak):.2f} dBTP")
        assert .008 < peak < .77
        sheet.append(f"| {channel} | {db(rms(x)):.2f} | {db(peak):.2f} |")
    sheet.extend(["", "The bus taps precede the player's faders. Master includes the game layout. "
                  "Cue times are host seconds, before audio buffer latency.", "",
                  "| Start | Scene | Master peak dBFS | Music RMS | Ambience RMS | Effects RMS |",
                  "| ---: | --- | ---: | ---: | ---: | ---: |"])
    for (t, title), end in zip(cues, [p[0] for p in cues[1:]]+[frames/sr]):
        span = slice(round(t*sr), round(end*sr))
        master, score, air, fx = (v[span] for v in buses.values())
        sheet.append(f"| {t:.2f} | {title} | {db(np.max(abs(master))):.1f} | {db(rms(score)):.1f}"
                     f" | {db(rms(air)):.1f} | {db(rms(fx)):.1f} |")
        assert rms(air) > .0001 and rms(score) > .0001 and rms(fx) > .0001, title
    dest.mkdir(parents=True, exist_ok=True)
    encode(dest/"waterworks.ogg", buses["Master"], sr)
    encode(dest/"site-and-voices.ogg", .9*(buses["Ambience"]+buses["Effects"]), sr)
    (dest/"cues.md").write_text("\n".join(sheet)+"\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--audio", type=Path, default=MUSIC.parent)
    parser.add_argument("--wraps", type=Path)
    parser.add_argument("--listen", type=Path, nargs=3, metavar=("CAPTURES", "LOG", "DEST"))
    parser.add_argument("--only", choices=["music", "sites", "captures"])
    args = parser.parse_args()
    ids = set()
    budget = 0
    if args.only in (None, "music", "captures"):
        pair = {}
        for name in SCORES:
            path = args.audio / "music" / (name+".ogg")
            metadata(path, True, ids, args.audio == MUSIC.parent)
            budget += path.stat().st_size
            pair[name] = music(path, args.wraps)
        if args.only != "captures":
            exchanges(pair)
        print(f"Two movements {budget:,} B")
    if args.only in (None, "sites"):
        budget += sites(args.audio / "copper_music", ids, args.audio == MUSIC.parent)
    if not args.only:
        print(f"Overall {budget:,} B · {len(ids)} imported UIDs")
        assert budget < 6*1024**2
    if args.listen:
        listen(*args.listen)
