#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Audit the 42 gestures, optional native bus taps and listening copies."""
import argparse
from pathlib import Path
import re
import subprocess

import numpy as np
from scipy import signal
import soundfile as sf

from perform import MS, MOTIONS, PEOPLE, RATE

GAME = Path(__file__).resolve().parents[2]
HZ = RATE // 2


def db(x):
    return 20 * np.log10(max(1e-12, x))


def rms(x):
    return np.sqrt(np.mean(x*x))


def pitch(x, at, root):
    """Measure periodicity in a moving 40 ms window around the expected register."""
    half = HZ//50
    centre = round(at * len(x))
    w = x[centre-half:centre+half]
    w = w - w.mean()
    first, last = round(HZ/(root*1.37)), round(HZ/(root*.75))
    corr = signal.correlate(w, w, mode="full")[len(w)-1:]
    delays = np.arange(first, last+1)
    power = np.cumsum(np.r_[0., w*w])
    norm = np.sqrt((power[-1]-power[delays])*power[len(w)-delays])
    result = corr[delays] / norm
    return HZ / delays[np.argmax(result)], max(result)


def bank(path):
    info = sf.info(path)
    assert info.subtype == "PCM_16" and info.channels == 1 and info.samplerate == HZ, info
    assert info.frames == HZ * sum(MS) * len(PEOPLE) // 1000
    edges = np.cumsum([0, *MS])
    source = (GAME / "scripts/quay_speech/phrase.gd").read_text()
    table = re.search(r"const EDGES := \[([0-9, ]+)\]", source)
    assert table and list(map(int, table[1].split(","))) == list(edges)
    audio, _ = sf.read(path)
    level = []
    voicing = []
    print(f"{path.name} · {path.stat().st_size:,} bytes · {info.frames} mono frames · {HZ} Hz")
    for i, (name, root, *_) in enumerate(PEOPLE):
        medians = []
        rates = []
        for m, motion in enumerate(MOTIONS):
            begin, end = (i*edges[-1] + edges[m:m+2]) * HZ//1000
            take = audio[begin:end]
            assert take[0] == take[-1] == 0. and abs(take.mean()) < .005, (name, motion)
            level.append(db(rms(take)))
            f0, confidence = pitch(take, .53, root)
            medians.append(f0)
            voicing.append(confidence)
            if motion in ("hum", "wonder"):
                a, _ = pitch(take, .27, root)
                b, _ = pitch(take, .75, root)
                rates.append(12*np.log2(b/a))
        centre = np.median(medians)
        print(f"  {name} · median {centre:.1f} Hz · hum {rates[0]:+.1f} st · question {rates[1]:+.1f} st")
        assert .87 < centre/root < 1.14 and rates[0] < -.3 and rates[1] > 2, (name, centre, rates)
    peak = abs(signal.resample_poly(audio, 4, 1)).max()
    print(f"42 takes · RMS {min(level):.1f} to {max(level):.1f} dBFS · 4× peak {db(peak):.1f} dBFS · "
          f"median periodicity {np.median(voicing):.3f}")
    assert min(level) > -23 and max(level) < -16 and peak < .7 and np.median(voicing) > .6


def listen(folder, out):
    master, = folder.glob("quay-Master-*.f32")
    rate = int(master.stem.split("-")[-1])

    def read(bus):
        x = np.fromfile(folder / f"quay-{bus}-{rate}.f32", dtype="<f4").reshape(-1, 2)
        assert len(x) >= 45*rate and np.isfinite(x).all()
        return x[:45*rate]

    mix, voice, music = map(read, ("Master", "Effects", "Music"))
    assert not music[:23*rate].any() and rms(music[26*rate:]) > .002
    assert not voice[:int(.3*rate)].any() and not voice[44*rate:].any()
    assert rms(voice[:24*rate]) > .002
    peak = np.max(abs(signal.resample_poly(mix, 4, 1, axis=0)))
    assert peak < .6 and np.max(abs(voice)) < .25, peak
    print(f"Native Master 4× peak {db(peak):.1f} dBFS · Effects peak {db(abs(voice).max()):.1f} dBFS")
    # Compare active syllables with the simultaneous score at the default
    # per-bus gains. Captures on the individual buses precede their faders.
    width = round(rate * .02)
    blocks = voice[25*rate:].reshape(-1, width, 2)
    active = np.mean(blocks**2, axis=(1, 2)) > 1e-5
    bed = music[25*rate:].reshape(-1, width, 2)
    assert .05 < active.mean() < .5, active.mean()
    print(f"  Active 20 ms windows {100*active.mean():.1f}% · voice/music there "
          f"{db(.9*rms(blocks[active])/(.75*rms(bed[active]))):+.1f} dB")
    if not out:
        return
    out.mkdir(exist_ok=True, parents=True)
    for name, start, end in [("faces", 0, 13), ("turns", 13, 24), ("quayside", 24, 45)]:
        part = mix[start*rate:end*rate].copy()
        if name == "quayside":
            part[-rate:] *= np.linspace(1., 0., rate)[:, None]
        dest = out / (name + ".ogg")
        subprocess.run(["ffmpeg", "-v", "error", "-threads", "1", "-filter_threads", "1", "-nostdin",
                        "-f", "f32le", "-ar", str(rate), "-ac", "2", "-i", "-", "-c:a", "libvorbis",
                        "-threads", "1", "-q:a", "5", "-metadata", "license=GPL-3.0-or-later",
                        "-metadata", "title=Chubrik · " + name, "-y", str(dest)],
                       check=True, input=part.tobytes())
        decoded, sr = sf.read(dest)
        assert sr == rate and len(decoded) == len(part) and np.max(abs(decoded)) < .65
        print(f"  {dest.name} · {len(part)/rate:.1f} s · {db(np.max(abs(decoded))):.1f} dBFS peak")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("path", nargs="?", type=Path, default=GAME / "assets/audio/quay_speech/quay.wav")
    parser.add_argument("--captures", type=Path)
    parser.add_argument("--copies", type=Path)
    args = parser.parse_args()
    bank(args.path)
    if args.captures:
        listen(args.captures, args.copies)
