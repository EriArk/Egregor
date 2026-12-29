#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Play one or both Departure movements into a scratch directory."""
import argparse
import math
from pathlib import Path
import subprocess

import numpy as np

from movements import SCORES, TITLES
from players import play
from frontier_render import FRAMES, Mix
from orchestra import RATE, seconds, smooth
from render import FFMPEG, RAW, band, meter, room
from suite import BAR, QUAVER

TARGET = {"leaves_in_orbit": -22.4, "a_shared_horizon": -21.6}
SEED = {"leaves_in_orbit": 731658, "a_shared_horizon": 731659}
ARCH = [
    .74, .78, .82, .73, .72, .78, .89, .69,
    .8, .87, .93, .84, .98, .94, .99, .77,
    .67, .72, .78, .74, .83, .7, .62, .61,
    .69, .75, .8, .74, .78, .83, .86, .76,
    .85, .93, .98, .9, 1., .97, 1.04, .75,
    .69, .73, .81, .73, .8, .74, .66, .61,
]


def conservatory(side):
    """Light through the glass. Asymmetric first images and a soft leafy floor."""
    rng = np.random.default_rng(9161 + side)
    t = seconds(3.5)
    ir = np.zeros_like(t)
    for low, high, level, decay in [(167, 1470, .88, 3.22), (1080, 3220, .72, 2.3),
                                    (3050, 7510, .51, 1.55)]:
        field = smooth((t-.016)/.058) * np.exp(-6.91*t/decay) * rng.normal(size=len(t))
        ir += band(field * (level/np.linalg.norm(field)), low, high)
    for ms, strength in [(11, .31), (18, -.24), (28, .196), (47, .159), (63, -.128), (87, .083)]:
        ir[round((ms + rng.uniform(-3., 3.)) * RATE/1000)] += strength
    return band(ir, 158, 10910)


class Departure(Mix):
    """Keep the circular send, bass fold and level rider from the Frontier masters."""
    def __init__(self, name):
        super().__init__(name)
        self.rng = np.random.default_rng(SEED[name])
        self.room = conservatory if name == "leaves_in_orbit" else room

    def play(self, kind, bar, at, pitch, beats, level, pan, wet, previous=None):
        rng = self.rng
        # Slow consonants lean into the beat. The fingers sit just behind.
        offset = {"cor": -.051, "cello": -.032, "tenuto": -.043, "harp": .009}.get(kind, 0.)
        offset += rng.uniform(-.009, .009) + .01*math.sin(math.pi * at/6)
        if previous is not None:
            offset += .018
        frame = round((.068 + (bar*BAR + at)*QUAVER + offset)*RATE) % FRAMES
        accent = ARCH[bar] * rng.uniform(.946, 1.054)
        pressure = min(1., .167 + .54*accent + .6*level)
        wave = play(rng, kind, pitch, beats * QUAVER, pressure, previous)
        wave *= level * accent
        theta = (1 + pan + rng.uniform(-.039, .039)) * math.pi/4
        while len(wave):
            n = min(len(wave), FRAMES-frame)
            self.stereo[frame:frame+n, 0] += math.cos(theta)*wave[:n]
            self.stereo[frame:frame+n, 1] += math.sin(theta)*wave[:n]
            self.send[frame:frame+n] += wet*wave[:n]
            frame, wave = 0, wave[n:]
        self.count += 1


def render(name, output):
    print(f"Playing {TITLES[name]}", flush=True)
    orchestra = Departure(name)
    SCORES[name](orchestra)
    print(f"{orchestra.count} strokes · mixing", flush=True)
    audio = orchestra.finish()
    audio *= 10 ** ((TARGET[name] - meter(audio)[0]) / 20)
    peaks = abs(audio) > .43
    audio[peaks] = np.sign(audio[peaks]) * (.43 + .17*np.tanh((abs(audio[peaks])-.43)/.17))
    path = output / (name + ".ogg")
    args = FFMPEG + RAW + [
        "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "5", "-page_duration", "125000",
        "-threads", "1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
        "-metadata", "title=" + TITLES[name], "-metadata", "license=GPL-3.0-or-later", "-y", str(path),
    ]
    subprocess.run(args, input=audio.astype("<f4", copy=False).tobytes(), check=True, stderr=subprocess.PIPE)
    level, span, peak = meter(path)
    print(f"{name} · {path.stat().st_size:,} bytes · {level} LUFS · {span} LU range · "
          f"{peak} dBTP · {100*peaks.mean():.4f}% rounded", flush=True)
    if abs(level - TARGET[name]) > .4 or peak > -3.5:
        raise ValueError(f"Check encoded level of {path}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--only", choices=SCORES)
    args = parser.parse_args()
    args.output.mkdir(exist_ok=True, parents=True)
    for track in [args.only] if args.only else SCORES:
        render(track, args.output)
