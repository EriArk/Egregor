# SPDX-License-Identifier: GPL-3.0-or-later
"""Audit the written bars, shipped resources and native stereo fixture captures."""
import argparse
from pathlib import Path
import re
import subprocess

import numpy as np
import soundfile as sf
from scipy import signal

from bake import ROOT, sample_rate
from foundry import BEDS, TAKES
from watchsong import BAR, CHART, LENGTH, PARTS, QUAVER, call
from workbench import RATE, ease, rms

KEYS = PARTS+TAKES
LOOPS = PARTS+tuple(BEDS)


def db(x):
    return 20*np.log10(max(1.e-8, x))


def peak(x):
    return max(abs(x.max()), abs(x.min()))


def identify(key, wave):
    """Compare each played bar with every rotation of the shared harmonic chart."""
    size = round(BAR*QUAVER*RATE)
    f = np.fft.rfftfreq(size, 1./RATE)
    band = (f >= 43.) & (f <= 1090.)
    classes = np.rint(69.+12.*np.log2(f[band]/440.)).astype(int) % 12
    wanted = np.array([[n in {pitch % 12 for pitch in chord} for n in range(12)] for chord in CHART])
    window = np.hanning(size)
    chroma = []
    for section in wave.reshape(len(CHART), size):
        power = abs(np.fft.rfft(section*window)[band])**2
        chroma.append(np.bincount(classes, weights=power/max(.00001, power.sum()), minlength=12))
    fit = [(chroma*np.roll(wanted, shift, axis=0)).sum()/len(CHART) for shift in range(len(CHART))]
    print(f"{key:10s} in phase {fit[0]:.1%}  next {max(fit[1:]):.1%}")
    assert np.argmax(fit) == 0 and fit[0] > .51, key


def audit(root, staged):
    print(f"{len(list(call()))} melody notes · {len(CHART)} bars · {LENGTH:g} s")
    assert len(set(KEYS)) == len(KEYS) == 38
    sizes_native = {}
    uid, sizes, worst, resources = set(), {}, 0., 0
    parts = {}
    for key in KEYS:
        path = root / (key+".ogg")
        text = path.with_suffix(".ogg.import").read_text()
        assert b"license=gpl-3.0-or-later" in path.read_bytes().lower()
        assert f'source_file="res://assets/frontier/siren/{key}.ogg"' in text
        assert "loop="+str(key in LOOPS).lower() in text and "loop_offset=0" in text
        token = re.search(r'^uid="(uid://\w+)"', text, re.M)[1]
        assert token not in uid
        uid.add(token)
        sizes[key] = path.stat().st_size
        if staged:
            rel = re.search(r'^path="res://([^"]+)"', text, re.M)[1]
            sizes_native[key] = (staged / rel).stat().st_size
            resources += sizes_native[key]
        x, rate = sf.read(path, dtype="float32")
        assert x.ndim == 1 and np.isfinite(x).all() and rate == sample_rate(key)
        assert .014 < rms(x) < .18 and .085 < peak(x) < .95, key
        if key in BEDS:
            assert len(x) == round(BEDS[key]*rate), key
        edge = abs(x[0]-x[-1])
        if key in LOOPS:
            worst = max(worst, edge)
            assert edge < .025 and edge < 1.3*rms(np.diff(x)), (key, edge)
        else:
            assert max(abs(x[0]), abs(x[-1])) < .001
        if key in PARTS:
            assert len(x) == round(LENGTH*RATE)
            identify(key, x)
            parts[key] = x
        print(f"{key:10s} {len(x)/rate:6.3f}s {db(rms(x)):6.1f} dBFS "
              f"peak {db(peak(x)):5.1f}  seam {edge:.6f}  {sizes[key]:7d} B")
    size = sum(sizes.values())
    print(f"{len(uid)} original takes, {len(LOOPS)} loops, largest decoded seam {worst:.6f}")
    print(f"Source {size:,} B")
    if staged:
        print(f"Godot imported resources {resources:,} B")
        for family, solo in [("cinder", "brass"), ("prism", "lens"), ("sounding", "reed")]:
            roles = {"cinder","prism","sounding","answer_cinder","answer_prism","answer_sounding",
                     "brass","lens","reed","winder","scroll","breather"}
            base = sum(v for k, v in sizes_native.items() if k not in roles)
            base += sum(sizes_native[k] for k in [family, "answer_"+family, solo])
            job = max(sizes_native[k] for k in ["scroll","breather","winder"])
            print(f"At most {base+job:,} B of imported resources for {family}")
    assert max(size, resources) < 3*1024**2
    return parts


def encode(path, x, rate):
    cmd = ["ffmpeg", "-nostdin", "-v", "error", "-threads", "1", "-f", "f32le",
           "-ar", str(rate), "-ac", "2", "-i", "pipe:0", "-threads", "1",
           "-filter_threads", "1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
           "-c:a", "libvorbis", "-q:a", "6", "-metadata", "license=GPL-3.0-or-later",
           "-y", str(path)]
    subprocess.run(cmd, input=x.astype("<f4").tobytes(), check=True)
    decoded, sr = sf.read(path, dtype="float32")
    assert sr == rate and decoded.shape == x.shape and peak(decoded) < .92, path


def score(folder, parts):
    """A studio reduction in three eight-bar statements for comparing the callers."""
    t = np.arange(len(parts["beams"]), dtype=np.float32) / RATE
    iris = ease((t-23.49)/.53)
    bell = ease((t-47.54)/.51)
    lead = (1.-iris)*parts["brass"]+.89*(iris-bell)*parts["lens"]+bell*parts["reed"]
    pulse = ease((t-3.4)/3.1)-ease((t-61.8)/4.1)
    travel = pulse*parts["travel"]
    left = .83*parts["beams"]+.46*lead+.71*travel
    right = .48*parts["beams"]+.96*lead+.61*travel
    stereo = np.stack([left, right], axis=-1)
    encode(folder/"the-last-span.ogg", stereo*min(1., .79/peak(stereo)), RATE)


def native(folder, label):
    master, = folder.glob(label+"-Master-*.f32")
    rate = int(master.stem.split("-")[-1])
    channels = {}
    lines = ["| Bus | RMS dBFS | 4× peak dBTP |", "| --- | ---: | ---: |"]
    for channel in ["Master", "Music", "Ambience", "Effects"]:
        path = folder/f"{label}-{channel}-{rate}.f32"
        x = np.fromfile(path, dtype="<f4").reshape((-1, 2))
        assert np.isfinite(x).all()
        channels[channel] = x
        top = peak(signal.resample_poly(x, 4, 1, axis=0))
        lines.append(f"| {channel} | {db(rms(x)):.2f} | {db(top):.2f} |")
        assert .005 < top < .83, (channel, top)
    real, music, air, fx = channels.values()
    duration = len(real)/rate
    full = label == "cinder"
    assert duration >= (34. if full else 20.)
    error = rms(real - (.75*music + .9*air + .9*fx))
    lines += ["", f"Length {duration:.3f} s. Residual against the three faders {db(error):.1f} dBFS.",
              "", "Levels in dBFS. Positive last column means more energy on the left.",
              "", "| Time | Event | Master peak | Music RMS | Room RMS | Effects RMS | Effects L−R |",
              "| ---: | --- | ---: | ---: | ---: | ---: | ---: |"]
    cues = [(.23, "Outside", .92), (1.4, "Lift", 1.18)]
    if full:
        cues += [(3.4, "Chart", 1.2), (5., "Start", .91),
                 (6.5, "Select left", .57), (7.3, "Port", .98), (8.5, "Ferry", .94),
                 (9.6, "Select crown", .64), (10.45, "Upper", 1.12),
                 (11.9, "Stand by", .81), (12.98, "Hold", 1.48), (14.6, "Release", .87),
                 (16.4, "Select right", .56), (17.15, "Starboard", 1.12),
                 (18.51, "Braking", 1.83), (20.5, "Clamps", 1.1), (21.78,"Linkage", .85),
                 (22.78, "Three shoes", .67), (23.5,"Weight", 1.02), (24.65,"Unseal", 1.23),
                 (26.36, "Hatch", .66), (27.1,"Welcome", 1.64), (29.05, "Officer", 1.06),
                 (31.1, "Room", .85), (32., "Close", .72), (33.13, "Outside", .79)]
    else:
        cues += [(3., "Start", .82), (3.9,"Select left", .58), (4.65,"Port", .98),
                 (5.8,"Select crown", .6), (6.55,"Upper", 1.), (7.7,"Select right", .59),
                 (8.45,"Starboard", 1.1), (10., "Clamps", .91), (11.11,"Linkage", 1.),
                 (12.28, "Three shoes", .67), (13.,"Weight", .5), (13.52,"Unseal", 1.37),
                 (15.24, "Hatch", .46), (15.72,"Welcome", 1.72), (18., "Close", .8),
                 (19.13, "Outside", .76)]
    stereo, levels = {}, {}
    for at, name, span in cues:
        section = slice(round(rate*at), round(rate*(at+span)))
        a, b, c, d = [x[section] for x in channels.values()]
        bearing = db(rms(d[:, 0])) - db(rms(d[:, 1]))
        stereo[name] = bearing
        levels[name] = (db(rms(b)), db(rms(c)), db(rms(d)))
        lines.append(f"| {at:.2f} | {name} | {db(peak(a)):.2f} | {db(rms(b)):.2f} | "
                     f"{db(rms(c)):.2f} | {db(rms(d)):.2f} | {bearing:+.1f} |")
    print("\n".join(lines))
    (folder/(label+".md")).write_text("# The Last Span · "+label+"\n\n"+"\n".join(lines)+"\n")
    encode(folder/(label+".ogg"), real, rate)
    if full:
        encode(folder/"machinery.ogg", .9*(air+fx), rate)
        assert levels["Braking"][1] > levels["Hold"][1]+2., "Mass through glass"
        assert levels["Welcome"][0] > levels["Officer"][0]+4., "Speech priority"
    assert stereo["Select left"] > 1. and stereo["Select right"] < -1., stereo
    assert levels["Outside"][1] < -80. and levels["Outside"][2] < -80.
    for event in ["Three shoes", "Hatch", "Welcome", "Linkage", "Port", "Upper", "Starboard"]:
        assert levels[event][2] > -62., event
    assert error < .00008, error
    return real, rate


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--assets", type=Path, default=ROOT)
    parser.add_argument("--qa", type=Path, help="isolated capture and listening folder")
    parser.add_argument("--staged", type=Path, help="staged project for imported resource sizes")
    parser.add_argument("--captures-only", action="store_true", help="check the native mixes alone")
    args = parser.parse_args()
    if args.captures_only and not args.qa:
        parser.error("pass --qa with --captures-only")
    if not args.captures_only:
        parts = audit(args.assets, args.staged)
        if args.qa:
            score(args.qa, parts)
    if args.qa:
        takes = []
        for label in ["cinder", "prism", "sounding"]:
            if list(args.qa.glob(label+"-Master-*.f32")):
                real, rate = native(args.qa, label)
                n = round(.19*rate)
                fade = ease(np.linspace(0., 1., n))[:, None]
                real[:n] *= fade
                real[-n:] *= fade[::-1]
                takes.append(real)
        if args.captures_only:
            assert len(takes) == 3
        if len(takes) == 3:
            encode(args.qa/"skyharbour.ogg", np.concatenate(takes), rate)


if __name__ == "__main__":
    main()
