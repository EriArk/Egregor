#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Perform the two Copper Gardens movements, one at a time."""
import argparse
import math
from pathlib import Path
import subprocess

import numpy as np

from charts import BARS, CHART, SCORES, TITLES
from players import play
from frontier_render import FRAMES, Mix
from orchestra import RATE, seconds, smooth
from render import FFMPEG, RAW, band, meter
from suite import BAR, QUAVER

TARGET = {"cg_watermark": -22.8, "cg_small_rivers": -22.1}
SEEDS = {"cg_watermark": 750343, "cg_small_rivers": 750347}
SHAPE = [
    .73, .77, .83, .70, .68, .76, .85, .64,
    .74, .79, .87, .81, .94, .91, .98, .66,
    .68, .70, .79, .67, .76, .71, .62, .53,
    .65, .72, .75, .69, .8, .84, .90, .75,
    .76, .84, .90, .88, .94, 1., .94, .71,
    .71, .74, .8, .76, .82, .68, .61, .57,
]


def cistern(side):
    """Stepped stone with a long dark well and a single off-axis opening."""
    rng = np.random.default_rng(7712 + side)
    t = seconds(4.4)
    ir = np.zeros_like(t)
    for low, high, scale, decay in [(142, 1157, 1.06, 4.22), (989, 2915, .69, 2.73),
                                    (2450, 7482, .36, 1.31)]:
        x = rng.normal(size=len(t))*smooth((t-.026)/.052)*np.exp(-6.91*t/decay)
        ir += band(x*scale/np.linalg.norm(x), low, high)
    for ms, gain in ((9, .24), (23, -.22), (34, .158), (58, .15), (81, -.103), (117, .084)):
        ir[round((ms+rng.uniform(-2.71, 2.71))*RATE/1000)] += gain
    return band(ir, 122, 9580)


class Parts:
    """Run the whole chart without sound to catch a misplaced section."""
    def __init__(self):
        self.count = 0
        self.bass = set()

    def play(self, kind, bar, at, pitch, beats, level, pan, wet, previous=None):
        assert 0 <= bar < BARS and -.1 <= at < BAR and beats > 0
        assert 0 < level < .5 and abs(pan) < .8 and 0 <= wet <= 1.
        chord = CHART[bar % len(CHART)]
        if kind == "bass" and at <= .1 and pitch == chord[0]:
            self.bass.add(bar)
        if beats > 4:
            assert pitch % 12 in {x % 12 for x in chord}, (kind, bar, at, pitch, beats)
        self.count += 1


def check(name):
    score = Parts()
    SCORES[name](score)
    assert score.bass == set(range(48)) and FRAMES == RATE*144
    print(f"{name} · {score.count} notes · {len(score.bass)} shared downbeats", flush=True)


class Gardens(Mix):
    """Use the suite's circular mix, filter history, bass fold and gain rider."""
    def __init__(self, name):
        super().__init__(name)
        self.rng = np.random.default_rng(SEEDS[name])
        self.room = cistern
        self.flowing = name == "cg_small_rivers"

    def play(self, kind, bar, at, pitch, beats, level, pan, wet, previous=None):
        # The bass bow arrives a little ahead of the hand with the beater.
        rng = self.rng
        delay = {"bass": -.034, "viol": -.04, "jar": -.013, "clarinet": -.025,
                 "course": .013, "damped": .008}.get(kind, .0)
        if previous is not None:
            delay += .016
        delay += rng.uniform(-.009, .009) + .013*math.sin(math.pi*at/6.)
        frame = round((.068 + (bar*BAR + at)*QUAVER + delay)*RATE) % FRAMES
        arch = SHAPE[bar] * rng.uniform(.945, 1.055)
        if not self.flowing and bar in (7, 15, 21, 30, 37, 46):
            arch *= .917
        pressure = min(1., .29 + .39*arch + .63*level)
        x = play(rng, kind, pitch, beats*QUAVER, pressure, previous)
        x *= level*arch
        theta = math.pi/4 * (1 + pan + rng.uniform(-.036, .036))
        while len(x):
            n = min(len(x), FRAMES-frame)
            self.stereo[frame:frame+n, 0] += math.cos(theta)*x[:n]
            self.stereo[frame:frame+n, 1] += math.sin(theta)*x[:n]
            self.send[frame:frame+n] += wet*x[:n]
            frame, x = 0, x[n:]
        self.count += 1


def perform(name, directory):
    print("Playing " + TITLES[name], flush=True)
    scene = Gardens(name)
    SCORES[name](scene)
    print("Mixing " + name, flush=True)
    x = scene.finish()
    x *= 10**((TARGET[name] - meter(x)[0])/20)
    crest = abs(x) > .43
    x[crest] = np.sign(x[crest])*(.43 + .16*np.tanh((abs(x[crest])-.43)/.16))
    path = directory / (name + ".ogg")
    cmd = FFMPEG + RAW + [
        "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "4.7", "-page_duration", "125000",
        "-threads", "1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
        "-metadata", "title="+TITLES[name], "-metadata", "license=GPL-3.0-or-later",
        "-serial_offset", str(SEEDS[name]), "-y", str(path)]
    subprocess.run(cmd, input=x.astype("<f4", copy=False).tobytes(), check=True, stderr=subprocess.PIPE)
    level, span, peak = meter(path)
    print(f"{path.name} · {path.stat().st_size:,} B · {level} LUFS · {span} LU range"
          f" · {peak} dBTP · {100*crest.mean():.4f}% rounded", flush=True)
    assert abs(level - TARGET[name]) <= .4 and peak <= -3.5, name


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--only", choices=SCORES)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    names = [args.only] if args.only else list(SCORES)
    for name in names:
        check(name)
    if not args.check:
        args.output.mkdir(parents=True, exist_ok=True)
        for name in names:
            perform(name, args.output)
