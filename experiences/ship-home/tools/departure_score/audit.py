#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Check the score, decoded masters, bar exchanges and optional engine captures."""
import argparse
from itertools import combinations
from pathlib import Path

import numpy as np
import soundfile as sf

from perform import FRAMES, RATE, SCORES, TARGET
from frontier import BARS, SCORES as FRONTIER
from frontier_check import MUSIC, db, join, rms
from render import meter
from suite import BAR, CHART, QUAVER, SCORES as ORIGINALS

ZONES = {"leaves_in_orbit": "glasshouse", "a_shared_horizon": "settler"}
SAMPLES = round(BAR * QUAVER * RATE)


class Parts:
    """Run both scores through the same note reader used at recording time."""
    def __init__(self):
        self.bass = set()
        self.events = 0

    def play(self, kind, bar, at, pitch, beats, level, pan, wet, previous=None):
        assert 0 <= bar < BARS and at < BAR and beats > 0
        assert 0 < level < 1 and abs(pan) <= 1 and 0 <= wet <= 1
        chord = CHART[bar % len(CHART)]
        if kind != "kettle" and at <= .15 and pitch == chord[0]:
            self.bass.add(bar)
        if beats > 4:
            assert pitch % 12 in {p % 12 for p in chord}, (kind, bar+1, at, pitch, beats)
        self.events += 1


def chart_fit(name, x):
    """Test the decoded audio independently of the note reader.

    Map the low and middle spectrum of each bar into twelve pitch classes.
    The 24-chord chart should explain the most energy at its intended offset
    in both variations, even with passing notes and resonating open strings.
    """
    bars = x.reshape(BARS, SAMPLES)
    window = np.hanning(SAMPLES)
    hz = np.fft.rfftfreq(SAMPLES, 1/RATE)
    region = (hz >= 43) & (hz <= 1060)
    pitches = np.rint(69 + 12*np.log2(hz[region]/440)).astype(int) % 12
    table = np.array([[pc in {p % 12 for p in chord} for pc in range(12)] for chord in CHART])
    energies = []
    for bar in bars:
        spectrum = abs(np.fft.rfft(window*bar)[region]) ** 2
        energies.append(np.bincount(pitches, weights=spectrum / spectrum.sum(), minlength=12))
    for i, variation in enumerate(np.split(np.array(energies), 2), 1):
        coverage = [np.sum(np.roll(table, r, axis=0) * variation) / len(CHART) for r in range(len(CHART))]
        assert np.argmax(coverage) == 0, (name, i, "chart offset", np.argmax(coverage))
        print(f"  Pass {i} · chart {100*coverage[0]:.1f}% · best other rotation {100*max(coverage[1:]):.1f}%")


def recording(name, path, captures):
    score = Parts()
    SCORES[name](score)
    assert score.bass == set(range(BARS)), (name, "missing bass", set(range(BARS)) - score.bass)
    x, rate = sf.read(path, dtype="float32", always_2d=True)
    assert rate == RATE and x.shape == (FRAMES, 2) and np.isfinite(x).all(), name
    mono = x.mean(axis=1)
    fold = db(rms(mono) / rms(x))
    repeat = np.corrcoef(mono.reshape(2, -1))[0, 1]
    assert -2.6 < fold < -.05 and abs(repeat) < .5, (name, fold, repeat)
    assert np.min(np.mean(mono.reshape(BARS, SAMPLES)**2, axis=1)) > .0001, name
    n = RATE // 20
    slopes = np.diff(np.concatenate((x[-n:], x[:n])), axis=0)
    jump = np.max(abs(slopes[n-1]) / np.std(slopes, axis=0))
    step = db(rms(x[:n]) / rms(x[-n:]))
    level, span, peak = meter(path)
    print(f"{name} · {score.events} notes · {level} LUFS · {span} LU range · {peak} dBTP")
    print(f"  Mono {fold:+.2f} dB · inter-pass r {repeat:+.3f} · loop {jump:.2f}× RMS slope · "
          f"50 ms change {step:+.2f} dB")
    assert jump < 4 and abs(step) < 4, (name, jump, step)
    assert abs(level - TARGET[name]) <= .4 and peak <= -3.5, (name, level, peak)
    chart_fit(name, mono)
    if captures:
        files = sorted(captures.glob(f"suite-{ZONES[name]}-*.f32"))
        assert files, f"Missing {name} capture in {captures}"
        for file in files:
            join(name, mono, file)
    return peak, mono


def exchanges(tracks):
    """Check for destructive interference, including when folded to mono.

    End two dotted quarters of equal-power crossfade at each downbeat.
    Compare the sum with the same two parts assuming zero correlation.
    """
    width = SAMPLES // 2
    theta = np.linspace(0., np.pi/2, width, dtype=np.float32)
    left, right = np.cos(theta), np.sin(theta)
    differences = []
    for a in tracks:
        for b in tracks:
            if a == b or not (a in SCORES or b in SCORES):
                continue
            for bar in range(1, BARS+1):
                tail = slice(bar*SAMPLES - width, bar*SAMPLES)
                first, second = tracks[a][tail]*left, tracks[b][tail]*right
                ratio = np.mean((first + second)**2) / np.mean(first**2 + second**2)
                differences.append(db(np.sqrt(ratio)))
    print(f"{len(differences)} mono bar exchanges · interference {min(differences):+.2f} "
          f"to {max(differences):+.2f} dB")
    assert min(differences) > -3, min(differences)


def audit(directory, captures):
    peaks, mono = {}, {}
    size = 0
    for name in SCORES:
        path = directory / (name + ".ogg")
        size += path.stat().st_size
        peaks[name], mono[name] = recording(name, path, captures)
    assert size < 6 * 1024**2, size
    for name in [*FRONTIER, *ORIGINALS]:
        path = MUSIC / (name + ".ogg")
        peaks[name] = meter(path)[2]
        if name in FRONTIER:
            mono[name] = sf.read(path, dtype="float32")[0].mean(axis=1)
    exchanges(mono)
    # Same-sign coincident true peaks plus half a digit for meter rounding.
    pairs = list(combinations([10 ** ((peak + .05)/20) for peak in peaks.values()], 2))
    bound = max(np.hypot(a, b) for a, b in pairs)
    assert bound < 1., bound
    print(f"{size:,} bytes · {len(pairs)} suite pairs ≤ {db(bound):.2f} dBTP before deck gain "
          f"and ≤ {db(.445*bound):.2f} dBTP with full Music gain")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", nargs="?", type=Path, default=MUSIC)
    parser.add_argument("--captures", type=Path, help="Isolated user directory from the --save test")
    args = parser.parse_args()
    audit(args.directory, args.captures)
