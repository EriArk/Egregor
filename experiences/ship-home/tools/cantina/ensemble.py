# SPDX-License-Identifier: GPL-3.0-or-later
"""A Cup Kept Warm. A family performance in 12/8 on the Egregore suite clock."""
from pathlib import Path
import sys

import numpy as np

from players import bow, clay, closed, fret, hammer
from resonance import TAU, air, clock, generator, master, modes, place, smooth

# Use just the shared harmonic clock and concert pitch. All parts below are new.
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "music"))
from suite import CHART, QUAVER, BAR
from orchestra import midi

LENGTH = 72.
DOWNBEAT = .068
MUSIC = ("thumb", "earthen", "felt", "company")

# Each integer counts eighths. A short dotted call above the strings:
# F to A-flat, drop a fourth to E-flat, then settle on D-flat.
EARTHEN = (
    "-2 F4 2 Ab4 1 Eb4 3 Db4 4", "Bb3 3 -1 Db4 2 Eb4 3 -3",
    "-3 F4 2 Ab4 1 Bb4 4 Ab4 2", "Eb4 5 Db4 1 C4 3 -3",
    "-1 C4 2 Eb4 2 F4 1 Ab4 3 F4 3", "Db4 5 Bb3 1 -3 Ab3 3",
    "Bb3 3 Db4 4 Eb4 2 F4 2 Eb4 1", "C4 4 -8",
    "-3 F4 2 Db4 1 C4 3 Bb3 3", "Ab3 4 Db4 2 Eb4 4 -2",
    "-1 Gb4 2 F4 1 Db4 4 Bb3 2 Db4 2", "Eb4 7 -5",
    "Ab4 2 C5 1 Gb4 3 F4 5 -1", "Db4 3 F4 2 Gb4 3 Bb4 3 Ab4 1",
    "Gb4 4 Eb4 2 Db4 3 Cb4 2 Bb3 1", "C4 4 -2 Eb4 2 Gb4 2 -2",
    "F4 2 Ab4 1 Eb4 4 Db4 3 -2", "-6 Ab3 2 Db4 1 F4 3",
    "Bb3 5 Ab3 1 Gb3 3 -3", "Ab3 4 Bb3 2 Db4 4 -2",
    "F4 4 Gb4 2 Db4 3 Bb3 3", "Ab3 1 Bb3 2 Db4 5 Eb4 3 Gb4 1",
    "Eb4 5 C4 1 Ab3 3 -1 C4 2", "Db4 6 -6",
)
# On a second kitchen's wire course an answering hand anticipates that
# descent with the lower D-flat. A few sounds are left entirely to the thumb.
FELT = (
    "-1 Db4 1 F4 2 Ab4 1 -1 Eb4 2 Db4 3 Ab3 1", "Bb3 3 -1 Db4 2 Gb4 4 Eb4 2",
    "F4 4 -2 Db4 2 Ab3 1 Bb3 2 -1", "-3 Bb3 2 Db4 1 C4 3 -3",
    "C4 2 F4 1 Ab4 3 -2 Eb4 2 C4 2", "Db4 4 Bb3 2 -1 F4 2 Ab4 1 Gb4 2",
    "Bb4 3 Gb4 1 F4 2 Db4 2 Eb4 2 Bb3 2", "Ab3 4 -8",
    "Bb3 3 F4 1 Ab4 2 C5 4 Db5 2", "Ab4 3 -2 F4 1 Eb4 2 Db4 3 -1",
    "Bb3 2 Gb4 1 F4 3 Db4 3 -2 Bb3 1", "Eb4 3 Db4 2 Bb3 1 -6",
    "-1 Ab4 2 C5 2 Eb5 1 C5 3 Ab4 3", "Bb4 3 F4 2 Db4 3 -1 Gb4 3",
    "-1 Gb4 2 Eb4 1 Db4 2 Cb4 2 Gb3 2 Bb3 2", "C4 2 Eb4 1 Ab4 3 Gb4 2 Eb4 3 -1",
    "Db5 2 Ab4 1 F4 3 Eb4 3 Db4 3", "-3 Ab3 2 C4 1 F4 4 -2",
    "Db4 4 Bb3 2 Eb4 3 Gb4 1 F4 2", "Db4 5 -1 Ab3 4 -2",
    "Bb3 2 F4 1 Gb4 3 Bb4 2 F4 4", "Eb4 3 Db4 3 Bb3 4 -2",
    "C4 2 Eb4 1 Gb4 2 Bb4 1 Ab4 3 Eb4 3", "Db4 5 -1 F3 2 Ab3 1 -3",
)
# Supper. Bowed gut and a closed-lip unison trade breath at the bar.
COMPANY = (
    "Db3 6 Ab3 5 -1", "-3 Gb3 3 F3 3 Eb3 3", "F3 6 Ab3 3 -3", "Gb3 3 Eb3 6 -3",
    "Ab3 6 C4 3 Ab3 3", "Gb3 4 -2 F3 3 Db3 3", "Eb3 5 Bb3 1 Ab3 4 -2", "-12",
    "Db3 4 F3 2 Ab3 6", "F3 5 -1 Eb3 3 Db3 3", "Gb3 5 F3 1 Bb3 5 -1", "Gb3 5 -7",
    "F3 6 Ab3 6", "Db4 3 Bb3 3 Ab3 3 Gb3 3", "Eb3 6 Gb3 3 -3", "Ab3 7 -5",
    "-3 F3 2 Ab3 1 Eb3 3 Db3 3", "C3 6 F3 5 -1", "Gb3 7 -2 Eb3 3", "F3 5 Ab3 4 -3",
    "Db3 6 F3 4 Gb3 2", "Gb3 4 Eb3 2 Bb3 4 -2", "Ab3 6 Eb3 3 C3 3", "Db3 7 -5",
)
ARC = (.78,.73,.85,.66,.72,.76,.87,.57, .81,.75,.88,.72,.97,.96,.86,.72,
       .81,.71,.72,.65,.77,.74,.66,.52)
# Flexible inner beat, stable length of every bar and all shared downbeats.
PUSH = (0.,.016,.012,-.003,.021,.006,.008,.021,.017,-.008,.014,.01)


def start(rng, bar, e):
    return DOWNBEAT+(bar*BAR+e)*QUAVER + PUSH[e]+rng.uniform(-.009, .009)


def notes(lines):
    assert len(lines) == len(CHART) == 24 and len(CHART)*BAR*QUAVER == LENGTH
    for bar, line in enumerate(lines):
        tokens = iter(line.split())
        count = 0
        for symbol in tokens:
            if symbol[0] == "-":
                count += int(symbol[1:])
                continue
            length = int(next(tokens))
            yield bar, count, midi(symbol), length
            count += length
        assert count == BAR, (bar+1, count, line)


def line(mix, rng, key):
    before, last = 0, -1
    part = {"earthen": EARTHEN, "felt": FELT, "company": COMPANY}[key]
    for bar, e, note, duration in notes(part):
        joined = last == bar*BAR+e
        at = start(rng, bar, e) + (.022 if key == "company" else .012)
        gain = ARC[bar] * rng.uniform(.87, 1.08) * (.79 if duration == 1 else 1.)
        if key == "earthen":
            wave = clay(rng, note, duration*QUAVER*.91, before if joined else 0)
            if not joined and at > .2:
                t = clock(.146)
                intake = air(rng,t,720.,3200.) * np.sin(TAU*t/.292)**2
                place(mix, at-.173, intake, .017)
        elif key == "felt":
            wave = hammer(rng, note, duration*QUAVER*.82)
            if e in [0, 6] and bar in [0, 1, 6, 9, 13, 16, 18, 23]:
                place(mix, at+.012, hammer(rng, note-12, .55), gain*.29)
        elif bar in [1, 2, 5, 6, 9, 10, 14, 15, 16, 17, 20, 21, 23]:
            wave = closed(rng, note, duration*QUAVER*.943)*1.03
        else:
            wave = bow(rng, note, duration*QUAVER*.86)*.85
        place(mix, at, wave, gain)
        before, last = note, bar*BAR + e + duration


# Eighth, course in the current voicing, ringing time, thumb pressure.
HANDS = (
    [(0,0,5,.92),(2,2,4,.43),(3,4,4,.63),(5,3,2,.41),(6,1,5,.71),(9,2,3,.51),(10,3,2,.37)],
    [(0,0,6,.94),(1,3,5,.44),(4,4,3,.52),(6,2,5,.65),(8,1,3,.56),(11,3,1,.29)],
    [(0,0,6,.92),(3,2,4,.53),(4,5,3,.45),(6,1,5,.7),(7,4,5,.39),(9,3,3,.51)],
    [(0,0,7,.91),(2,2,3,.3),(3,3,5,.52),(6,1,4,.72),(9,4,3,.47)],
    [(0,0,7,.89),(2,2,4,.47),(3,3,6,.65),(7,1,5,.52),(9,4,3,.38),(11,2,1,.43)],
    [(0,0,6,.87),(3,1,5,.41),(4,2,4,.51),(6,4,4,.63),(8,3,3,.52),(10,5,2,.43)],
    [(0,0,7,.95),(1,2,3,.42),(3,3,4,.63),(5,1,4,.46),(6,4,3,.64),(8,3,3,.42),(10,2,2,.48)],
    [(0,0,7,.8),(1,2,5,.44),(3,3,5,.4),(7,1,3,.44)],
)
ORDER = (0,1,2,3,4,0,5,7, 2,4,6,1,6,5,2,3, 4,0,1,3,2,4,5,7)


def thumb(mix, rng):
    for bar, chord in enumerate(CHART):
        for e, course, length, power in HANDS[ORDER[bar]]:
            at = start(rng,bar,e)
            note = chord[course]
            wave = fret(rng, note, length*QUAVER*.94, course>1)
            place(mix, at, wave, power*ARC[bar])
            if e == 0 and bar in [0, 4, 8, 10, 12, 13, 15, 19, 22]:
                place(mix, at+.029, fret(rng, note+12,.62), .194)
        if bar in [3, 7, 11, 15, 18, 23]:
            continue
        for e in ([3,10] if bar in [2, 5, 9, 12, 13, 14, 21] else [8]):
            at = start(rng,bar,e)
            place(mix, at, modes(rng, 154., [1.,1.83,3.51,5.61], .036), .062)
            t = clock(.114)
            slide = air(rng,t,1120.,3760.) * np.sin(TAU*t/.228)**3
            place(mix, at-.13, slide, .0086)


def render(key):
    rng = generator(key)
    mix = np.zeros_like(clock(LENGTH))
    if key == "thumb":
        thumb(mix, rng)
    else:
        line(mix, rng, key)
    return master(mix, True, -19.8, .142 if key == "thumb" else .192, .686)
