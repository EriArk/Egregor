# SPDX-License-Identifier: GPL-3.0-or-later
"""Audit the written bars, shipped resources and native stereo fixture captures."""
import argparse
from pathlib import Path
import re
import subprocess

import numpy as np
import soundfile as sf
from scipy import signal

from bake import KEYS, LOOPS, ROOT
from ensemble import BAR, CHART, COMPANY, EARTHEN, FELT, LENGTH, MUSIC, QUAVER, notes
from resonance import RATE, energy, smooth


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
    for part in [EARTHEN, FELT, COMPANY]:
        assert len(list(notes(part))) >= 50
    uid, sizes, worst, resources = set(), {}, 0., 0
    parts = {}
    for key in KEYS:
        path = root / (key+".ogg")
        text = path.with_suffix(".ogg.import").read_text()
        assert b"license=gpl-3.0-or-later" in path.read_bytes().lower()
        assert f'source_file="res://assets/audio/cantina/{key}.ogg"' in text
        assert "loop="+str(key in LOOPS).lower() in text and "loop_offset=0" in text
        token = re.search(r'^uid="(uid://\w+)"', text, re.M)[1]
        assert token not in uid
        uid.add(token)
        sizes[key] = path.stat().st_size
        if staged:
            rel = re.search(r'^path="res://([^"]+)"', text, re.M)[1]
            resources += (staged / rel).stat().st_size
        x, rate = sf.read(path, dtype="float32")
        assert x.ndim == 1 and np.isfinite(x).all() and rate == RATE
        assert .022 < energy(x) < .18 and .12 < peak(x) < .95, key
        edge = abs(x[0]-x[-1])
        if key in LOOPS:
            worst = max(worst, edge)
            assert edge < .025 and edge < 1.3*energy(np.diff(x)), (key, edge)
        else:
            assert max(abs(x[0]), abs(x[-1])) < .001
        if key in MUSIC:
            assert len(x) == round(LENGTH*RATE)
            identify(key, x)
            parts[key] = x
        print(f"{key:10s} {len(x)/rate:6.3f}s {db(energy(x)):6.1f} dBFS "
              f"peak {db(peak(x)):5.1f}  seam {edge:.6f}  {sizes[key]:7d} B")
    size = sum(sizes.values())
    local = size - min(sizes["earthen"], sizes["felt"]) - min(sizes["street"], sizes["canal"])
    print(f"{len(uid)} original takes, {len(LOOPS)} loops, largest decoded seam {worst:.6f}")
    print(f"Source {size:,} B · one house at most {local:,} B of Vorbis")
    if staged:
        print(f"Godot imported resources {resources:,} B")
    assert max(size, resources) < 4.5*1024**2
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


def recital(folder, parts):
    """A listening edit across the two households, written out on one common clock."""
    t = np.arange(len(parts["thumb"]), dtype=np.float32) / RATE
    change = smooth((t-23.49)/.53) - smooth((t-47.54)/.51)
    tune = .75*(1.-change)*parts["earthen"]+.82*change*parts["felt"]
    supper = .61*smooth((t-47.18)/1.42)*parts["company"]
    left = .87*parts["thumb"]+.44*tune+.74*supper
    right = .48*parts["thumb"]+.88*tune+.68*supper
    stereo = np.stack([left, right], axis=-1)
    encode(folder/"recital.ogg", stereo * min(1., .78/peak(stereo)), RATE)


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
        lines.append(f"| {channel} | {db(energy(x)):.2f} | {db(top):.2f} |")
        assert .005 < top < .83, (channel, top)
    real, music, air, fx = channels.values()
    duration = len(real)/rate
    long_take = label == "record"
    assert duration >= (42. if long_take else 21.)
    error = energy(real - (.75*music + .9*air + .9*fx))
    lines += ["", f"Length {duration:.3f} s. Residual against the three faders {db(error):.1f} dBFS.",
              "", "| Time | Movement | Master peak | Music RMS | Room RMS | Hands RMS | Hands L−R |",
              "| ---: | --- | ---: | ---: | ---: | ---: | ---: |"]
    cues = [(0.26, "Outside", 1.), (1.5, "Door", .98), (3.26, "Ensemble", 1.75),
            (5.2, "Fruit", .78), (7.1, "Leaves", .78), (8.6, "Berries", .86),
            (12.1, "Turn", .84), (13.4, "Return", .85), (15.8, "Simmer", 1.44)]
    if long_take:
        cues += [(18.5, "Bell", 1.65), (21., "Left seat", .97), (22.5, "Right seat", .97),
                 (24.5, "Serving", 1.49), (27.25, "Cups", 1.1), (30., "Conversation", 1.9),
                 (33.4, "Supper", 4.8), (40.63, "Outside", 1.2)]
    else:
        cues = cues[:3]+[(5.5, "Right seat", .97), (9.1, "Cups", 1.), (10.2, "Answer", .84),
                         (11.6, "Dusk", 4.3), (19.6, "Outside", 1.)]
    stereo = {}
    levels = {}
    for at, name, span in cues:
        section = slice(round(rate*at), round(rate*(at+span)))
        a, b, c, d = [x[section] for x in channels.values()]
        bearing = db(energy(d[:, 0])) - db(energy(d[:, 1]))
        stereo[name] = bearing
        levels[name] = db(energy(b))
        lines.append(f"| {at:.2f} | {name} | {db(peak(a)):.2f} | {db(energy(b)):.2f} | "
                     f"{db(energy(c)):.2f} | {db(energy(d)):.2f} | {bearing:+.1f} |")
    print("\n".join(lines))
    (folder/(label+".md")).write_text("# Cantina · "+label+"\n\n"+"\n".join(lines)+"\n")
    encode(folder/("visit.ogg" if long_take else "second-house.ogg"), real, rate)
    if long_take:
        encode(folder/"kitchen.ogg", .9*(air+fx), rate)
        assert stereo["Left seat"] > 1. and stereo["Right seat"] < -1.
        assert levels["Supper"] > levels["Conversation"]+5.
        assert stereo["Leaves"] < -1. and stereo["Turn"] > 1.
    assert error < .00008, error
    return real, rate


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--audio", type=Path, default=ROOT)
    parser.add_argument("--qa", type=Path, help="isolated capture and listening folder")
    parser.add_argument("--staged", type=Path, help="staged project for imported resource sizes")
    parser.add_argument("--captures-only", action="store_true", help="recheck a runtime mix with unchanged sources")
    args = parser.parse_args()
    if args.captures_only and not args.qa:
        parser.error("pass --qa with --captures-only")
    if not args.captures_only:
        parts = audit(args.audio, args.staged)
        if args.qa:
            recital(args.qa, parts)
    if args.qa:
        takes = []
        for label in ["record", "record_felt"]:
            if list(args.qa.glob(label+"-Master-*.f32")):
                real, rate = native(args.qa, label)
                n = round(.19*rate)
                fade = smooth(np.linspace(0., 1., n))[:, None]
                real[:n] *= fade
                real[-n:] *= fade[::-1]
                takes.append(real)
        if len(takes) == 2:
            encode(args.qa/"cantina.ogg", np.concatenate(takes), rate)


if __name__ == "__main__":
    main()
