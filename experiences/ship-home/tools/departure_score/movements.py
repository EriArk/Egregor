# SPDX-License-Identifier: GPL-3.0-or-later
"""Departure · two 48-bar scores in concert pitch on the Paper Suns chart.

Bars are zero based. Each bar has twelve quavers. See frontier.song for
lengths, rests, accents and slurs and frontier.roll for the chord fingers.
"""
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "music"))
from frontier import BARS, roll, song, strings
from suite import ANSWER, CHART, MELODY

TITLES = {"leaves_in_orbit": "Leaves in Orbit", "a_shared_horizon": "A Shared Horizon"}

# Two short steps on the path, a sixth up to the canopy. Touch the lower
# neighbour on the way out of the long note. The flight takes the same leap.
CANOPY = [
    "-:2 Ab4:2 F4:2 Db5+:4 C5 Db5", "Bb4:5 Ab4 Gb4:3 -:3",
    "- F4:3 Db4:2 Bb4+:3 C5:2 Db5", "Eb5:4 Db5:2 Bb4:3 Ab4.:2 -",
    "C5:3 Ab4:3 F4:4 Eb4:2", "Db4:3 -:2 Ab4 Bb4:3 Db5:3",
    "F5:5 Eb5 Db5:2 Bb4 Gb4:3", "Ab4:3 Bb4:2 C5 Ab4:4 -:2",
]
ROOTS = [
    "Db4:4 C4:2 Bb3:4 -:2", "-:3 Ab3:2 Db4 F4:4 Eb4:2",
    "Db4:3 Bb3:2 Gb3 F3:4 -:2", "Gb3:3 Bb3:2 Db4 Eb4+:5 F4",
    "Ab4:4 G4:2 F4:3 C4:3", "Db4:6 -:2 Bb3 Db4:3",
    "Eb4+:4 Gb4:2 Db4:3 Bb3:3", "C4:5 Bb3 Ab3:4 -:2",
]
VISTA = [
    "-:3 Db5:2 Bb4 Gb5+:5 F5", "Eb5:3 Db5:3 Bb4:3 -:3",
    "C5:4 Bb4:2 Ab4:3 Eb5:2 C5", "Db5:5 - Ab4:3 F4:3",
]


def garden(m):
    # Through the door. English horn enters in a gap between flute breaths.
    song(m, "alto", 0, CANOPY, .29, -.17, .41)
    song(m, "anglais", 1, [
        "-:6 Bb3:3 Db4:3", "F4:5 Eb4 Db4:4 -:2",
        "-:3 Gb3:3 Bb3:4 Db4:2", "Eb4:4 C4:2 Ab3:3 -:3",
        "Bb3:4 Db4:2 F4:4 Eb4:2", "Db4:6 -:3 Bb3:3", "C4:4 Eb4:2 Gb4:3 Eb4:3",
    ], .157, .3, .4)
    song(m, "anglais", 8, ROOTS, .253, .23, .39)
    song(m, "alto", 9, [
        "Ab4:6 -:3 Db5:3", "F5:4 Eb5 Db5 Bb4:3 -:3", "-:4 Bb4:2 Gb5+:3 F5 Eb5:2",
        "C5:5 -:3 Eb5 F5:3", "Gb5:3 F5:2 Db5 Bb4:5 -",
        "-:3 Bb4:2 Gb4 Eb5:4 Db5:2", "Eb5:3 C5:3 Ab4:4 -:2",
    ], .187, -.29, .49)
    # The view opens. A few familiar bars in a new register, then the
    # sixth again. Leave one voice alone on the turn into the next pass.
    song(m, "anglais", 16, MELODY[16:20], .22, .26, .45, -12)
    song(m, "alto", 18, [
        "-:3 Bb4:3 Ab4:3 F4:3", "Ab4:3 Db5:3 F5:4 Eb5:2",
    ] + VISTA, .247, -.19, .44)
    song(m, "cello", 20, ANSWER[20:23], .136, .12, .51)

    # Further along the path. Stagger the sixth between the two winds.
    # The bow that closed the first half takes the second climb.
    song(m, "anglais", 24, [
        "Ab3:4 F3:2 Db4+:5 C4", "Db4:3 Bb3:3 Gb3:3 -:3",
        "-:2 Ab3:2 F3:2 Db4+:4 C4 Db4", "Eb4:5 Db4 Bb3:4 -:2",
        "C4:3 Eb4:3 F4+:4 Ab4:2", "Gb4:5 F4 Db4:3 -:3",
        "Bb3:4 Gb3:2 Eb4+:3 F4:2 Gb4", "Eb4:3 C4:3 Ab3:4 -:2",
    ], .243, .16, .35)
    song(m, "alto", 24, [
        "-:6 Ab4:2 F4 Db5+:3", "Bb4:3 Db5:3 Eb5:4 Db5:2",
        "F5:4 Eb5:2 Db5:4 -:2", "-:2 Bb4:2 Gb4:2 Eb5+:5 Db5",
        "C5:5 - Ab4:3 F4:3", "Ab4:3 Bb4:3 Db5:4 -:2",
        "-:3 Gb4:3 Bb4:5 Db5", "C5:4 Bb4:2 Ab4:3 -:3",
    ], .201, -.3, .48)
    song(m, "cello", 32, [
        "F3:4 Db3:2 Bb3+:4 Ab3:2", "F3:3 Ab3:2 Db4 Eb4:4 F4:2",
        "Gb4:3 F4:3 Db4:4 Bb3:2", "Gb3:5 Bb3 Db4:3 -:3",
        "C4:3 Ab3:3 F4+:5 Eb4", "Db4:3 F4:3 Gb4:3 Bb4:3",
        "Gb4:4 Eb4:2 Db4:4 Bb3:2", "Ab3:3 C4:3 Eb4:4 -:2",
    ], .237, .07, .41)
    song(m, "alto", 32, [
        "-:3 F5:3 Db5:3 C5:3", "Db5:4 Ab4:2 F4:3 -:3",
        "Bb4:6 Db5:3 F5:3", "Gb5:4 F5:2 Eb5:3 Db5:2 -",
    ] + MELODY[12:16], .216, -.26, .5)
    song(m, "anglais", 39, [
        "-:6 Ab3:3 Bb3:2 C4",
        "Db4:6 -:3 F4:2 Eb4", "Db4:4 Ab3:2 F3:4 -:2",
        "Gb3:3 Bb3:3 Db4:3 Eb4:3", "F4:6 -:3 Ab4:3",
        "Gb4:3 F4:2 Db4 Bb3:4 -:2", "Bb3:4 Gb3:2 Eb4+:4 Db4:2",
        "Eb4:4 C4:2 Ab3:4 -:2", "F3:3 Ab3:3 Db4:5 -",
    ], .218, .25, .41)
    song(m, "alto", 40, CANOPY[:1] + [
        "Ab4:5 F4 Db4:3 -:3",
        "-:3 Gb4:2 Bb4 Db5:4 F5:2", "Eb5:3 Db5:3 Bb4:3 -:3",
        "-:2 F4:2 Db4:2 Bb4+:4 Ab4:2", "Gb4:3 Eb4:3 Bb4:4 Db5:2",
        "C5:6 Ab4:4 -:2", "F4:5 Eb4 Db4:4 -:2",
    ], .249, -.17, .43)

    # Concert harp. The first hand brushes up a chord before the second
    # drifts across the 12/8. Little paired plucks echo the flute pickup.
    brush = [(0, 0, 1.), (.14, 1, .78), (.28, 2, .64), (4, 3, .58), (8, 4, .51)]
    pair = [(0, 0, 1.), (2, 2, .62), (3, 3, .75), (6, 1, .65), (9, 4, .52), (10, 3, .45)]
    rise = [(0, 0, 1.), (2, 1, .61), (4, 2, .6), (6, 4, .75), (7, 5, .53), (9, 8, .61)]
    fan = [(0, 0, .98), (3, 1, .78), (3.18, 2, .6), (3.33, 4, .59), (8, 3, .47)]
    for i in range(BARS):
        b = i % len(CHART)
        if b in (7, 15, 23):
            pattern = brush[:3] + [(6, 3, .56), (9, 2, .52), (11, 1, .41)]
        elif b in (3, 11, 16, 19, 22):
            pattern = fan[:4]
        elif 8 <= b < 15:
            pattern = (rise, pair)[(i + i//24) % 2]
        else:
            pattern = (brush, pair, fan, rise)[(b + 2 * (i//24)) % 4]
        roll(m, "harp", i, pattern, .279, -.4, .46, 6.9)
        if i in (1, 3, 7, 11, 17, 23, 26, 29, 31, 34, 39, 43, 46):
            roll(m, "harp", i, [(8.85, 10, .87), (10, 9, .63)], .126, -.32, .54, 4.7)
        if i in (6, 10, 12, 14, 28, 30, 33, 35, 36, 37, 38, 44):
            roll(m, "pizz", i, [(5.96, 0, .94), (9, 1, .59)], .213, .14, .35, 2.8)
    for first, stop in [(0, 4), (5, 16), (18, 23), (24, 31), (32, 40), (41, 47)]:
        strings(m, 0, first, stop, .129, .1)
    for first, stop in [(0, 7), (8, 14), (16, 22), (25, 31), (32, 40), (42, 48)]:
        strings(m, 2, first, stop, .124, -.49)
    for first, stop in [(3, 8), (9, 16), (20, 24), (27, 32), (34, 40), (44, 48)]:
        strings(m, 4, first, stop, .119, .47)
    for first in (12, 36):
        strings(m, 3, first, first + 4, .12, .39, 12)


# The horn takes longer to rise than the flute. Cello answers with the
# interval upside down, then the two move together above the low strings.
DEPART = [
    "Ab3:3 F3:3 Db4+:6", "C4:2 Db4 Bb3:4 Ab3:2 Gb3:2 -",
    "F3:3 Db3:3 Bb3+:4 C4:2", "Db4:3 Eb4:3 Bb3:4 -:2",
]
LIFT = [
    "F3:2 Bb3 Db4+:6 C4:2 Bb3", "Ab3:3 Db4:3 F4:5 Eb4",
    "Db4:4 Bb3:2 Gb4+:4 F4:2", "Eb4:5 Db4 Bb3:3 -:3",
    "-:2 C4 Ab3:3 F4+:5 Eb4", "Db4:3 F4:3 Gb4:4 F4:2",
    "Eb4:6 Gb4:3 Bb3:3", "C4:4 Eb4:2 Ab3:4 -:2",
]
COMPANION = [
    "-:3 Db4:3 Bb3:4 F3:2", "F3:3 Ab3:3 Db4:3 C4:2 Db4",
    "Bb3:6 -:3 Db4:3", "Gb4:3 F4:3 Eb4:5 Db4",
    "C4:6 Ab3:4 C4:2", "Bb3:3 Db4:3 Bb3:5 -",
    "Gb3:3 Bb3:3 Db4:3 Eb4:3", "Eb4:3 C4:3 Gb3:3 -:3",
]
HOME = [
    "-:3 F4:2 Db4 Bb4+:4 Ab4:2", "Gb4:3 Eb4:3 Db4:3 Bb3:3",
    "C4:4 Bb3:2 Eb4:3 C4:3", "Db4:8 -:4",
]


def flight(m):
    song(m, "cor", 0, DEPART, .306, -.18, .47)
    song(m, "cello", 0, [
        "-:6 F4:3 Ab3:3", "Gb3:6 Bb3:3 Db4:3",
        "F4:3 Ab3:3 F3:4 -:2", "-:3 Gb3:3 Bb3:3 Db4:3",
        "Eb4:3 C4:3 Ab4+:5 G4", "F4:3 Db4:3 Bb3:4 Db4:2",
        "Gb4:4 F4:2 Eb4:3 Bb3:3", "C4:5 Eb4 Ab3:4 -:2",
    ], .22, .18, .38)
    song(m, "cor", 4, [
        "C4:6 -:3 Eb4:3", "Db4:3 Bb3:3 Gb3:3 -:3",
        "Gb3:4 Bb3:2 Db4:6", "Eb4:4 C4:2 Gb3:4 -:2",
    ], .186, -.29, .5)
    song(m, "cor", 8, LIFT, .31, -.16, .49)
    song(m, "cor", 8, COMPANION, .146, -.47, .56, -12)
    song(m, "cello", 9, COMPANION[1:], .169, .28, .46)
    # Violin desk answers high above the horns just as the harmony
    # darkens at the C flat. Two bars of Paper Suns act as a hinge.
    song(m, "bows", 12, [
        "Ab4:3 C5:3 Eb5:3 F5:3", "Gb5:5 F5 Db5:4 Bb4:2",
        "Gb4:3 Bb4:3 Eb5+:6", "C5:3 Bb4:3 Ab4:4 -:2",
    ] + MELODY[16:18], .305, .38, .62)
    song(m, "cello", 16, ANSWER[16:20] + HOME, .237, .14, .43)
    song(m, "cor", 18, [
        "-:3 Gb3:3 Bb3:3 Db4:3", "F4:6 Eb4:3 Db4:3",
        "Bb3:3 Db4:3 F4:4 Db4:2", "Eb4:5 Db4 Bb3:3 -:3",
        "Ab3:3 C4:3 Gb3:3 Ab3:3", "F3:4 Ab3:2 Bb3:3 Ab3:3",
    ], .221, -.22, .48)

    # In the cabin. Bring the near solo bow forward. For a moment the
    # other person has the garden tune from the far side of the room.
    song(m, "cello", 24, DEPART + [
        "C4:4 Ab3:2 F4+:4 G4:2", "Ab4:5 F4 Db4:3 Bb3:3",
        "-:3 Gb3:2 Bb3 Eb4:4 Db4:2", "C4:3 Eb4:3 Ab3:5 -",
    ], .26, .12, .34)
    song(m, "alto", 25, [
        "-:3 Bb4:3 Db5:6", "F5:4 Eb5:2 Db5:3 Bb4:3", "Ab4:4 Bb4:2 Eb5:3 -:3",
    ] + CANOPY[4:], .172, -.38, .56)
    # The roles reverse on the upper arc. The first four intervals now
    # travel up an octave between string desks. Let the winds catch up.
    song(m, "bows", 32, LIFT[:4], .354, .36, .58, 12)
    song(m, "bows", 36, [
        "Ab4:3 C5:2 F5 Ab5+:5 G5", "F5:4 Db5:2 Bb4:3 Db5:3",
        "Eb5:3 Gb5+:5 Eb5 Db5:3", "C5:5 Bb4 Ab4:5 -",
    ], .354, .36, .58)
    song(m, "cor", 32, COMPANION[:4] + [
        "Ab3:4 C4:2 F4:6", "Db4:3 Bb3:3 Gb4+:5 F4",
        "Eb4:6 Gb4:3 Db4:3", "Eb4:3 C4:3 Ab3:4 -:2",
    ], .281, -.15, .48)
    song(m, "cor", 34, [
        "Gb3:6 F3:3 Db3:3", "Eb3:3 Gb3:3 Bb3:6",
        "C4:6 Ab3:4 F3:2", "Gb3:3 Bb3:3 Db4:6",
        "Bb3:4 Gb3:2 Eb3:4 Gb3:2", "Ab3:4 Gb3:2 Eb3:3 -:3",
    ], .17, -.46, .57)
    song(m, "cello", 36, [
        "-:3 Ab3:3 C4:3 Eb4:3", "F4:6 Db4:3 Bb3:3",
        "Gb3:6 Bb3:3 Db4:3", "C4:3 Eb4:3 Gb4:3 Eb4:3",
    ], .206, .2, .46)
    song(m, "cello", 40, MELODY[16:20], .206, .2, .46, -12)
    song(m, "cor", 40, DEPART[:1] + [
        "Ab3:6 F3:4 -:2", "Gb3:3 Bb3:3 Eb4+:4 Db4:2", "Bb3:4 Ab3:2 F3:3 -:3",
    ] + HOME, .267, -.17, .44)
    song(m, "alto", 44, VISTA, .152, .38, .58)

    # Broad moving bass in half-bars. The same bow lifts early on the
    # climb so an independent second desk can cross in groups of four.
    for i in range(BARS):
        b = i % len(CHART)
        high = 8 <= b <= 14
        m.play("bows", i, -.94, CHART[b][0], 11.94, .247, .08, .37)
        if high or b in (0, 2, 4, 6, 18, 20, 22):
            roll(m, "pizz", i, [(0, 0, 1.), (6, 1, .6)], .218, .16, .33, 3.97)
        if high:
            turn = [(0, 1, .96), (4, 2, .79), (8, 3, .76)]
            if (i + i//24) % 2:
                turn = [(0, 2, .97), (4, 3, .8), (8, 1, .73)]
            roll(m, "tenuto", i, turn, .163, -.31, .43, 3.61)
        elif b not in (7, 15, 16, 17, 21, 23):
            roll(m, "tenuto", i, [(0, 1, .97), (6, 2, .72)], .151, -.32, .43, 5.62)
        # Soft hammers on either side of a rest. Withhold the piano
        # under the summit so the brass has the middle to itself.
        if b in (1, 5, 9, 11, 16, 19, 21, 23):
            figure = [(2.95, 2, .81), (3.06, 4, .97), (9, 5, .71)]
        elif i in (0, 3, 7, 8, 17, 22, 24, 26, 27, 28, 30, 31, 39, 42, 46):
            figure = [(0, 1, 1.), (.11, 3, .78), (6, 9, .56), (8, 8, .48)]
        else:
            continue
        roll(m, "felt", i, figure, .208, .41, .46, 6.83)
    for first, stop in [(0, 8), (9, 16), (17, 24), (26, 32), (33, 40), (41, 48)]:
        strings(m, 4, first, stop, .154, .54)
    for first, stop in [(1, 4), (5, 16), (18, 24), (28, 32), (33, 41), (43, 48)]:
        strings(m, 2, first, stop, .143, -.53)
    for first, stop in [(4, 8), (10, 16), (20, 23), (32, 40), (43, 47)]:
        strings(m, 3, first, stop, .139, -.41, 12)
    # Dark felt timpani rolls, each spilling over the next downbeat.
    for i, length, level in [(8, 4, .106), (12, 6, .122), (16, 6, .1), (32, 7, .108),
                             (36, 5, .139), (38, 3, .114), (40, 6, .12)]:
        m.play("kettle", i, -length, CHART[i % 24][0], length, level, -.1, .59)


SCORES = {"leaves_in_orbit": garden, "a_shared_horizon": flight}
