#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Render the one-shot island recordings. No sample inputs or live audio."""
import argparse
from pathlib import Path
import subprocess

import grove
import stone
from microphone import DURATION, RATE, Take

ROOT = Path(__file__).resolve().parents[2] / 'assets/soundings'
# Seconds, RMS in dBFS before the isolated crest trim.
TAKES = {
    'orchard': (grove.orchard, DURATION, -23.2),
    'autumn': (grove.autumn, DURATION, -23.),
    'fen': (grove.fen, DURATION, -21.6),
    'reed': (grove.reed, DURATION, -22.8),
    'prism': (stone.prism, DURATION, -22.2),
    'steppe': (stone.steppe, DURATION, -21.8),
    'ember': (stone.ember, DURATION, -21.),
    'contact': (stone.contact, .38, -23.5),
}


def render(name, out):
    play, seconds, level = TAKES[name]
    take = Take(name, seconds)
    play(take)
    pcm = take.master(level)
    data = subprocess.run([
        'ffmpeg', '-v', 'error', '-nostdin', '-f', 'f32le', '-ac', '2', '-ar', str(RATE),
        '-i', 'pipe:0', '-filter_threads', '1', '-threads', '1', '-flags:a', '+bitexact',
        '-fflags', '+bitexact', '-c:a', 'libvorbis', '-q:a', '6', '-serial_offset', str(take.seed),
        '-f', 'ogg', 'pipe:1',
    ], input=pcm.astype('<f4').tobytes(), stdout=subprocess.PIPE, check=True).stdout
    (out / (name + '.ogg')).write_bytes(data)
    print(f'{name:8}  {seconds:.2f} s  {len(data):7,d} bytes', flush=True)
    return len(data)


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--out', type=Path, default=ROOT)
    cli.add_argument('names', nargs='*', help='Optional subset of takes')
    args = cli.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    total = sum(render(key, args.out) for key in args.names or TAKES)
    print(f'{total:,d} bytes total')
