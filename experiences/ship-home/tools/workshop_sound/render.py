#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Render the original Egregore workshop bank, entirely offline."""
import argparse
from io import BytesIO
from pathlib import Path
import subprocess
from zlib import crc32

import numpy as np
import soundfile as sf
from scipy.ndimage import gaussian_filter1d

from materials import Bench, Field, RATE, rms
from performances import PARTS, SCORE, counter_bell, fabric

ROOT = Path(__file__).resolve().parents[2] / 'assets/workshop_sound'
ROOMS = {'hearth': 27.71, 'cistern': 29.47, 'rafters': 31.13}
TAKES = {f'{name}_{part}': (instrument, part, seconds)
         for name, (instrument, lengths) in SCORE.items()
         for part, seconds in zip(PARTS, lengths, strict=True)}


def room(name):
    """Three sheltered pressure fields. Wind pushes on timber and recedes."""
    s = Field('workshop/' + name, ROOMS[name])
    load = .18 + .69 * s.swell(3.3) + .32 * s.swell(.71)
    s.air(71, 267, .104, .34)
    s.air(351, 1580, .055, .72)
    s.emit(s.noise(94, 453) * load * .21, .32)
    s.emit(s.noise(753, 3120) * (.06 + .23 * s.swell(.87)) * load * .32, -.58)
    s.sing(156 + 7 * s.swell(2.2), 13, .074 * load, -.24)
    # Two short shivers at different roof joints, including a receding slip.
    for i, pan in enumerate((-.57, .52)):
        at = 6.1 + 12.6 * i + s.rng.uniform(-2, 2)
        joint = Bench(name + '/joint/' + str(i), 1.4)
        joint.stroke(.067, .68, .124, (142, 894), 38, 'oak', life=.014, ridges=9)
        joint.tap(.552, 'oak', .224, .89, .71)
        joint.tap(.771, 'reed', .147, .8, .51)
        s.emit(joint.x, pan, at)

    if name == 'hearth':
        # Ember draught in a clay throat, a copper flue easing on its bands.
        fuel = .41 + .64 * s.swell(1.28)
        s.emit(s.noise(62, 174) * .18 * fuel, -.33)
        s.emit(s.noise(470, 1730) * .097 * fuel ** 2, -.54)
        s.grains(38, 1600, 5760, .007, .143, -.41, .27)
        for i in range(8):
            at = s.rng.uniform(0., s.length)
            pitch = s.rng.uniform(650, 890)
            s.strike(at, pitch, .25, .032, -.49, [(1, 1), (2.39, .62), (3.74, .23)])
    elif name == 'cistern':
        # Baffled recirculation and isolated condensation drops in the return.
        s.emit(s.noise(134, 263) * .138 * (.24 + s.swell(1.71)), .42)
        s.grains(82, 510, 2480, .017, .118, .43, .37)
        for i, n in enumerate((3, 8, 4, 1, 6)):
            runoff = Bench(name + str(i), 1.43)
            runoff.drops(.094, .79, n, .414, 754)
            runoff.drops(.47, .71, n, .211, 387)
            s.emit(runoff.x, .53, 5.71 * i + s.rng.uniform(.63, 4.1))
    else:
        # Felt softens the upper room. Canvas breathes against the shutters.
        s.sing(289 + 8 * s.swell(2.), 34., .084 * s.swell(1.26), .43)
        s.grains(111, 309, 2190, .029, .071, -.36, .33)
        for i in range(5):
            sail = Bench(name + str(i), 1.97)
            fabric(sail, .03, .96, .54, True)
            fabric(sail, .751, .71, .34)
            sail.tap(1.16, 'reed', .167, .68, .69)
            s.emit(sail.x, .46 * (-1) ** i, 6.2 * i + s.rng.uniform(.3, 3.61))
    s.room(.26, .0056, .32, 4450)
    # Keep the diffuse room centred. Clip-wide pan bias from early returns
    # would stay pinned to one ear even when turning. Remove only the part
    # of the side field correlated with mid, preserving the mono fold and bass.
    for pcm in s.master(-21.):
        mid = pcm.mean(axis=1)
        side = .5 * (pcm[:, 0] - pcm[:, 1])
        upper = mid - gaussian_filter1d(mid, RATE * .00074, mode='wrap')
        side -= upper * (mid @ side) / (mid @ upper)
        yield np.column_stack((mid + side, mid - side))


def encode(name, pcm):
    channels = 1 if pcm.ndim == 1 else 2
    serial = crc32(('workshop/' + name).encode()) & 0x7fffffff
    return subprocess.run([
        'ffmpeg', '-v', 'error', '-nostdin', '-f', 'f32le', '-ac', str(channels),
        '-ar', str(RATE), '-i', 'pipe:0', '-filter_threads', '1', '-threads', '1',
        '-flags:a', '+bitexact', '-fflags', '+bitexact', '-c:a', 'libvorbis',
        '-q:a', '5.5' if channels == 1 else '3.5', '-serial_offset', str(serial),
        '-f', 'ogg', 'pipe:1',
    ], input=pcm.astype('<f4').tobytes(), stdout=subprocess.PIPE, check=True).stdout


def render(name, out):
    if name in ROOMS:
        for pcm in room(name):
            data = encode(name, pcm)
            decoded, _ = sf.read(BytesIO(data))
            step = abs(decoded[0] - decoded[-1]).max()
            if step < min(.008, rms(np.diff(decoded, axis=0))):
                break
        else:
            raise ValueError(f'No clean Vorbis join for {name}')
    else:
        instrument, part, length = TAKES[name]
        take = Bench(name, length)
        instrument(take, part)
        if part == 'order':
            counter_bell(take)
        data = encode(name, take.master())
    (out / f'{name}.ogg').write_bytes(data)
    print(f'{name:20} {len(data):7,d} bytes', flush=True)
    return len(data)


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--out', type=Path, default=ROOT)
    cli.add_argument('names', nargs='*', help='Optional subset, e.g. hearth mine_desk')
    args = cli.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    count = sum(render(key, args.out) for key in args.names or [*ROOMS, *TAKES])
    print(f'{count:,d} bytes total')
