#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Check the decoded bank. Optionally make isolated and layered review reels."""
import argparse
import json
import math
from pathlib import Path
import re
import subprocess

import numpy as np
from scipy import signal
import soundfile as sf

from microphone import CREST, DURATION, LIFT, RATE, SETTLE, rms
from render import ROOT, TAKES

# Maximum point-source, journal and lever gains in frontier_soundings.gd.
FIELD, REPLAY, CONTACT = (10 ** (db / 20) for db in (-2.5, -6.5, -10))
AUDIO = ROOT.parent / 'audio'
BEDS = {'orchard': 'sward', 'autumn': 'sward', 'fen': 'dusk', 'reed': 'sward',
        'prism': 'prism', 'steppe': 'ochre', 'ember': 'cinder'}


def db(x):
    return round(float(20 * np.log10(max(x, 1e-10))), 3)


def peak(x):
    return np.max(np.abs(signal.resample_poly(x, 4, 1, axis=0)))


def loudness(path):
    proc = subprocess.run([
        'ffmpeg', '-nostdin', '-threads', '1', '-i', str(path), '-filter_threads', '1',
        '-af', 'ebur128', '-f', 'null', '-',
    ], capture_output=True, text=True, check=True)
    return float(re.search(r'I:\s+([-0-9.]+) LUFS', proc.stderr.split('Summary:')[-1])[1])


def existing(path, duration=DURATION):
    """Only for the overlap check. No existing audio enters the recordings."""
    with sf.SoundFile(AUDIO / (path + '.ogg')) as stream:
        rate = stream.samplerate
        clip = stream.read(round(duration * rate), always_2d=True)
    unit = math.gcd(rate, RATE)
    return signal.resample_poly(clip, RATE // unit, rate // unit, axis=0)


def measure(name, path, seconds):
    x, rate = sf.read(path, always_2d=True)
    assert rate == RATE and x.shape == (round(seconds * RATE), 2), (name, rate, x.shape)
    assert np.isfinite(x).all() and np.max(np.abs(x.mean(axis=0))) < .0002, name
    top = peak(x)
    mono = x.mean(axis=1)
    fold = db(rms(mono) / rms(x))
    assert .26 < top < .68 and -1.6 < fold < -.07, (name, top, fold)
    assert -26 < db(rms(x)) < -19 and max(rms(x[:90]), rms(x[-430:])) < .0001, name
    assert abs(db(rms(x[:, 0]) / rms(x[:, 1]))) < 1.5, name
    info = dict(bytes=path.stat().st_size, seconds=seconds, rms_dbfs=db(rms(x)),
                peak_4x_dbfs=db(top), mono_loss_db=fold)
    if name != 'contact':
        def energy(a, b):
            return db(rms(x[round(a * rate):round(b * rate)]))
        info.update(lufs=loudness(path), gather=energy(0, LIFT), lift=energy(LIFT, 2.),
                    crest=energy(CREST - .3, CREST + .46), settle=energy(SETTLE, 6.18),
                    tail=energy(6.94, seconds))
        assert -20.5 < info['lufs'] < -17.5, info
        assert info['crest'] > info['gather'] + 5 and info['crest'] > info['settle'] + 4, info
        assert info['lift'] > info['gather'] and info['tail'] < -39, info
    return x, info, top


def audit(root, review):
    data, clips, peaks = {}, {}, {}
    for name, (_, seconds, _) in TAKES.items():
        clips[name], data[name], peaks[name] = measure(name, root / (name + '.ogg'), seconds)
    total = sum(row['bytes'] for row in data.values())
    assert total <= 2 * 1024**2, total
    lever = clips['contact']
    score = existing('music/glass_orchard', 8 * len(BEDS) + 1)
    shower = existing('ambience/atlas_shower')
    warning = existing('effects/warn') * 10**(-5 / 20)
    markers = ['0.00  contact']
    gap = np.zeros((round(.8 * RATE), 2))
    solo = [lever, np.zeros((RATE - len(lever), 2))]
    field = [CONTACT * lever, solo[1]]
    for index, (name, bed) in enumerate(BEDS.items()):
        x = clips[name]
        # Worst case bound even if the recorder's peak lands exactly on
        # this take's peak. The two long players exclude each other.
        bound = peaks[name] * max(FIELD, REPLAY) + peaks['contact'] * CONTACT
        assert bound < .57, (name, bound)
        # A deliberately loud test: no bus, distance, pan or priority
        # attenuation. Combine the original score, two Atlas beds and lever.
        offset = (index * 8 + 1) * RATE
        mix = FIELD * x + .445 * score[offset:offset + len(x)]
        mix += .17 * existing('ambience/atlas_' + bed)[:len(x)] + .158 * shower[:len(x)]
        mix[:len(lever)] += CONTACT * lever
        # Add an alert at the crest for the headroom check only.
        overlap = mix.copy()
        at = round(CREST * RATE)
        overlap[at:at + len(warning)] += warning
        row = data[name]
        row.update(with_contact_bound_dbfs=db(bound), layered_peak_dbfs=db(max(peak(overlap), peak(mix))))
        assert row['layered_peak_dbfs'] < -1.5, row
        print(f"{name:8} {row['lufs']:5.1f} LUFS   {row['peak_4x_dbfs']:5.2f} dB peak   "
              f"mono {row['mono_loss_db']:5.2f} dB   layered {row['layered_peak_dbfs']:5.2f} dB")
        markers.append(f'{offset / RATE:.2f}  {name}')
        solo.extend([x, gap])
        envelope = np.minimum(1., np.minimum(np.arange(len(x)), np.arange(len(x))[::-1]) / (.05 * RATE))
        field.extend([mix * envelope[:, None], gap])
    print(f"contact  {data['contact']['peak_4x_dbfs']:.2f} dB peak   {total:,d} bytes total")
    if review:
        review.mkdir(parents=True, exist_ok=True)
        sf.write(review / 'soundings.wav', np.concatenate(solo), RATE, subtype='PCM_24')
        sf.write(review / 'field-mix.wav', np.concatenate(field), RATE, subtype='PCM_24')
        (review / 'soundings.txt').write_text('\n'.join(markers) + '\n')
        (review / 'metrics.json').write_text(json.dumps(data, indent=2) + '\n')


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--root', type=Path, default=ROOT)
    cli.add_argument('--review', type=Path, help='Scratch directory for WAV, cue sheet and JSON')
    args = cli.parse_args()
    audit(args.root, args.review)
