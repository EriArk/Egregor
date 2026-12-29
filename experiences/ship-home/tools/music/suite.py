# SPDX-License-Identifier: GPL-3.0-or-later
"""Paper Suns · four simultaneous scores. All note lengths are quavers in 12/8.

The tune rises a fourth, reaches a tone farther, then folds back in thirds.
A second voice moves against it. Silence, voicing and pulse differ by setting
but every version visits the same chords on the same barlines.
"""
from orchestra import midi

PULSE = .75   # 80 dotted quarters / minute
QUAVER = PULSE / 3
BAR = 12
CHART = [list(map(midi, chord.split())) for chord in (
    # Low notes, inner lines, descant. The fourth bar leans over the bass.
    "Db2 Ab2 F3 Ab3 Db4 Eb4",
    "Gb2 Db3 Gb3 Bb3 Db4 Eb4",
    "Bb1 F2 Ab3 Bb3 Db4 F4",
    "Ab1 Eb2 Gb3 Bb3 Db4 Eb4",
    "F2 C3 F3 Ab3 C4 Eb4",
    "Gb2 Db3 F3 Ab3 Bb3 Db4",
    "Eb2 Bb2 Gb3 Bb3 Db4 F4",
    "Ab1 Eb2 Gb3 Bb3 C4 Eb4",
    # Rising second statement. Borrow a C-flat major seventh at the summit.
    "Bb1 F2 F3 Ab3 C4 Db4",
    "Ab1 Db3 F3 Ab3 Db4 Eb4",
    "Gb2 Db3 F3 Bb3 Db4 Gb4",
    "Eb2 Bb2 Gb3 Bb3 Db4 F4",
    "F2 C3 F3 Ab3 C4 Eb4",
    "Gb2 Db3 Gb3 Bb3 Db4 F4",
    "Cb2 Gb2 Gb3 Bb3 Db4 Eb4",
    "Ab1 Eb2 Gb3 Ab3 C4 Eb4",
    # Return with a pedal under the answer. Sixth and ninth in the last light.
    "Db2 Ab2 F3 Ab3 Db4 Eb4",
    "F2 Ab2 F3 Ab3 Db4 F4",
    "Eb2 Bb2 Gb3 Ab3 Db4 F4",
    "Ab1 Eb2 F3 Bb3 Db4 F4",
    "Gb2 Db3 F3 Bb3 Db4 F4",
    "Eb2 Bb2 Gb3 Bb3 Db4 Eb4",
    "Ab1 Eb2 Gb3 Bb3 C4 Eb4",
    "Db2 Ab2 F3 Bb3 Db4 Eb4",
)]
MELODY = [
    "-:3 Ab4:2 Db5 Eb5:3 F5:2 Eb5", "Db5:4 Bb4:2 Ab4:3 -:3",
    "F4:2 Ab4 Bb4:4 Db5:2 F5:2 Eb5", "Db5:3 Bb4:3 Ab4:4 -:2",
    "-:2 C5 Ab4:4 Eb4:2 F4:3", "Gb4:4 Ab4:2 Bb4:2 Db5:4",
    "F5:2 Eb5 Db5:3 Bb4:3 Gb4:2 Ab4", "Bb4:3 C5:3 Ab4:5 -",
    "F4:2 Bb4 C5:3 Db5:3 F5:2 Eb5", "Db5:5 Ab4 Eb5:3 -:3",
    "Gb4:2 Bb4 Db5:2 F5 Gb5:3 F5:2 Db5", "Eb5:4 Db5:2 Bb4:3 -:3",
    "C5:3 Eb5:2 F5 Ab5:4 G5:2", "F5:3 Db5:3 Bb4:2 Db5:2 Eb5:2",
    "Gb5:4 Eb5:2 Db5:3 Bb4:3", "C5:3 Bb4:2 Gb4 Ab4:4 -:2",
    "-:3 Ab4:2 Db5 Eb5:3 F5:2 Eb5", "Db5:3 Ab4:2 F4 Ab4:4 -:2",
    "Gb4:2 Bb4 Db5:4 Ab4:2 Bb4:3", "F4:2 Ab4 Db5:3 Bb4:4 -:2",
    "Db5:3 F5:3 Gb5:2 F5:2 Db5:2", "Bb4:4 Gb4:2 Eb4:3 -:3",
    "Ab4:2 Bb4 C5:4 Eb5:2 Ab4:3", "Db5:7 -:5",
]
ANSWER = [
    "F4:6 Eb4:3 Db4:3", "Bb3:6 -:3 Db4:3",
    "F4:7 Eb4:2 Db4:3", "Bb3:4 Ab3:4 -:4",
    "Ab3:3 C4:3 F4:4 Eb4:2", "Db4:7 Ab3:2 Bb3:3",
    "Gb3:3 Bb3:3 Db4:6", "Eb4:6 C4:3 -:3",
    "Db4:5 F4 Ab4:3 F4:3", "Eb4:6 Db4:3 Ab3:3",
    "Bb3:5 Db4 F4:6", "Gb4:3 F4:3 Eb4:3 Db4:3",
    "C4:3 Ab3:3 C4:3 F4:3", "Gb4:5 F4 Eb4:3 Db4:3",
    "Eb4:6 Gb4:3 Eb4:3", "C4:3 Eb4:3 Gb4:2 Eb4:2 -:2",
    "F4:6 Eb4:3 Db4:3", "Ab3:3 Db4:3 F4:4 -:2",
    "Bb3:5 Gb3 Ab3:3 Db4:3", "F4:4 Eb4:2 Db4:3 -:3",
    "Bb3:3 Db4:3 F4:6", "Gb4:3 Eb4:3 Db4:3 Bb3:3",
    "C4:6 Eb4:3 C4:3", "F4:6 Eb4:3 Db4:3",
]
SHAPE = [
    .71, .76, .81, .66, .71, .81, .89, .73,
    .87, .84, .93, .79, .93, .96, 1., .76,
    .61, .67, .72, .7, .78, .65, .59, .48,
]
TITLES = {
    "paper_suns": "Paper Suns",
    "golden_wake": "Golden Wake",
    "glass_orchard": "Glass Orchard",
    "quay_lights": "Quay Lights",
}
LENGTH = len(CHART) * QUAVER * BAR + 4.5


def line(mix, part, kind, bars, volume, pan, up=0, room=.32, echo=0., gate=.89):
    """A colon extends a note. A dash leaves a breath."""
    for bar in bars:
        beat = 0
        for token in part[bar].split():
            key, _, count = token.partition(":")
            count = int(count or 1)
            if key != "-":
                accent = 1. if beat in (0, 6) else .93 if beat in (3, 9) else .82
                mix.add(kind, bar * BAR + beat, midi(key) + up, count * gate,
                        volume * SHAPE[bar] * accent, pan, room, echo)
            beat += count
        assert beat == BAR, part[bar]


def desk(mix, kind, voice, start, end, volume, pan, up=0, room=.48):
    """Tie common tones across the bar. Re-bow after three bars."""
    i = start
    while i < end:
        pitch = CHART[i][voice]
        j = i + 1
        while j < min(end, i+3) and CHART[j][voice] == pitch:
            j += 1
        mix.add(kind, i * BAR - .85, pitch + up, (j-i) * BAR - .24,
                volume * SHAPE[i], pan, room)
        i = j


def hand(mix, bar, kind, pattern, volume, pan, ring, room=.29, echo=0.):
    """(quaver, voice, pressure) with a little width across the strings."""
    for at, voice, weight in pattern:
        pitch = CHART[bar][voice % 6] + (voice // 6) * 12
        mix.add(kind, bar * BAR + at, pitch, ring, volume * weight * SHAPE[bar],
                pan + .024 * (voice - 3), room, echo)


def cabin(mix):
    # Leave the soundboard in the foreground. The cello waits for the right
    # hand to lift. Only on the second rise do the upper strings answer.
    line(mix, MELODY, "felt", [0, 1, 2, 3, 6, 7], .51, .09, room=.38, gate=1.54)
    line(mix, ANSWER, "cello", [4, 5, 6, 7], .24, -.19, -12)
    line(mix, MELODY, "felt", range(8, 16), .48, .1, room=.4, gate=1.49)
    line(mix, ANSWER, "felt", [9, 11, 12, 13, 15], .24, -.17, room=.31, gate=1.34)
    line(mix, MELODY, "cello", [16, 17, 18, 19], .26, -.16, -12, .4)
    line(mix, MELODY, "felt", [20, 21, 22, 23], .46, .12, room=.4, gate=1.64)
    for i in range(24):
        if i in [3, 7, 15, 19, 21]:
            pattern = [(0, 0, .74), (2, 2, .49), (3, 4, .41)]
        elif i in [16, 18]:
            pattern = [(0, 1, .87), (4, 3, .61), (8, 5, .42)]
        elif i == 23:
            pattern = [(0, 0, 1.), (.14, 1, .69), (.32, 2, .73), (.51, 4, .64), (4, 5, .58), (6, 9, .42)]
        elif i % 2:
            pattern = [(0, 0, .93), (2.1, 1, .56), (3, 3, .65), (6, 2, .53), (8.2, 4, .51)]
        else:
            pattern = [(0, 0, 1.), (1, 1, .62), (2.12, 2, .59), (5, 3, .52), (9, 4, .47)]
        hand(mix, i, "felt", pattern, .4, -.1, 9.3 if i != 23 else 15, .35)
    desk(mix, "halo", 4, 0, 6, .127, .38)
    desk(mix, "bows", 2, 2, 5, .133, -.4)
    for voice, pan in [(1, .21), (3, -.41), (5, .42)]:
        desk(mix, "bows", voice, 6 + voice, 16, .154, pan)
    desk(mix, "halo", 2, 8, 17, .114, -.36)
    desk(mix, "bows", 3, 17, 24, .14, .36)
    desk(mix, "halo", 1, 20, 24, .145, -.24)
    for bar, at, pitch in [(1, 9, "Ab5"), (4, 6, "Eb5"), (5, 3, "Ab5"), (10, 9, "Db6"),
                           (14, 2, "Gb5"), (17, 8, "Db5"), (19, 6, "Ab5"), (23, 4, "Ab5")]:
        mix.add("glass", bar * BAR + at, midi(pitch), 6, .093, .42, .66, .26)


def flight(mix):
    # A 3+3+2+2+2 motor below the four broad beats. The second phrase lifts
    # into divided violins and a doubled horn. The motor coasts out at bar 21.
    line(mix, MELODY, "horn", range(4), .328, -.12, -12, .41, gate=.96)
    line(mix, ANSWER, "cello", range(4, 8), .268, .16, 0, .43)
    line(mix, MELODY, "horn", range(8, 16), .359, -.18, -12, .46, gate=.98)
    line(mix, MELODY, "horn", range(12, 16), .181, .32, -24, .43)
    line(mix, ANSWER, "bows", range(8, 16), .264, .41, 0, .39)
    line(mix, MELODY, "glass", [16, 17], .209, .32, 0, .45, .23)
    line(mix, ANSWER, "horn", range(18, 24), .296, -.13, -12, .44)
    for v, pos, level in [(0, .07, .32), (2, -.43, .207), (3, .44, .192), (5, -.31, .184)]:
        desk(mix, "bows", v, 0, 16, level, pos)
        desk(mix, "bows", v, 17, 24, level * .87, -pos)
    desk(mix, "halo", 1, 0, 24, .2, .19)
    desk(mix, "vowel", 4, 7, 16, .17, -.23)
    desk(mix, "bows", 2, 9, 16, .12, .59, 12)
    desk(mix, "halo", 3, 15, 24, .142, -.48, 12)
    rising = [(0, 1, .94), (1, 2, .54), (2, 3, .61), (3, 4, .91), (4, 3, .6),
              (5, 2, .55), (6, 3, .88), (7, 4, .59), (8, 5, .82), (9, 3, .52), (10, 4, .84), (11, 2, .51)]
    falling = [(0, 2, .88), (2, 3, .67), (3, 5, .94), (5, 4, .65),
               (6, 3, .94), (7, 2, .52), (8, 1, .75), (10, 2, .71)]
    for i in range(24):
        at = i * BAR
        if i in [3, 7, 15, 21, 22, 23]:
            pattern = [(0, 1, 1.), (3, 3, .7), (6, 4, .66)]
        elif i in [0, 1, 16, 17]:
            pattern = rising[::2]
        else:
            pattern = falling if i % 2 else rising
        hand(mix, i, "pulse", pattern, .298, -.21, 1.72, .19, .29)
        if i not in (15, 16, 17, 22, 23):
            bass = [(0, 0, 1.), (3, 1, .64), (6, 0, .82), (8, 1, .49), (10, 1, .62)]
            hand(mix, i, "pizz", bass if i >= 4 else bass[::2], .378, .08, 2.35, .21)
        if 4 <= i <= 14 or 17 <= i <= 20:
            hand(mix, i, "harp", [(2, 4, .69), (5, 5, .6), (8, 9, .89), (10, 8, .63)],
                 .157, .39, 3.23, .42, .33)
        if 2 <= i < 16 or 18 <= i < 22:
            for offset, weight in [(0, 1), (5, .32), (6, .68), (10, .41)]:
                if i in (7, 15, 21) and offset:
                    continue
                mix.add("drum", at + offset, 35 + (4 if offset == 10 else 0), 2,
                        .426 * SHAPE[i] * weight, .02, .23)
        if 7 < i < 15:
            for offset in [2, 4, 5, 8, 9, 11]:
                mix.add("brush", at + offset, 0, 1, .039 if offset in (2, 8) else .023, .46, .25)
    for i in (4, 8, 12, 14, 20):
        mix.add("air", i * BAR - 6, 0, 6, .041, -.36, .63)
    for i in [0, 4, 8, 10, 12, 14, 20, 23]:
        mix.add("glass", i * BAR, CHART[i][4] + 12, 7, .165, .57, .65, .34)


def field(mix):
    # Long, slow vowels among single struck harmonics. Let the upper line
    # disappear altogether twice so the island's own sounds come through.
    for voice, pos, level in [(0, .08, .24), (2, -.39, .19), (4, .48, .15)]:
        desk(mix, "halo", voice, 0, 24, level, pos, room=.66)
    desk(mix, "vowel", 3, 0, 7, .185, -.45, room=.68)
    desk(mix, "vowel", 5, 3, 7, .137, .37, room=.68)
    desk(mix, "bows", 1, 5, 17, .169, -.26)
    desk(mix, "vowel", 3, 8, 16, .237, .33, room=.63)
    desk(mix, "vowel", 4, 10, 15, .159, -.42, room=.68)
    desk(mix, "vowel", 2, 17, 24, .218, .41, room=.63)
    line(mix, MELODY, "glass", [0, 1, 5, 6], .251, -.3, room=.54, echo=.34)
    line(mix, ANSWER, "flute", [2, 3, 4], .166, .13, 12, .55, .17)
    line(mix, MELODY, "flute", [8, 9, 10, 11, 13, 14], .199, .21, 0, .61, .163)
    line(mix, ANSWER, "glass", [8, 10, 12, 13, 14, 15], .199, -.32, 0, .58, .41)
    line(mix, MELODY, "glass", [16, 17, 22, 23], .232, .27, 0, .56, .36)
    line(mix, ANSWER, "flute", [18, 19, 20], .166, -.14, 12, .54, .27)
    for i in range(24):
        if i in (3, 7, 15, 21):
            continue
        pattern = [(0, 1, 1), (3.2, 3, .55), (7, 4, .64), (8, 5, .37)]
        if i % 2:
            pattern = [(0, 0, .86), (4, 2, .61), (9, 3, .46)]
        hand(mix, i, "harp", pattern, .23, -.08, 8, .49, .39)
    for i in [1, 4, 8, 12, 14, 16, 19, 22]:
        mix.add("air", i * BAR - 9, 0, 9, .016, .39, .84)
        mix.add("halo", i * BAR - 5, CHART[i][4] + 12, 6, .066, -.52, .68)
    for bar, beat in [(0, 0), (3, 9), (7, 10), (11, 6), (14, 6), (20, 0), (23, 2)]:
        mix.add("glass", bar * BAR + beat, CHART[bar][5] + 12, 7, .083, .51, .7, .49)


def harbour(mix):
    # A reed and a small harp trade the tune. A wooden bar on the off beat
    # turns the five accents of the flight into two loping groups of six.
    line(mix, MELODY, "reed", range(4), .321, .12, -12, .33)
    line(mix, MELODY, "harp", range(4, 8), .44, -.28, 0, .39, .18, 1.89)
    line(mix, ANSWER, "reed", range(4, 8), .242, .19)
    line(mix, MELODY, "reed", range(8, 16), .328, .18, -12, .31)
    line(mix, ANSWER, "flute", [9, 11, 13, 14], .127, -.26, 12, .46)
    line(mix, MELODY, "harp", [16, 17, 18, 19], .39, .21, 0, .37, .13, 1.81)
    line(mix, MELODY, "reed", [20, 21, 22, 23], .293, -.11, -12, .41)
    for voice, pos, level in [(2, -.39, .178), (4, .37, .137)]:
        desk(mix, "bows", voice, 0, 8, level, pos)
        desk(mix, "bows", voice, 9, 15, level * 1.11, pos)
        desk(mix, "bows", voice, 18, 24, level, -pos)
    desk(mix, "halo", 1, 6, 16, .156, .16)
    desk(mix, "halo", 3, 15, 24, .127, -.34)
    for i in range(24):
        last = i in (3, 7, 15, 19, 22, 23)
        bass = [(0, 0, 1.), (5, 1, .61), (6, 0, .74), (9, 1, .57)]
        harp = [(0, 1, .84), (2.06, 3, .55), (3, 4, .76), (5.11, 5, .42),
                (6, 2, .67), (8.02, 3, .53), (9, 5, .67), (11.09, 4, .42)]
        if i % 2:
            harp = [(0, 2, .74), (1, 3, .49), (3, 5, .64), (6, 1, .73), (8, 4, .52), (10, 3, .49)]
        hand(mix, i, "pizz", bass[:2] if last else bass, .376, .04, 4.3, .27)
        hand(mix, i, "harp", harp[:3] if last else harp, .283, -.21, 4.1, .32, .11)
        if not last and i != 16:
            hand(mix, i, "wood", [(3, 3, 1.), (5, 4, .52), (9, 2, .91)], .167, .39, 2., .36)
            for beat in [2.05, 5.09, 8.04, 11.1]:
                mix.add("brush", i * BAR + beat, 0, 1, .019, -.4, .29)
    hand(mix, 23, "harp", [(0, 0, 1.), (1, 1, .73), (2, 2, .47), (3, 4, .7), (5, 8, .47)],
         .33, .14, 12, .48)


SCORES = {"paper_suns": cabin, "golden_wake": flight, "glass_orchard": field, "quay_lights": harbour}
