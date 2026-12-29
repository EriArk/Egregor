# SPDX-License-Identifier: GPL-3.0-or-later
"""When the Shutters Rise. Three compatible desks, two orchestrations apiece."""
import sys

import numpy as np

from loft import RATE, TOOLS, place, print_take, rasp, source
from voices import accordion, bowed, gut, mouth, skin, wire

sys.path.insert(0, str(TOOLS/"music"))
from orchestra import midi
from suite import BAR, CHART, QUAVER

LENGTH = BAR*len(CHART)*QUAVER
DESKS = (("parlour", "bellows"), ("fiddle", "hammers"), ("flute", "humming"))
PARTS = sum(DESKS, ())
# F–A flat–D flat at the half-open shutter. The second player answers
# in contrary motion. In the third verse they exchange the two phrases.
PEN = (
    "-1 F4 Ab4 Db5:3 C5 Bb4 Ab4:2 F4:2", "Eb4:3 Gb4 Bb4:3 Ab4 Gb4:2 -2",
    "-3 F4:2 Db4:2 Bb3 Db4:3 -1", "C4:4 Eb4:2 -2 Eb4 Gb4 Eb4:2",
    "F4:3 Ab4 C5 Ab4:3 F4:2 Eb4:2", "Db4:4 -2 Bb3:2 Db4 Gb4:3",
    "F4 Eb4:3 Bb3:2 -1 Gb4 F4 Eb4:3", "C4:5 -7",
    "-1 F4 Ab4 Db5:2 F5 Eb5:3 Db5 C5:2", "Ab4:3 F4:2 Ab4 Db5:4 -2",
    "Bb4:3 Db5 Eb5 Gb5:3 F5:2 Eb5:2", "Db5:4 Bb4:2 Gb4 F4 Eb4:3 -1",
    "C5:2 Ab4 F4:3 -1 F4 Ab4 C5:3", "Bb4:2 Db5:3 Eb5 Db5:3 Bb4:2 -1",
    "Cb5:3 Gb4 Bb4 Eb5:3 Db5 Cb5:3", "C5:4 Bb4 Ab4:3 -4",
    "-4 Ab4 F4:3 Eb4:2 Db4:2", "C4:3 F4:3 -2 Ab4 F4:2 -1",
    "Gb4:4 -2 Bb3 Db4 Eb4:4", "-3 F4:2 Ab4 Db5:3 -3",
    "Bb4:4 Gb4 F4:3 Db4:2 -2", "-1 Gb4 F4 Eb4:4 Bb3 Db4:2 Eb4:2",
    "C4:2 Eb4 Ab4:3 -1 Gb4 Eb4 C4:3", "Db4:6 -6",
)
LEAF = (
    "-7 Db4 Ab3 Db4:3", "Gb4:4 -2 Eb4:2 Db4 Bb3:3",
    "Db4 F4:2 Bb4:4 Ab4 F4 Db4:3", "Eb4:3 -3 C4 Eb4:2 C4:2 -1",
    "-5 Ab3 C4:2 Db4 C4:3", "Bb3:3 Db4 F4 Gb4:4 -3",
    "-3 Eb4:2 Gb4 Bb4:3 Gb4 F4:2", "Eb4:4 C4:2 Ab3:3 -3",
    "Db4:3 F4:3 Ab4:2 F4 Db4:3", "C4:2 Db4 F4:4 Eb4 Db4:3 -1",
    "-3 Gb4:3 Db5:2 Bb4:2 Ab4:2", "Gb4:3 F4 Eb4:4 -4",
    "Ab4:3 F4 Eb4:3 C4:2 -3", "Db4:2 Gb4:3 F4 Bb4:3 Gb4:2 -1",
    "Gb4:4 Eb4:2 Cb4:4 -2", "Eb4:3 C4 Eb4 Ab4:3 C5:2 Ab4:2",
    "-1 F4 Ab4 Db5:3 C5 Bb4 Ab4:2 F4:2", "Ab4:3 F4:3 C5:2 Ab4 F4:3",
    "Eb4:3 Gb4 Bb4 Db5:3 Bb4 Gb4:3", "F4:4 Ab4:2 -2 F4 Ab4 Db5:2",
    "Db5:3 Bb4 Ab4 Gb4:4 -3", "Bb4:3 Gb4:3 Eb4 F4 Gb4:4",
    "Eb4:3 Ab4:2 Bb4 C5:3 Ab4:2 -1", "F4:3 Eb4 Db4:5 -3",
)
DYNAMIC = (.79,.68,.82,.63,.83,.79,.74,.55, .92,.78,.96,.76,.86,.9,1.,.77,
           .77,.71,.83,.72,.83,.77,.67,.56)
LEAN = (.005,.019,.012,-.004,.014,.008,.002,.02,.009,-.007,.013,.012)
# Position, low chord tone, quavers under the finger and emphasis.
WALK = (
    ((0,0,4,.98),(5,1,1,.57),(6,0,3,.86),(10,1,2,.64)),
    ((0,0,5,1.),(6,1,4,.82)),
    ((0,0,3,1.),(4,1,2,.71),(7,0,2,.87),(9,1,2,.73)),
    ((0,0,7,1.),(9,1,2,.66)),
    ((0,0,2,.99),(3,1,2,.81),(5,0,1,.57),(6,1,2,.85),(9,0,2,.79)),
    ((0,0,8,1.),),
)
ROUTE = (0,1,2,3,0,1,2,5, 4,2,0,1,4,0,3,5, 3,1,0,2,1,0,3,5)


def notes(line):
    assert len(line) == len(CHART) == len(DYNAMIC) == 24 and LENGTH == 72.
    for bar, text in enumerate(line):
        e = 0
        for token in text.split():
            if token.startswith("-"):
                e += int(token[1:])
            else:
                key, _, beats = token.partition(":")
                n = int(beats or 1)
                yield bar, e, midi(key), n
                e += n
        assert e == BAR, (bar+1, e, text)


def at(rng, bar, e):
    return .071+QUAVER*(bar*BAR+e)+LEAN[e]+rng.uniform(-.008,.008)


def foundation(x, rng, reeds):
    for bar, chord in enumerate(CHART):
        gain = DYNAMIC[bar]
        for e, k, n, strength in WALK[ROUTE[bar]]:
            start = at(rng,bar,e)
            voice = gut(rng, chord[k], n*QUAVER, n >= 4)
            place(x,start,voice,gain*strength)
            if e in [0,6,7] and (e == 0 or bar%3 == 0):
                place(x,start+.018,skin(rng,e>0),.123*gain)
        if bar in (7,15,23):
            if bar == 23:
                place(x, at(rng,bar,3), gut(rng,chord[0]+12,.91,True),.33)
            continue
        if reeds:
            for e in ([2,7,10] if ROUTE[bar] in (0,4) else [3,8]):
                for j, k in enumerate([2,3,4]):
                    voice = accordion(rng,chord[k],.31 if e>6 else .55)
                    place(x,at(rng,bar,e)+.006*j,voice,gain*(.091 if k==4 else .143))
        else:
            roll = [2,3,5,7,9,10] if bar % 4 != 3 else [3,5,8]
            for j, e in enumerate(roll):
                k = [3,2,4,2,3,5][j]
                place(x,at(rng,bar,e),wire(rng,chord[k],.52),gain*(.416 if j%2 else .287))
                if j in [1,4]:
                    place(x,at(rng,bar,e)+.024,wire(rng,chord[4],.46),gain*.169)
        if bar%2 == 0:
            place(x,at(rng,bar,9)-.112,rasp(rng,.149,980.,4900.,.052),.028)


def treble(x, rng, part):
    cart = part in DESKS[1]
    hammer = part == "hammers"
    vowel = part == "humming"
    prev, end = 0, -1
    for bar, e, pitch, n in notes(PEN if cart else LEAF):
        if not cart and not vowel and bar in [0,1,2,4,5,7,12,14]:
            pitch += 12
        if vowel and pitch >= 74:
            pitch -= 12
        start = at(rng,bar,e)+(.008 if cart else .026)
        legato = prev if end == bar*BAR+e else 0
        l = n*QUAVER
        volume = DYNAMIC[bar]*(1. if n >= 3 else .81)*rng.uniform(.91,1.04)
        if hammer:
            place(x,start,wire(rng,pitch,l,True),volume)
            if n>=3 and bar not in [3,11,15]:
                place(x,start+.066,wire(rng,pitch-12,min(l,.6),True),volume*.35)
        elif cart:
            place(x,start,bowed(rng,pitch,l,legato),volume)
        else:
            place(x,start,mouth(rng,pitch,l,legato,vowel),volume)
            if not legato:
                place(x,start-.147,rasp(rng,.15,516.,3430.,.082),.031)
            if vowel and n>=3 and bar in [1,6,8,10,12,14,17,20,22,23]:
                place(x,start+.049,mouth(rng,pitch-12,.86*l,0,True),volume*.357)
        prev, end = pitch, bar*BAR+e+n
    for bar, chord in enumerate(CHART):
        if cart:
            if bar in [0,2,7,13,15,16,20,23]:
                for j, index in enumerate([1,2,3,4]):
                    k = [6,7,9,10][j]
                    place(x,at(rng,bar,k),wire(rng,chord[index],.53,True,True),
                          .151 if hammer else .29)
        else:
            # Occasional tiny steel tongues inside the rests of the wind part.
            if bar in [0,4,9,11,12,15,18,21]:
                for j, index in enumerate([3,4,3]):
                    place(x,at(rng,bar,2*j),wire(rng,chord[index]+12,.41,False,True),.263)


def render(part):
    x = np.zeros(round(RATE*LENGTH))
    rng = source(part)
    if part in DESKS[0]:
        foundation(x,rng,part=="bellows")
    else:
        treble(x,rng,part)
    return print_take(x, loop=True, music=True, db=-19.63 if part in DESKS[0] else -20.)
