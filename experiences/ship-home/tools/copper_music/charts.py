# SPDX-License-Identifier: GPL-3.0-or-later
"""Two Copper Gardens scores. Concert pitch, twelve quavers per bar."""
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "music"))
from frontier import BARS, song
from orchestra import midi
from suite import CHART

TITLES = {"cg_watermark": "The High-Water Mark", "cg_small_rivers": "Small Rivers in the Leaves"}

# Two rings seen through the water. The first falls a semitone and a
# major third, then reaches up a fifth. Turn it over in the other piece.
MARK = [
    "- Db4+:3 C4:2 Ab3:3 Eb4:3", "Db4:5 Bb3:2 Gb3:3 -:2",
    "-:2 F3:3 Ab3 Bb3:4 Db4:2", "Eb4+:5 Db4:3 Bb3.:2 -:2",
    "C4:3 Ab3:2 F3 Eb3:4 -:2", "- Ab3:2 Bb3 Db4:5 C4:2 Db4",
    "F4+:4 Eb4:2 Bb3:4 Gb3:2", "C4:4 Bb3 Ab3:4 -:3",
]
GATE = [
    "C4:2 Db4:2 F4+:3 Bb3:3 Ab3:2", "Bb3:3 Db4 Eb4:3 Db4:3 -:2",
    "- F4:2 Db4 C4:2 Bb3:3 Db4:3", "Eb4:4 Gb4:2 Db4:3 Bb3.:2 -",
    "Ab3:2 C4:3 Eb4 F4+:4 Ab4:2", "Gb4:5 F4 Eb4:2 Db4:2 -:2",
    "F4:3 Gb4:2 Bb4 Eb4:3 Db4:3", "C4:4 Bb3 Ab3:4 -:3",
]

# Right-hand colours, low to high. No literal chord playback. The cimbalom
# selects different pairs from these voicings in each measure. The closed
# intake leans on major sevenths, ninths and an occasional raised fourth.
CLOSED = [
    "Ab3 C4 Eb4 F4", "Bb3 Db4 F4 C5", "F3 Ab3 C4 Db4", "Gb3 Bb3 Db4 Eb4",
    "Ab3 C4 Eb4 G4", "Bb3 Db4 F4 Ab4", "Gb3 Bb3 Db4 F4", "Gb3 Bb3 C4 Eb4",
    "Ab3 C4 Db4 F4", "F3 Ab3 Db4 Eb4", "F3 Bb3 Db4 C5", "Gb3 Bb3 Db4 F4",
    "Ab3 C4 Eb4 G4", "Bb3 Db4 F4 Ab4", "Gb3 Bb3 Db4 Eb4", "Gb3 Ab3 C4 Eb4",
    "Ab3 C4 Eb4 F4", "Ab3 Db4 F4 Ab4", "Gb3 Ab3 Db4 F4", "F3 Bb3 Db4 F4",
    "Bb3 Db4 F4 Ab4", "Gb3 Bb3 Db4 Eb4", "Gb3 Bb3 C4 Eb4", "Ab3 Bb3 Db4 Eb4",
]
OPEN = [
    "F3 Bb3 Db4 Eb4", "Gb3 Bb3 Db4 Eb4", "Ab3 Bb3 Db4 F4", "Gb3 Bb3 Db4 Eb4",
    "F3 Ab3 C4 Eb4", "F3 Ab3 Bb3 Db4", "Gb3 Bb3 Db4 F4", "Gb3 Bb3 C4 Eb4",
    "F3 Ab3 C4 Db4", "Ab3 Db4 Eb4 F4", "Gb3 Bb3 Db4 F4", "Gb3 Bb3 Db4 F4",
    "Ab3 C4 Eb4 F4", "Gb3 Bb3 Db4 F4", "Gb3 Bb3 Db4 Eb4", "Gb3 Ab3 C4 Eb4",
    "F3 Ab3 Bb3 Eb4", "Ab3 Db4 F4 Ab4", "Ab3 Db4 F4 Gb4", "F3 Bb3 Db4 F4",
    "F3 Bb3 Db4 F4", "Gb3 Bb3 Db4 Eb4", "Gb3 Bb3 C4 Eb4", "F3 Bb3 Db4 Eb4",
]


def wheels(m, flowing):
    """Slower wheel under the measure. Three or four strokes above it."""
    for i in range(BARS):
        j = i % 24
        second = i >= 24
        bass, fifth = CHART[j][:2]
        colour = list(map(midi, (OPEN if flowing else CLOSED)[j].split()))
        # A weight on the bottom string in every bar. Move to the next
        # course under the higher arch, lift the bow before each cadence.
        divided = (flowing and j % 4 != 3) or (second and 8 <= j < 15)
        length = 5.39 if divided else 8.32 if j in (3, 7, 15, 23) else 10.71
        m.play("bass", i, -.085, bass, length, .158 if flowing else .14, -.045, .32)
        if divided:
            m.play("bass", i, 6., fifth, 4.64, .111, .042, .37)
        if j in (1, 3, 6, 9, 11, 14, 17, 19, 21) or (second and j != 23):
            pitch = colour[1 if j % 3 else 0]
            if not flowing and i == 40:
                m.play("viol", i, 1.43, pitch, 3.36, .064, -.38, .48)
                m.play("viol", i, 5., pitch+1, 4.87, .057, -.38, .48, pitch)
            else:
                m.play("viol", i, 1.43 if second else .44, pitch, 8.42,
                       .073 if flowing else .063, .35 if flowing else -.38, .48)
        if flowing:
            # The recovered wheel comes round in three groups of four.
            hand = [(0., 0), (2.48, 2), (4., 1), (8., 3), (9.51, 2)] if not second else [
                (.1, 0), (1.49, 1), (4., 3), (6., 2), (8., 1), (10.04, 2)]
            if j % 4 == 3:
                hand = [(0., 2), (4., 0), (8.43, 1)]
            elif j in (9, 13, 18):
                hand = [(0., 0), (1., 2), (4., 1), (5., 3), (8., 2), (9., 1)]
        else:
            # One spoke missing, 3+2+3+4. On the return the empty place
            # migrates across the bar. Allow the solo hammers to ring.
            hand = [(0., 0), (3., 2), (5., 1), (8., 3)]
            if second:
                hand = [(1., 2), (5., 0), (7., 1), (10., 2)]
            if j % 4 == 3:
                hand = [(0., 1), (5., 0)]
            if 8 <= i < 16 or 40 <= i < 46:
                hand = [(0., 0), (5., 1)]
        if j in (7, 15):
            hand = hand[:-1]
        if j == 23:
            hand = [(0., 0), (3.23, 1), (8.19, 3), (10.61, 2)]
        for k, (at, degree) in enumerate(hand):
            edge = -.37 if flowing else .32
            level = (.121 if flowing else .105) * (1. if k % 2 == 0 else .75)
            m.play("course" if flowing else "damped", i, at, colour[degree],
                   3.86 if flowing else 2.69, level, edge+.046*(degree-1.5), .47)
        if j in (2, 6, 10, 13, 14, 18, 21) or (flowing and second and j % 4 == 0):
            m.play("jar", i, 0., bass+12, 1., .075, .26, .51)
            if flowing:
                m.play("rim", i, 7.93, fifth+12, 1., .047, .21, .44)


def watermark(m):
    wheels(m, False)
    song(m, "clarinet", 0, MARK, .267, -.14, .39)
    song(m, "viol", 2, [
        "Db4:5 - Ab3:3 F3:3", "Gb3:4 -:4 Bb3:2 Db4:2",
        "Eb4:6 C4:3 -:3", "Db4:3 F4:3 -:3 Ab3:3",
        "Bb3:4 Gb3:2 F3:3 -:3", "-:3 Eb3:3 Gb3:4 -:2",
    ], .125, .25, .52)
    # The surface keeps the image above, the bell of the clarinet turns
    # down the shaft. Let the C-flat in bar 15 sound for the whole stroke.
    song(m, "course", 8, [
        "-:2 Db5:2 C5 Ab4:4 F4:3", "Eb4:2 F4:2 Ab4:3 Db5:3 -:2",
        "F5+:3 Db5 C5:2 Bb4:4 Ab4:2", "Gb4:4 F4:2 Eb4:3 -:3",
        "C5:2 Eb5 F5+:4 G5:2 Eb5:3", "Db5:3 Bb4 F4:3 Gb4:3 -:2",
        "Eb5+:5 Db5 Bb4:3 Gb4:3", "C5:4 Bb4 Ab4:3 -:4",
    ], .217, .16, .59, gate=1.27)
    song(m, "clarinet", 8, [
        "F3:5 C4:2 Db4:3 -:2", "Ab3:6 F3:3 Eb3:3",
        "Db3:5 F3:3 Gb3:3 -", "-:3 Bb3:4 Gb3:2 Eb3:3",
        "Ab3:4 G3:2 F3:4 -:2", "Db4:4 Bb3:3 Gb3:3 F3:2",
        "Cb3+:8 Eb3:3 -", "Gb3:3 Ab3:5 -:4",
    ], .188, -.21, .47)
    song(m, "viol", 16, [
        "Ab4:4 F4:2 Eb4:3 Db4:3", "F4:5 Db4:2 Ab3:3 -:2",
        "-:2 Bb3:2 Db4 Eb4:4 F4:3", "Db4:4 Bb3:2 F3:3 -:3",
        "Gb3:4 F3:2 Bb3:3 Db4:3", "Eb4:5 Db4 Bb3:3 -:3",
        "C4:2 Eb4:2 Gb4:3 Eb4:3 C4:2", "Db4:7 -:5",
    ], .217, .14, .5)
    song(m, "clarinet", 19, [
        "-:4 F3:2 Ab3:3 Db4:3", "Bb3:6 -:6", "Gb3:3 Bb3:2 Db4 Eb4:3 -:3",
        "Gb3:3 Eb3:3 C3:4 -:2", "Ab2:4 Db3:3 -:5",
    ], .139, -.29, .44)
    # Second pass. The old level is now visible on the wall. A low
    # answer arrives first, a suspended pair of free reeds opens above it.
    song(m, "viol", 24, MARK, .201, .18, .48)
    song(m, "clarinet", 24, [
        "Ab2:4 Db3:3 F3:3 -:2", "Gb3:4 F3:2 Eb3:3 Db3:3",
        "F3:5 Ab3:3 -:4", "-:3 Db4:3 Bb3:3 Ab3:3",
        "Eb4:5 C4:2 Ab3:3 -:2", "-:3 Gb3:3 F3:4 Ab3:2",
        "Bb3:3 Db4:3 Gb3:4 -:2", "Eb3:5 Ab2:4 -:3",
    ], .163, -.2, .41)
    song(m, "reed", 28, [
        "Ab4:5 -:3 F4:4", "Db4:6 -:2 Bb3:4",
        "Gb4:4 F4:2 Eb4:3 -:3", "C4:4 Eb4:3 -:5",
    ], .088, -.33, .58)
    song(m, "clarinet", 32, [
        "Db4+:4 C4:2 Ab3:3 F4:3", "Eb4:3 Db4:3 Ab3:4 -:2",
        "F3:4 Gb3:2 Bb3:3 Db4:3", "F4:5 Eb4 Db4:3 -:3",
        "- Ab3:2 C4:2 Eb4 F4:4 G4:2", "Gb4:5 F4:2 Db4:4 -",
        "Eb4:4 Db4:2 Cb4+:4 Bb3:2", "Ab3:6 Gb3:3 -:3",
    ], .246, -.1, .4)
    song(m, "viol", 32, [
        "-:4 F4:2 Db4:6", "Ab3:4 F4:3 Eb4:3 -:2",
        "Db4:5 F4:2 Gb4:3 Ab4:2", "Bb4:4 Gb4:2 F4:4 -:2",
        "C5:5 Ab4:2 F4:4 -", "Bb3:3 Db4:3 F4:4 Gb4:2",
        "Bb4:3 Gb4:3 Eb4:4 Db4:2", "C4:4 Eb4:4 -:4",
    ], .147, .24, .55)
    song(m, "course", 40, MARK[:4] + [
        "C4:3 Bb3:2 Gb3 Eb3:2 F3:2 -:2", MARK[5],
    ], .172, .16, .58, 12, 1.21)
    song(m, "clarinet", 40, [
        "Db3:5 Ab3:4 -:3", "F3:4 Ab3:3 Db4:3 -:2",
        "Bb3:6 Gb3:3 F3:3", "Ab3:5 F3:3 -:4",
        "-:3 Db4:3 Bb3:4 Ab3:2", "Gb3:4 Eb3:3 Bb2:3 -:2",
        "C3:3 Eb3:2 Gb3 Ab3:4 -:2", "Db3:7 -:3 Ab3:2",
    ], .204, -.16, .43)


def small_rivers(m):
    wheels(m, True)
    song(m, "reed", 0, GATE, .207, .13, .36)
    # The low player takes a full breath before each upward turn.
    song(m, "clarinet", 1, [
        "-:5 Gb3:3 Bb3:2 Ab3:2", "F3:5 Ab3:4 -:3",
        "Gb3:4 Bb3:2 Ab3:4 -:2", "C4:3 Ab3:3 F3:4 -:2",
        "-:4 Db3:3 Gb3:3 Ab3:2", "Bb3:3 Db4:2 Eb4:4 Gb3:3", "Ab3:6 Eb3:3 -:3",
    ], .143, -.24, .39)
    song(m, "viol", 8, [
        "Db4:3 F4:2 Ab4 Bb4+:4 C5:2", "Db5:4 Ab4:2 Eb4:3 -:3",
        "F4:2 Gb4:2 Bb4:4 Db5:3 C5", "Bb4:4 Gb4:2 F4:3 -:3",
        "Eb4:3 F4:2 Ab4 C5+:3 Eb5:3", "Db5:5 Bb4:2 F4:4 -",
        "Gb4:2 Bb4:2 Db5:4 Eb5:4", "C5:4 Ab4:3 Eb4:3 -:2",
    ], .221, -.1, .45)
    song(m, "reed", 8, [
        "F4:4 Db4:3 Bb3:3 -:2", "-:3 Ab3:2 Db4:3 F4:4",
        "Gb4:3 F4:3 Db4:4 -:2", "-:3 Bb3:3 Db4:3 Eb4:3",
        "F4:5 Eb4 C4:4 -:2", "Db4:3 F4:2 Gb4 Bb4:3 Ab4:3",
        "Gb4:4 Eb4:3 Db4:3 -:2", "Eb4:3 C4:3 Ab3:4 -:2",
    ], .121, .26, .41)
    # Two registers pass the same drop of water. Everything falls away
    # before the seam except for the returning sound of two felt beaters.
    song(m, "clarinet", 16, [
        "-:2 C4 Db4:2 F4 Ab4+:3 F4:3", "Db4:6 Ab3:3 -:3",
        "Bb3:3 Db4:3 Gb4:3 F4:3", "Db4:4 Bb3:2 F3:3 -:3",
        "F3:2 Gb3:3 Bb3 Db4:3 F4:3", "Eb4:5 Db4:2 Bb3:3 -:2",
        "C4:4 Eb4:2 Gb4:3 C4:3", "Db4:7 -:5",
    ], .213, -.15, .41)
    song(m, "course", 18, [
        "-:3 Gb4:2 Ab4 Bb4:4 Db5:2", "F5:4 Db5:2 Bb4:3 -:3",
        "Gb4:4 F4:2 Db4:4 -:2", "-:3 Bb4:2 Ab4 Gb4:3 Eb4:3",
        "C5:2 Eb5:2 Gb5:4 Eb5:3 C5", "Db5:5 -:3 Ab4:2 C5:2",
    ], .169, .35, .53, gate=1.13)

    # On the second turn the reeds are heard above the viol, inverting
    # the opening of the quiet piece against its original contour.
    song(m, "viol", 24, GATE, .169, -.12, .45)
    song(m, "reed", 24, [
        "Db5:4 C5:2 Ab4:3 Eb5:3", "Db5:4 Bb4:2 Gb4:3 -:3",
        "Ab4:3 Bb4:2 Db5 F5:4 Eb5:2", "Db5:3 Bb4:3 Ab4:3 -:3",
        "C5:4 Ab4:2 F4:4 -:2", "Bb4:3 Db5:3 Gb4:3 F4:3",
        "Eb4:4 F4:2 Bb4:3 Gb4:3", "Eb4:5 C4:3 -:4",
    ], .154, .22, .49)
    song(m, "clarinet", 32, [
        "F3:3 Ab3:2 C4 Db4:4 F4:2", "Eb4:5 Db4 Ab3:3 -:3",
        "Bb3:4 F3:2 Gb3:4 Ab3:2", "Bb3:3 Db4:2 F4 Eb4:4 -:2",
        "C4:2 Eb4:2 F4:4 Ab4:3 G4", "Gb4:4 F4:3 Db4:3 -:2",
        "Eb4:5 Db4:2 Bb3:3 Gb3:2", "Ab3:7 -:5",
    ], .199, -.2, .43)
    song(m, "viol", 32, [
        "-:3 F4:2 Ab4 Bb4:4 C5:2", "Db5:5 Ab4:2 F4:3 -:2",
        "Gb4:3 Bb4:3 Db5:4 F5:2", "Eb5:5 Db5 Bb4:4 -:2",
        "Ab4:3 C5:3 Eb5:3 F5+:3", "Gb5:4 F5:2 Db5:3 Bb4:3",
        "Gb4:2 Bb4:3 Db5 Eb5:4 Db5:2", "C5:3 Bb4:2 Ab4 Eb4:4 -:2",
    ], .195, .21, .53)
    song(m, "reed", 36, [
        "-:3 F4:4 C4:3 Eb4:2", "Db4:3 F4:3 Bb4:4 -:2",
        "Gb4:4 Eb4:2 Db4:4 -:2", "C4:3 Eb4:3 Ab3:4 -:2",
    ], .111, .31, .43)
    song(m, "reed", 40, [
        "C4:2 Db4:2 F4:3 Bb3:3 Ab3:2", "Db4:4 F4:2 Ab4:4 -:2",
        "Gb4:4 F4:2 Db4:3 Bb3:3", "F4:4 Db4:2 Bb3:4 -:2",
        "F4:2 Gb4:2 Bb4:3 F4:3 Db4:2", "Eb4:4 Bb3:3 Gb3:3 -:2",
        "Ab3:2 C4:2 Eb4:4 C4:2 Bb3:2", "Db4:6 -:6",
    ], .202, .12, .38)
    song(m, "clarinet", 43, [
        "-:3 Ab3:4 F3:3 Eb3:2", "Db3:3 F3:3 Gb3:4 -:2",
        "Bb3:3 Db4:3 Eb4:3 Gb3:3", "C4:4 Bb3:2 Ab3:4 -:2", "F3:4 Db3:4 -:4",
    ], .143, -.3, .4)


SCORES = {"cg_watermark": watermark, "cg_small_rivers": small_rivers}
