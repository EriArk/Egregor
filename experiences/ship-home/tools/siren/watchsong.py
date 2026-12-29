# SPDX-License-Identifier: GPL-3.0-or-later
"""The Last Span. Original ensemble on the 24-bar Paper Suns harmonic clock."""
from pathlib import Path
import sys

import numpy as np

from players import drum, sing, viol, wire
from workbench import RATE, impact, lay, print_take, rub, rng_for

# Reuse concert pitch, harmonic changes and metre. No existing audio enters a take.
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "music"))
from orchestra import midi
from suite import BAR, CHART, QUAVER

LENGTH = BAR*QUAVER*len(CHART)
PICKUP = .068
PARTS = ("beams", "travel", "brass", "lens", "reed")
# The left shoe and the top shoe span a fifth. The third answers them
# between their pitches. Echo the figure over G-flat, then turn it over.
CALL = (
    "-2 Db4:2 Ab4 F4:4 Eb4:2 Db4", "Bb3:4 Db4:2 Gb4:2 Eb4:2 -2",
    "Bb3:2 F4 Db4:5 Bb3:2 -2", "C4:2 Db4 Eb4:4 Gb4:2 Eb4:3",
    "C4:2 Ab4 F4:3 -2 C4:2 Eb4:2", "Db4:5 Bb3 Gb3:3 -3",
    "Bb3:3 Eb4:2 F4 Gb4:2 F4 Eb4:3", "C4:5 Ab3:2 -5",
    "-1 F4:2 C5 Ab4:3 F4:2 Db4:2 C4", "Db4:3 F4 Ab4:4 Eb4:3 -1",
    "Db4:2 Bb4 Gb4:3 F4:3 -1 Db4:2", "Bb3:3 Db4:2 Eb4:4 -3",
    "C4:2 Eb4 F4:2 Ab4 C5:4 Ab4:2", "Bb4:4 Gb4:2 F4:2 Gb4 Db4:3",
    "Cb4:2 Gb4 Eb4:3 Db4:2 Bb3:3 -1", "C4:2 Eb4:3 Gb4 Ab4:3 -3",
    "Db5:3 Ab4:2 F4 Db4:3 -3", "-1 C4:2 Ab4 F4:4 C4:2 Eb4:2",
    "Db4:4 Bb3:2 Eb4:3 -3", "Ab3:3 F4:2 Eb4 Db4:4 -2",
    "Bb3:2 F4 Db4:4 -2 Bb3:2 Ab3", "Gb3:2 Db4 Bb3:4 Eb4:2 Gb4:3",
    "C4:2 Ab4 Gb4:3 Eb4:2 C4:2 Ab3:2", "Db4:7 -5",
)
SHAPE = (.78,.71,.73,.8,.85,.67,.83,.64, .79,.82,.84,.74,.93,1.,.9,.83,
         .9,.82,.71,.75,.8,.86,.79,.56)
LEAN = (.0,.017,.011,-.004,.012,.009,.004,.016,.008,-.01,.006,.012)


def call():
    assert len(CALL) == len(CHART) == len(SHAPE) == 24 and LENGTH == 72.
    for bar, phrase in enumerate(CALL):
        pos = 0
        for token in phrase.split():
            if token.startswith("-"):
                pos += int(token[1:])
                continue
            sym, _, count = token.partition(":")
            n = int(count or 1)
            yield bar, pos, midi(sym), n
            pos += n
        assert pos == BAR, (bar, pos, phrase)


def onset(rng, bar, e):
    return (bar*BAR+e)*QUAVER + PICKUP + LEAN[e] + rng.uniform(-.008, .008)


def teller(buf, rng, part):
    prev, end = 0, -1
    for bar, e, note, n in call():
        if part == "reed":
            note -= 12
        elif part == "lens" and bar in [0, 2, 5, 7, 11, 14, 18, 20, 23]:
            note += 12
        joined = end == bar*BAR+e
        at = onset(rng, bar, e)+(.021 if part == "brass" else .012)
        wave = sing(rng, part, note, QUAVER*n, joined, prev)
        gain = SHAPE[bar] * (1. if n >= 3 else .84) * rng.uniform(.89, 1.03)
        if part == "lens":
            # A second disc answers only on the long notes.
            if n >= 4:
                lay(buf, at+.107, sing(rng, part, note-12, .68, False, 0), gain*.32)
        else:
            if not joined:
                lay(buf, at-.156, rub(rng,.158,463.,3140.,.089), .026)
            if part == "reed" and n > 1:
                lay(buf, at-.008, impact(rng,351.,[1.,1.98,3.83],.023), .056)
            if part == "brass" and bar in [12, 13, 16, 23] and n >= 3:
                lay(buf, at+.043, sing(rng, part, note-12, .72, False, 0), gain*.26)
        lay(buf, at, wave, gain)
        prev, end = note, bar*BAR+e+n


def beams(buf, rng):
    """A low, brushed string desk runs under the caller's silences."""
    for bar, chord in enumerate(CHART):
        rise = 8 <= bar < 16
        for e, i, n, gain in ([(0,0,7,.84),(6,1,5,.59),(2,3,8,.33)] if not rise else
                              [(0,0,5,.83),(4,1,4,.67),(8,2,4,.55),(1,4,9,.29)]):
            start = onset(rng,bar,e)
            wave = viol(rng, chord[i], n*QUAVER, i<=1)
            lay(buf, start, wave, gain*SHAPE[bar])
        # The high sustained interval turns against a moving bass.
        finger = [2,3,2,3,3,2,2,4][bar%8]
        lay(buf, onset(rng,bar,3), viol(rng,chord[finger]+12,1.82,False), .205)
        if bar not in [7, 11, 15, 23]:
            lay(buf, onset(rng,bar,9), wire(rng,chord[3],.51), .37)


# Quaver, index into that bar's chord, pressure. The picking hand trades
# 3+3 and 2+2+2 with a shallow frame drum. Space before the return.
ROLLS = (
    [(0,2,.83),(2,4,.52),(4,3,.76),(6,1,.9),(7,3,.44),(9,5,.65)],
    [(0,1,.8),(3,4,.68),(4,3,.52),(6,2,.86),(8,5,.48),(10,3,.62)],
    [(0,2,.7),(1,3,.52),(3,4,.8),(5,2,.42),(7,3,.74),(8,5,.33),(10,4,.61)],
    [(0,1,.97),(2,3,.59),(3,4,.75),(6,2,.58),(9,3,.38)],
    [(0,2,.82),(1,4,.46),(3,5,.55),(4,3,.56),(6,1,.86),(8,3,.72),(9,4,.58),(11,5,.47)],
    [(0,1,.9),(3,3,.52),(4,4,.39),(6,2,.6)],
)
ROUTE = (0,1,0,2,3,2,1,5, 2,0,4,3,4,4,1,3, 2,1,0,2,0,1,3,5)


def travel(buf, rng):
    for bar, chord in enumerate(CHART):
        for e, i, gain in ROLLS[ROUTE[bar]]:
            at = onset(rng,bar,e)
            dwell = .73 if e in [0,6] else .39
            lay(buf, at, wire(rng, chord[i], dwell), gain*SHAPE[bar])
            if e == 0 and bar in [0,3,6,8,10,12,13,16,20,23]:
                lay(buf, at+.031, wire(rng,chord[2]+12,.69), .27)
        for e in ([0,6,9] if ROUTE[bar] in [2,4] else [0] if bar%4==3 else [0,7]):
            head = drum(rng, 106. if e==0 else 148., .143 if e==0 else .074)
            lay(buf, onset(rng,bar,e)+.019, head, SHAPE[bar])
        for e in ([4,10] if 8 <= bar < 15 else [4]):
            lay(buf, onset(rng,bar,e)-.054, rub(rng,.132,1123.,4220.,.038), .013)


def render(part):
    rng = rng_for(part)
    buf = np.zeros(round(RATE*LENGTH))
    if part == "beams":
        beams(buf, rng)
    elif part == "travel":
        travel(buf, rng)
    else:
        teller(buf, rng, part)
    return print_take(buf, loop=True, music=True, db=-20.)
