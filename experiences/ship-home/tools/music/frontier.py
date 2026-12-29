# SPDX-License-Identifier: GPL-3.0-or-later
"""Two circular scores for Paper Suns. Durations and offsets in quavers.

Each recording plays the chart twice. The opening of either half, or any
bar within it, can receive the music from another location.
"""
from orchestra import midi
from suite import ANSWER, BAR, CHART, MELODY

TITLES = {"cedar_and_thread": "Cedar and Thread", "windows_in_motion": "Windows in Motion"}
BARS = 2 * len(CHART)


def song(m, voice, start, bars, level, pan, wet, up=0, gate=.95):
    """A dash takes a breath, a colon holds, + leans into a note, . releases it."""
    last = None
    for bar, phrase in enumerate(bars, start):
        at = 0
        for token in phrase.split():
            name, _, duration = token.partition(":")
            beats = int(duration or 1)
            if name == "-":
                last = None
            else:
                pitch = midi(name.rstrip("+.")) + up
                accent = 1. if at in (0, 6) else .93 if at in (3, 9) else .85
                if name.endswith("+"):
                    accent = 1.1
                short = name.endswith(".")
                m.play(voice, bar, at, pitch, beats * (.63 if short else gate),
                       level * accent, pan, wet, last)
                last = None if short else pitch
            at += beats
        assert at == BAR, (bar, at, phrase)


def roll(m, voice, bar, pattern, level, pan, wet, gate):
    """Touch individual chord members. Each six steps adds an octave."""
    chord = CHART[bar % len(CHART)]
    for at, key, weight in pattern:
        pitch = chord[key % 6] + (key // 6) * 12
        # The sixth string of the guitar is tuned down to D flat.
        if voice == "nylon" and pitch < midi("Db2"):
            pitch += 12
        m.play(voice, bar, at, pitch, gate, level * weight, pan + .019 * (key - 3), wet)


def strings(m, key, start, stop, level, pan, up=0):
    """Let a desk carry its note through a chord change before re-bowing."""
    chart = CHART * 2
    i = start
    while i < stop:
        j = i + 1
        while j < min(i + 3, stop) and chart[j][key] == chart[i][key]:
            j += 1
        m.play("bows", i, -1.12, chart[i][key] + up, (j-i)*BAR - .45, level, pan, .57)
        i = j


# Cedar and Thread. A descending second, another second, then a fourth.
# The viola works back up through the spaces left by the fretting hand.
THREAD = [
    "-:2 F4+:3 Eb4 Db4:3 Ab3:2 Bb3", "Db4:5 Eb4 F4.:2 Eb4:2 -:2",
    "Db4:2 F4 Ab4+:4 F4:2 Db4:3", "Bb3:3 Ab3:2 Gb3 Ab3:4 -:2",
    "-:3 Ab3 C4:2 Eb4:4 C4:2", "Db4:3 Bb3:4 Ab3 Gb3:3 -",
    "- Bb3:2 Db4:3 F4+:2 Eb4 Db4:3", "C4:4 Bb3:2 Ab3:3 -:3",
]
JOIN = [
    "Db4:3 F4:2 Ab4 F4:3 Eb4:2 Db4", "Eb4:6 -:2 Db4 Eb4:2 F4",
    "Gb4+:4 F4:2 Db4:2 Bb3:3 -", "-:2 Bb3 Db4:4 Eb4 F4:2 Gb4:2",
    "Ab4+:5 G4 F4:4 C4:2", "Db4:3 Bb3:2 Db4 Eb4:3 F4.:2 -",
    "Gb4+:5 Eb4 Db4:4 Bb3:2", "C4:2 Eb4 Gb4:2 Eb4 Ab3:4 -:2",
]
HEM = [
    "F4:4 Ab4:2 F4:3 Db4:2 Bb3", "Gb3:3 Bb3:3 Eb4:4 -:2",
    "C4:2 Db4 Eb4:3 Bb3:3 C4:2 Eb4", "Db4:7 -:3 Ab3 Bb3",
]


def cedar(m):
    # First pass. A small room, the guitar very close, no percussion.
    song(m, "nylon", 0, THREAD, .49, -.13, .32, gate=1.15)
    song(m, "viola", 2, [
        "Bb3:5 Ab3 F3:3 -:3", "Gb3:3 Bb3:2 Db4 Eb4:5 -",
        "F4:4 Eb4:2 C4:3 Ab3:3", "Bb3:6 -:3 Db4:3",
        "Eb4:3 Bb3:3 Gb3:4 -:2", "Ab3:5 Gb3 Eb3:4 -:2",
    ], .186, .27, .43)
    song(m, "viola", 8, JOIN, .235, .23, .41)
    song(m, "nylon", 8, [
        "-:6 C4:4 Db4:2", "Ab3:3 Db4:2 F4 Ab4:4 F4:2",
        "Db4:4 -:2 F4:3 Db4:3", "Bb3:3 Gb3:4 -:2 Db4:3",
        "C4:5 Ab3 F3:3 Ab3:3", "Bb3:5 - F4:2 Db4:4",
        "Eb4:3 Gb4:3 Bb4:4 Gb4:2", "Eb4.:2 - C4:2 Bb3 C4:4 -:2",
    ], .34, -.18, .32, gate=1.16)
    # Now the actual fourth of Paper Suns, an octave down under the fingers.
    song(m, "nylon", 16, MELODY[16:20], .46, -.09, .31, -12, 1.16)
    song(m, "nylon", 20, HEM, .46, -.09, .31, gate=1.16)
    song(m, "viola", 18, ANSWER[18:23], .169, .25, .49)

    # Second pass. Upper-string harmonics on the return, then the viola
    # stretches the head of the tune against two-against-three guitar.
    song(m, "viola", 24, [
        "F4+:5 Eb4 Db4:4 Ab3:2", "Bb3:4 Db4:2 Eb4:3 Db4:2 -",
        "-:2 F4 Ab4:3 Bb4+:3 Ab4 F4:2", "Eb4:4 Db4:2 Bb3:3 -:3",
        "C4:2 Eb4 F4:4 C4 Ab3:3 -", "- Bb3:2 Db4:2 Eb4 F4+:4 Db4:2",
        "Bb3:3 Gb3:2 Bb3 Db4:5 -", "C4:4 Eb4:2 Gb4:3 Eb4:2 -",
    ], .23, .21, .41)
    song(m, "harmonic", 24, [
        "-:5 Ab4 Db5:4 Eb5:2", "F5:4 Eb5:2 Db5:4 -:2",
        "Bb4:5 - F5:3 Db5:3", "Eb5:6 -:6",
    ], .28, -.28, .5, gate=1.3)
    song(m, "nylon", 28, ANSWER[4:8], .37, -.13, .31, gate=1.22)
    song(m, "nylon", 32, [
        "-:2 F4 Bb4+:3 Ab4:2 F4 Db4:3", "F4:3 Eb4:2 Db4 Ab3:4 -:2",
        "Bb3:2 Db4 F4:3 Gb4+:3 Bb4:2 Ab4", "Gb4:4 F4:2 Eb4:3 Bb3:3",
        "C4:2 F4 Ab4:2 C5 Ab4:3 G4:2 F4", "Db4:3 F4:2 Gb4 Bb4+:4 Ab4:2",
        "Gb4:2 Eb4 Db4:3 Bb3:4 -:2", "-:2 C4 Eb4:3 Gb4:2 Eb4 C4:3",
    ], .45, -.1, .34, gate=1.13)
    song(m, "viola", 32, [
        "Db4:5 C4 Bb3:3 -:3", "Ab3:4 Db4:2 F4:3 Eb4:3",
        "Db4:4 Bb3:2 Gb3:4 -:2", "Bb3:2 Db4 Eb4:3 Gb4:3 F4:3",
        "Eb4:4 C4:2 Ab3:3 C4:3", "F4:3 Eb4:3 Db4:3 Bb3:3",
        "Eb4+:6 Gb4:3 Eb4:3", "C4:6 Ab3:4 -:2",
    ], .198, .24, .46)
    song(m, "viola", 40, MELODY[16:20], .216, .26, .45, -12)
    song(m, "nylon", 40, ANSWER[16:20] + [
        "Bb3:2 Db4 F4:4 Eb4 Db4:3 Bb3", "Gb3:3 Bb3:3 Eb4:4 -:2",
        "C4:2 Bb3 Ab3:3 Gb3:2 Ab3 Bb3:2 C4", "Db4:6 Eb4:2 F4:3 -",
    ], .402, -.11, .32, gate=1.2)
    song(m, "harmonic", 44, [
        "Db5:6 -:3 F5:3", "Eb5:5 Db5 Bb4:5 -",
        "-:3 C5:4 Eb5:3 -:2", "Ab4:6 -:6",
    ], .237, .3, .46, gate=1.3)

    pinch = [(0, 0, 1), (.16, 2, .56), (3.06, 3, .46), (5, 2, .39), (6, 1, .68), (9, 2, .51)]
    turn = [(0, 0, .96), (2, 2, .55), (4, 3, .44), (6, 1, .77), (8, 3, .5), (10, 2, .44)]
    thumb = [(0, 0, 1), (1.07, 1, .62), (3, 2, .56), (6, 0, .81), (7.1, 2, .51), (10, 3, .36)]
    lift = [(0, 0, .96), (1, 1, .59), (2.08, 2, .54), (3, 3, .7),
            (5.12, 2, .41), (6, 1, .76), (8, 2, .43), (9, 3, .53), (11, 2, .35)]
    for i in range(BARS):
        b = i % 24
        if b == 23:
            pattern = [(0, 0, 1.), (.18, 1, .75), (.31, 2, .69), (3, 3, .52), (6, 1, .54)]
        # Leave the unison to the melody finger. The thumb takes the
        # lower course or waits when the tune moves into its register.
        elif i in (21, 35, 45):
            pattern = [(0, 0, 1), (2, 1, .59), (3, 2, .47), (6, 1, .61)]
        elif i == 12:
            pattern = lift[:7] + [(9, 1, .58), (11, 2, .38)]
        elif b in (3, 7, 11, 15, 19):
            pattern = [(0, 0, 1), (2, 2, .53), (3, 3, .5), (6, 1, .53)]
        elif 8 <= b <= 14:
            pattern = lift if b % 2 == (i // 24) else thumb
        elif i in (17, 24, 25, 26, 28, 29, 30):
            pattern = turn
        elif i in (16, 40, 42):
            pattern = [(0, 0, 1.), (.18, 2, .71), (.29, 3, .69), (7, 1, .48)]
        else:
            pattern = pinch if b % 2 else thumb
        roll(m, "nylon", i, pattern, .357, -.19, .29, 5.9)
    # Change of position up the neck, just before the new hand placement.
    for bar in (2, 6, 10, 14, 16, 24, 32, 35, 37, 40, 44):
        m.play("shift", bar, -.61, 0, .46, .024, -.25, .27)


# Windows in Motion. A broad, breathing tune over a short-short-long
# carriage figure. Start with the fifth of the chord. Climb a sixth in
# two strides, hold it over the turn, and let the other desk descend.
WINDOW = [
    "- Ab3:2 Db4:2 Eb4 F4+:5 Eb4", "Db4:3 Bb3:2 Gb3 Ab3:4 -:2",
    "-:2 F3 Bb3:2 Db4 F4+:4 Ab4:2", "Gb4:3 Eb4:2 Db4 Bb3:4 -:2",
    "Ab3:3 C4:2 Eb4 F4:3 C4:3", "Db4:5 Bb3 Ab3:3 -:3",
    "Gb3:2 Bb3 Db4:3 Eb4+:4 F4:2", "Eb4:3 C4:3 Ab3:4 -:2",
]
SPAN = [
    "Bb3:2 Db4 F4+:5 Eb4 Db4:3", "Ab3:3 Db4:2 F4 Ab4:4 -:2",
    "-:2 Gb4 F4:3 Db4:2 Bb3 Gb3:3", "Bb3:2 Db4 Eb4:3 Gb4:4 -:2",
    "Ab4+:5 G4 F4:2 Eb4 C4:3", "Db4:2 F4 Gb4:3 Bb4:4 Ab4:2",
    "Gb4:4 Eb4:2 Db4:3 Bb3:2 -", "-:2 Ab3 C4:3 Eb4:3 Gb4:2 Eb4",
]


def windows(m):
    song(m, "flugel", 0, WINDOW[:4], .304, -.06, .38)
    song(m, "bows", 4, WINDOW[4:], .33, .26, .53, 12)
    song(m, "flugel", 5, [
        "-:6 F4:3 Db4:3", "Bb3:4 Gb3:2 Bb3:4 -:2", "-:3 C4:2 Bb3 Ab3:4 -:2",
    ], .236, -.12, .43)
    song(m, "flugel", 8, SPAN, .321, -.1, .46)
    song(m, "bows", 9, ANSWER[9:16], .235, .44, .48)
    song(m, "bows", 16, MELODY[16:20], .313, .24, .55)
    song(m, "flugel", 18, [
        "-:3 Gb3:3 Ab3:3 Db4:3", "F4:4 Eb4:2 Db4:3 -:3",
        "- Bb3:2 Db4:2 F4 Gb4+:4 F4:2", "Eb4:3 Bb3:3 Gb3:4 -:2",
        "Ab3:3 C4:2 Eb4 Bb3:4 C4:2", "Db4:8 -:4",
    ], .273, -.1, .38)

    # At the next bend, pizzicato bass takes the intervals under a long
    # reverse contour. The two desks trade the pickup every second bar.
    song(m, "bass", 24, WINDOW[:4], .383, -.03, .29, -12, .88)
    song(m, "bows", 24, [
        "F4:4 Eb4:2 Db4:4 Ab3:2", "Bb3:3 Db4:2 Eb4 F4:4 Gb4:2",
        "Ab4+:4 F4:2 Db4:3 Bb3:3", "Eb4:5 Db4 Bb3:4 -:2",
    ], .308, .34, .54)
    song(m, "flugel", 27, [
        "-:6 Gb3:2 Ab3 Bb3:3", "C4:5 Eb4 Ab4+:4 G4:2",
        "F4:2 Eb4 Db4:3 Bb3:3 -:3", "Gb3:3 Db4:2 Eb4 F4:3 Gb4:3",
        "Eb4:6 -:3 Ab3 Bb3 C4",
    ], .31, -.16, .39)
    song(m, "bows", 32, SPAN[:4], .328, .23, .5, 12)
    song(m, "flugel", 32, [
        "Db4:5 F4 Ab4:4 -:2", "-:3 F4:3 Eb4:3 Db4:3",
        "Bb3:3 Db4:2 F4 Gb4+:4 F4:2", "Eb4:3 Gb4:3 Bb4:3 -:3",
        "C4:2 Eb4 F4:3 Ab4+:5 G4", "F4:4 Db4:2 Bb3:2 Db4 Eb4:3",
        "Gb4+:6 Eb4:3 Db4:3", "C4:5 Bb3 Ab3:4 -:2",
    ], .31, -.12, .41)
    song(m, "bows", 36, MELODY[12:16], .243, .42, .51)
    song(m, "flugel", 40, [
        WINDOW[0], "Db4:3 Ab3:2 F3 Ab3:4 -:2",
        "-:3 Gb3:2 Bb3 Db4+:4 Eb4:2", "F4:4 Db4:2 Bb3:3 -:3",
    ], .267, -.1, .42)
    song(m, "bows", 44, [
        "-:2 Db4 F4:3 Gb4:4 F4:2", "Eb4:3 Bb3:2 Gb3 Eb3:4 -:2",
        "Ab3:5 Bb3 C4:3 Eb4:3", "Db4:6 Bb3:3 Ab3:3",
    ], .299, .21, .55, 12)

    # Cross the carriage's 3+3+6 pulse with a 4+4+4 bow on the climb.
    for key, pan, level in [(2, -.48, .146), (4, .51, .129)]:
        for first, stop in ((0, 7), (8, 16), (18, 23), (25, 31), (32, 40), (41, 47)):
            strings(m, key, first, stop, level, pan)
    strings(m, 1, 5, 16, .125, -.26)
    strings(m, 3, 12, 16, .128, -.33, 12)
    strings(m, 1, 28, 41, .148, -.22)
    strings(m, 2, 36, 40, .129, -.42, 12)
    stroke = [(0, 2, .89), (2, 3, .6), (3, 4, 1), (5.06, 3, .55),
              (6, 2, .9), (8, 3, .56), (10, 1, .7)]
    turn = [(0, 1, .8), (2, 2, .54), (3, 3, .95), (5, 4, .6), (6, 5, .91), (9, 3, .72)]
    cross = [(0, 1, 1), (1, 2, .48), (2, 3, .53), (4, 4, .95),
             (6, 3, .56), (7, 4, .5), (8, 5, .93), (10, 3, .63)]
    for i in range(BARS):
        b = i % 24
        change = b in (3, 7, 15, 19, 21, 22, 23)
        rising = 8 <= b <= 14
        if not 24 <= i <= 27:
            bass = [(0, 0, 1.), (3, 1, .68), (6, 0, .84), (10, 1, .56)]
            if change:
                bass = [(0, 0, .96), (6, 1, .64)]
            elif b % 2:
                bass = [(0, 0, 1.), (5, 1, .58), (6, 0, .79), (9, 6, .53)]
            roll(m, "bass", i, bass, .399, .05, .28, 3.65)
        pulse = cross if rising and b % 2 == i // 24 else (turn if b % 2 else stroke)
        if change or 24 <= i <= 26:
            pulse = pulse[:3]
        if b == 23:
            pulse = [(0, 2, 1), (3, 4, .7), (6, 5, .62), (9, 4, .58), (11, 3, .52)]
        roll(m, "spiccato", i, pulse, .215 if rising else .197, -.34, .39, 1.18)
        if b not in (7, 15, 16, 21, 22, 23) and not 24 <= i <= 26:
            for at, weight in [(1.86, .63), (4.96, 1.), (8.03, .71), (10.88, .81)]:
                if at > 6 and change:
                    continue
                m.play("sweep", i, at, 0, 1.55, .043 * weight, .35, .31)
        if rising and b % 2:
            roll(m, "spiccato", i, [(3, 8, .73), (6, 9, .59), (9, 8, .65)],
                 .149, .53, .4, 2.2)


SCORES = {"cedar_and_thread": cedar, "windows_in_motion": windows}
