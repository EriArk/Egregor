#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Measure decoded field gear. Optionally audit the native Godot route captures."""
import argparse
import json
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import resample_poly

from metal import RATE, rms
from render import BANK, TAKES, rotor


def db(x):
    return round(20 * np.log10(max(x, 1.e-9)), 3)


def levels(x):
    # Include inter-sample overshoot. Pad loops separately from one-shots.
    return dict(rms=db(rms(x)), peak=db(np.max(abs(x))),
                true_peak=db(np.max(abs(resample_poly(x, 4, 1, axis=0)))))


def require(ok, key, what):
    if not ok:
        raise ValueError(f'{key}: {what}')


def bank(root):
    result = {}
    for key, (length, _, fn, *_) in TAKES.items():
        path = root / (key + '.ogg')
        x, rate = sf.read(path)
        require(rate == RATE and x.ndim == 1 and len(x) == round(rate * length), key, 'format or duration')
        loop = fn == rotor
        stats = levels(np.tile(x, 2) if loop else x)
        stats.update(seconds=length, bytes=path.stat().st_size)
        require(np.isfinite(x).all() and -24. < stats['rms'] < -17., key, 'RMS')
        require(-10. < stats['true_peak'] < -4., key, 'peak headroom')
        require(abs(np.mean(x)) < .0003, key, 'DC offset')
        f = np.fft.rfftfreq(len(x), 1 / rate)
        power = abs(np.fft.rfft(x)) ** 2
        power /= power.sum()
        for label, low, high in [('sub', 35, 70), ('body', 70, 160), ('harmonics', 160, 400),
                                 ('detail', 400, 8000)]:
            stats[label] = round(float(power[(f >= low) & (f < high)].sum()), 4)
        require(power[f < 25].sum() < .003, key, 'infrasonics')
        require(stats['harmonics'] + stats['detail'] > .14, key, 'portable range')
        if loop:
            stats['join_db'] = db(abs(x[0] - x[-1]))
            stats['join_slope'] = db(max(abs(np.diff(np.r_[x[-8:], x[:8]]))))
            require(stats['join_db'] < -38. and stats['join_slope'] < -28., key, 'loop seam')
        else:
            stats['start'] = db(max(abs(x[:round(.002 * rate)])))
            stats['tail'] = db(max(abs(x[-round(.008 * rate):])))
            require(stats['start'] < -61. and stats['tail'] < -61., key, 'hard cut')
        result[key] = stats
        print(key.ljust(10), stats)
    size = sum(row['bytes'] for row in result.values())
    print(f'{len(result)} clips, {size:,d} bytes')
    require(size < 256 * 1024, 'groundfx', 'bank size')
    return result


def route(captures, out):
    report, reel = {}, []
    for hull in ['wayfarer', 'bison']:
        for direction in ['in', 'out']:
            name = f'{hull}-{direction}'
            path = captures / f'groundfx-{name}-{RATE}.f32'
            x = np.fromfile(path, dtype='<f4').astype(float).reshape(-1, 2)
            info = levels(x)
            info['frames'] = len(x)
            info['mono_loss'] = db(rms(x.mean(axis=1)) / rms(x))
            info['tail'] = db(np.max(abs(x[-round(.12 * RATE):])))
            info['peak_100ms'] = max(db(rms(x[i:i+4410])) for i in range(0, len(x)-4410, 441))
            require(info['true_peak'] < -5. and -37. < info['rms'] < -19., name, 'level')
            require(info['mono_loss'] > -.9 and info['tail'] < -95., name, 'mono/tail')
            print(name.ljust(14), info)
            report[name] = info
            reel.append(x)
    if out:
        sf.write(out / 'groundfx.wav', np.concatenate(reel), RATE, subtype='PCM_24')
    return report


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--root', type=Path, default=BANK)
    cli.add_argument('--captures', type=Path, help='Folder of 44.1 kHz Godot --save recordings')
    cli.add_argument('--out', type=Path, help='Optional private metrics and listening reel')
    args = cli.parse_args()
    if args.out:
        args.out.mkdir(parents=True, exist_ok=True)
    data = {'clips': bank(args.root)}
    if args.captures:
        data['routes'] = route(args.captures, args.out)
    if args.out:
        (args.out / 'groundfx.json').write_text(json.dumps(data, indent=2) + '\n', encoding='utf-8')
