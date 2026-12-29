# SPDX-License-Identifier: GPL-3.0-or-later
"""Audit the written bars, shipped resources and native stereo fixture captures."""
import argparse
from pathlib import Path
import re
import subprocess

import numpy as np
import soundfile as sf
from scipy import signal

from bake import ROOT
from loft import RATE, energy as rms, smooth
from shutters import BAR, CHART, DESKS, LEAF, LENGTH, PARTS, PEN, QUAVER, notes
from trades import BEDS, MARKS, TAKES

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
    print(f"{sum(len(list(notes(row))) for row in (PEN,LEAF))} melody notes · {len(CHART)} bars · {LENGTH:g} s")
    assert len(set(KEYS)) == len(KEYS) == 62
    sizes_native = {}
    uid, sizes, worst, resources = set(), {}, 0., 0
    parts, gestures = {}, {}
    for key in KEYS:
        path = root / (key+".ogg")
        text = path.with_suffix(".ogg.import").read_text()
        assert b"license=gpl-3.0-or-later" in path.read_bytes().lower()
        assert f'source_file="res://assets/frontier/guildsong/{key}.ogg"' in text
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
        assert x.ndim == 1 and np.isfinite(x).all() and rate == RATE
        assert .014 < rms(x) < .18 and .085 < peak(x) < .95, key
        if key in BEDS:
            assert len(x) == round(BEDS[key]*rate), key
        edge = abs(x[0]-x[-1])
        if key in LOOPS:
            worst = max(worst, edge)
            assert edge < .025 and edge < 1.3*rms(np.diff(x)), (key, edge)
        else:
            assert max(abs(x[0]), abs(x[-1])) < .001
            if key[:-1] in MARKS:
                gestures[key] = x[:round(.72*rate)].copy()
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
        external = ("rill", "grove", "ridge")
        one_hall = sum(v for k, v in sizes_native.items() if k not in PARTS+external)
        one_hall += sum(max(sizes_native[a], sizes_native[b]) for a, b in DESKS)
        one_hall += max(sizes_native[k] for k in external)
        print(f"At most {one_hall:,} B of imported resources for any one visit")
    assert max(size, resources) < 5*1024**2
    # Compare actual decoded attacks, independent of file IDs and metadata.
    pairs = []
    for gesture in MARKS:
        c = np.corrcoef([gestures[gesture+str(i)] for i in range(3)])
        pairs.extend(abs(c[np.triu_indices(3,k=1)]))
    print(f"Greatest of {len(pairs)} pairwise attack correlations {max(pairs):.3f}")
    assert np.isfinite(pairs).all() and max(pairs) < .985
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
    """Listening reduction. Regional desks trade places over the three verses."""
    t = np.arange(len(parts["parlour"]), dtype=np.float32)/RATE
    turn = smooth((t-23.36)/.57)
    reprise = smooth((t-47.17)/.74)
    low = (1.-turn+reprise)*parts["parlour"]+(turn-reprise)*parts["bellows"]
    pen = (1.-turn+reprise)*parts["fiddle"]+(turn-reprise)*parts["hammers"]
    leaf = (1.-turn)*parts["flute"]+turn*parts["humming"]
    pen *= .94-.28*reprise
    leaf *= .66+.34*reprise
    left = .94*low+.78*pen+.41*leaf
    right = .54*low+.82*pen+leaf
    stereo = np.stack([left,right],axis=-1)
    encode(folder/"when-the-shutters-rise.ogg",stereo*min(1.,.79/peak(stereo)),RATE)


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
    full = label == "morning"
    assert duration >= (37.25 if full else 16.95)
    error = rms(real - (.75*music + .9*air + .9*fx))
    lines += ["", f"Length {duration:.3f} s. Residual against the three faders {db(error):.1f} dBFS.",
              "", "Levels in dBFS. Positive last column means more energy on the left.",
              "", "| Time | Event | Master peak | Music RMS | Room RMS | Effects RMS | Effects L−R |",
              "| ---: | --- | ---: | ---: | ---: | ---: | ---: |"]
    cues = [(.21,"Street",.98), (1.3,"Door",1.15)]
    if full:
        cues += [(3.48,"Ask",.98), (4.74,"Consent",.95), (5.78,"Sack",1.03),
                 (7.,"Stove",.75), (7.8,"Dough",.71), (8.896,"Rack",.71),
                 (11.8,"Second pair",.74), (15.,"Tray",1.17), (16.24,"Wrapping",.69),
                 (16.96,"Vellum",.79), (17.83,"Blinds",.93), (19.03,"Stylus",1.74),
                 (21.35,"Seal",.52), (23.,"Irrigation",1.27), (25.83,"Chart",.71),
                 (26.58,"Tube",.86), (27.72,"Primer",.31), (28.04,"Mist",1.04),
                 (29.168,"Glass",.45), (29.632,"Leaf",.71), (30.64,"Slide",.36),
                 (31.,"Pot",.94), (32.23,"Basket",1.05), (33.37,"Apron",1.03),
                 (35.5,"Exit",.72), (36.55,"Street again",.6)]
    else:
        cues += [(3.25,"Baker",.96), (4.52,"Botanist",.96), (5.78,"Three benches",1.4),
                 (7.49,"Crossing",2.36), (10.42,"Conversation",1.03),
                 (12.46,"Resume",1.15), (13.78,"Chart ready",.75),
                 (15.18,"Exit",.72), (16.19,"Street again",.66)]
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
    (folder/(label+".md")).write_text("# When the Shutters Rise · "+label+"\n\n"+"\n".join(lines)+"\n")
    if full:
        encode(folder/"work.ogg", .9*(air+fx), rate)
        for event in ["Dough","Rack","Second pair","Stylus","Seal","Primer","Mist","Glass","Leaf","Slide"]:
            assert levels[event][2] > -62., event
    else:
        assert stereo["Baker"] > 2. and stereo["Botanist"] < -2., stereo
        for i in range(3):
            assert levels["Conversation"][i] < levels["Crossing"][i]-4., "Speech priority"
    for edge in ("Street","Street again"):
        assert max(levels[edge][1:]) < -80., edge
    assert error < .00008, error
    return real, rate


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bank", type=Path, default=ROOT)
    parser.add_argument("--out", type=Path, help="isolated capture and listening folder")
    parser.add_argument("--staged", type=Path, help="staged project for imported resource sizes")
    parser.add_argument("--recordings", action="store_true", help="check the native mixes alone")
    args = parser.parse_args()
    if not args.recordings:
        parts = audit(args.bank, args.staged)
        if args.out:
            score(args.out, parts)
        return
    if not args.out:
        parser.error("pass --out with --recordings")
    visits = []
    for label in ("morning","evening"):
        real, rate = native(args.out, label)
        n = round(.19*rate)
        fade = smooth(np.linspace(0.,1.,n))[:,None]
        real[:n] *= fade
        real[-n:] *= fade[::-1]
        visits.append(real)
    encode(args.out/"first-shift.ogg", np.concatenate(visits), rate)


if __name__ == "__main__":
    main()
