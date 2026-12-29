#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Verify shipped Vorbis and optional Godot Master captures. No recording input."""
import argparse
import json
from pathlib import Path
import re
import subprocess

import numpy as np
from scipy import signal
import soundfile as sf

from materials import RATE, rms
from performances import PARTS, SCORE
from render import ROOMS, ROOT, TAKES

# Maximum local gain at the source before panning or bus levels.
GAIN = {key: 10 ** (db / 20) for key, db in [('room', -19), ('tool', -8), ('desk', -6), ('order', -4)]}
SPAN = 6.25  # seconds per craft in tests/frontier_workshop_sound_route.gd


def db(value):
    return round(float(20 * np.log10(max(value, 1.e-10))), 3)


def peak(x):
    return np.max(abs(signal.resample_poly(x, 4, 1, axis=0)))


def require(ok, key, detail):
    if not ok:
        raise ValueError(f'{key}: {detail}')


def measure(path, duration, loop):
    key = path.stem
    x, rate = sf.read(path, dtype='float32', always_2d=True)
    require(rate == RATE and x.shape == (round(RATE * duration), 2 if loop else 1), key, 'layout')
    require(np.isfinite(x).all() and max(abs(x.mean(axis=0))) < .0002, key, 'invalid/DC')
    info = dict(seconds=duration, bytes=path.stat().st_size, rms=db(rms(x)), peak_4x=db(peak(x)))
    require(-26. < info['rms'] < -19. and -10. < info['peak_4x'] < -3., key, info)
    if loop:
        # The splice should be quieter than one normal sample step without
        # a dip in the surrounding eighth of a second.
        n = RATE // 8
        levels = np.mean(x[:len(x)//n*n].reshape(-1, n * 2) ** 2, axis=1) ** .5
        step = max(abs(x[-1] - x[0]))
        splice = np.concatenate((x[-n//2:], x[:n//2]))
        info.update(mono=db(rms(x.mean(axis=1)) / rms(x)), balance=db(rms(x[:, 0]) / rms(x[:, 1])),
                    join=db(step), join_vs_median=db(rms(splice) / np.median(levels)),
                    movement=db(max(levels) / min(levels)))
        require(step < rms(np.diff(x, axis=0)) and info['join'] < -40., key, info)
        require(abs(info['join_vs_median']) < 2.5 and info['movement'] > 4., key, info)
        require(-1.6 < info['mono'] < -.1 and abs(info['balance']) < .5, key, info)
    else:
        f = np.fft.rfftfreq(len(x), 1 / rate)
        p = abs(np.fft.rfft(x[:, 0])) ** 2
        p /= p.sum()
        info.update(portable=round(float(p[(f >= 170) & (f < 6900)].sum()), 4),
                    start=db(np.max(abs(x[:round(.002 * RATE)]))),
                    end=db(np.max(abs(x[-round(.008 * RATE):]))),
                    onset_ms=round(float(1000 * np.argmax(abs(x) > .005) / rate), 1))
        require(info['portable'] > .39 and p[f < 55].sum() < .02 and p[f >= 6000].sum() < .04, key, info)
        require(info['start'] < -60. and info['end'] < -74., key, info)
        if key.endswith(('_desk', '_order')):
            require(info['onset_ms'] < 60., key, info)
    return info


def bank(root):
    rows = {}
    for key in [*ROOMS, *TAKES]:
        length = ROOMS[key] if key in ROOMS else TAKES[key][-1]
        rows[key] = measure(root / (key + '.ogg'), length, key in ROOMS)
        if key in ROOMS:
            print(key, rows[key])
    sizes, peaks = {}, {}
    for key, row in rows.items():
        tag = key.rsplit('_', 1)[-1]
        group = 'room' if key in ROOMS else tag if tag in ('order', 'desk') else 'tool'
        sizes[group] = max(sizes.get(group, 0), row['bytes'])
        peaks[group] = max(peaks.get(group, 0.), 10 ** (row['peak_4x'] / 20) * GAIN[group])
    # Three voices, with both desk gestures sharing one player. Assume
    # all three worst peaks line up, with no attenuation, ducking or pan.
    total = sum(row['bytes'] for row in rows.values())
    live = sizes['room'] + sizes['tool'] + max(sizes['desk'], sizes['order'])
    # The selected worker keeps five short takes ready. Conservatively
    # combine the largest set with the largest room, regardless of pairing.
    held = sizes['room'] + max(sum(rows[f'{craft}_{part}']['bytes'] for part in PARTS)
                               for craft in SCORE)
    bound = db(peaks['room'] + peaks['tool'] + max(peaks['desk'], peaks['order']))
    print(f'{len(rows)} clips · {total:,} B total · at most {live:,} B of active clips · {held:,} B prepared · {bound} dBFS bound')
    require(total < 2.25 * 1024 ** 2 and live < 448 * 1024, 'bank', 'compressed size')
    require(held < 480 * 1024, 'bank', 'prepared clip bound')
    require(bound < -3., 'bank', 'peak sum')
    return dict(clips=rows, total_bytes=total, live_clip_bytes=live, prepared_bound_bytes=held, bound_dbfs=bound)


def route(path, out):
    match = re.fullmatch(r'workshop(-score)?-(\d+)\.f32', path.name)
    require(match is not None, path, 'expected workshop[-score]-RATE.f32')
    scored = bool(match[1])
    rate = int(match[2])
    n = round(SPAN * rate)
    x = np.fromfile(path, dtype='<f4').reshape(-1, 2)
    require(len(x) == len(SCORE) * n and np.isfinite(x).all(), path, 'incomplete capture')
    data = {}
    for i, key in enumerate(SCORE):
        take = x[i*n:(i+1)*n]
        info = dict(offset=i * SPAN, rms=db(rms(take)), peak_4x=db(peak(take)),
                    mono=db(rms(take.mean(axis=1)) / rms(take)),
                    tail=db(np.max(abs(take[-round(.11 * rate):]))))
        for label, a, b in [('work', .5, 2.5), ('desk', 2.54, 3.52), ('order', 3.72, 5.48)]:
            info[label] = db(rms(take[round(rate * a):round(rate * b)]))
        require(-44. < info['rms'] < -17. and info['peak_4x'] < -2., key, info)
        require(info['mono'] > -1.65 and (scored or info['tail'] < -94.), key, info)
        require(min(info['desk'], info['order']) > -40., key, info)
        if i:
            at = i * n
            step = max(abs(x[at] - x[at-1]))
            movement = rms(np.diff(x[at-512:at+512], axis=0))
            info['splice'] = db(step)
            require(step <= max(.0001, 8 * movement), key, 'discontinuous room change')
        data[key] = info
        print(f'{key:10s}', info)
    if out:
        # A single gain for the entire listening copy, without a compressor.
        name = 'workshop-score' if scored else 'workshop'
        trim = min(7., -3.5 - max(row['peak_4x'] for row in data.values()))
        target = out / (name + '.ogg')
        subprocess.run(['ffmpeg', '-v', 'error', '-nostdin', '-y', '-f', 'f32le', '-ar', str(rate),
                        '-ac', '2', '-i', str(path), '-filter_threads', '1', '-threads', '1',
                        '-af', f'volume={trim:.3f}dB', '-c:a', 'libvorbis', '-q:a', '4.5', str(target)],
                       check=True)
        with sf.SoundFile(target) as stream:
            require(stream.channels == 2 and len(stream) == len(x), target, 'listening copy length')
            top = db(max(peak(block) for block in stream.blocks(n, dtype='float32')))
            require(top < -1.5, target, 'listening copy overload')
        (out / (name + '.txt')).write_text(''.join(f"{row['offset']:05.2f}  {key}\n"
                                                  for key, row in data.items()), encoding='utf-8')
        print(f'{target} · {trim:+.2f} dB listening trim · {top} dBTP')
    return data


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--root', type=Path, default=ROOT)
    cli.add_argument('--capture', type=Path, action='append', default=[])
    cli.add_argument('--review', type=Path, help='Scratch directory for metrics, listening copies and cue sheets')
    args = cli.parse_args()
    result = bank(args.root)
    if args.review:
        args.review.mkdir(parents=True, exist_ok=True)
    for capture in args.capture:
        result[capture.name] = route(capture, args.review)
    if args.review:
        (args.review / 'metrics.json').write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
