#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Render four single gestures for the local pier. --check compares without replacing."""
import argparse

from materials import BUSH, CARD, DESK, PAD, PANEL, STEEL, Pier
from vorbis import ROOT, encode


def waybill(s):
    # One broad rubber impression, the handle lifting, then a card dragged by its edge.
    s.tap(.010,.09,1890,-.18)
    s.touch(.016,PAD,.96,-.09,attack=.0029)
    s.touch(.020,DESK,.60,attack=.0036)
    s.tap(.019,.37,1180,-.07,.041)
    s.touch(.031,CARD,.27,.08,damp=.78)
    s.touch(.054,STEEL,.105,.05,scale=.92,damp=.41)
    s.rub([(.072,0),(.110,.10),(.137,.045),(.155,0)],490,2370,.07)
    s.touch(.131,PAD,.24,.03,scale=1.31,damp=.64)
    s.tap(.134,.13,2310,.11)
    s.rub([(.154,0),(.194,.23),(.256,.32),(.321,.17),(.389,.25),(.478,.04),(.51,0)],
          321,1240,-.09,.008,.46)
    s.rub([(.186,0),(.234,.15),(.277,.102),(.316,.16),(.393,.082),(.469,0)],
          1340,3890,.17,.0011,.71)
    # Two stiff corners briefly catch on the rule at the edge of the desk.
    for at, amp, side in [(.221,.098,-.19),(.346,.11,.06),(.445,.18,.21),(.469,.075,.25)]:
        s.touch(at,CARD,amp,side,scale=1.06,damp=.76)
        s.tap(at,amp*.72,2110,side,.021)
    s.touch(.464,DESK,.093,.08,damp=.59)


def lock(s):
    # The keeper rides up the guide before the two crate skids take the weight.
    s.touch(.012,STEEL,.47,-.21,scale=.93,damp=.81)
    s.tap(.012,.26,2420,-.18)
    s.touch(.045,BUSH,.46,-.11,scale=1.13)
    s.touch(.068,STEEL,.121,-.10,damp=.58)
    s.rub([(.028,0),(.079,.09),(.163,.16),(.204,.11),(.272,0)],281,1310,.16,.004)
    s.rub([(.061,0),(.176,.22),(.214,.26),(.369,0)],102,425,0.,.012)
    s.touch(.195,PANEL,.80,.0,attack=.0048)
    s.touch(.204,DESK,.48,-.13,scale=.85,attack=.0035)
    s.tap(.202,.30,918,-.19,.048)
    s.touch(.236,PANEL,.51,.0,scale=.96,damp=.76,attack=.005)
    s.touch(.245,BUSH,.41,.14,scale=1.27)
    s.rub([(.261,0),(.338,.10),(.405,.15),(.437,0)],399,1710,-.10,.003)
    # The dog snaps down and a much smaller pin rebounds in its slot.
    s.touch(.409,STEEL,.49,.17,scale=.81,damp=1.14)
    s.tap(.408,.28,2220,.18,.034)
    s.touch(.415,PANEL,.39,attack=.0035)
    s.touch(.447,STEEL,.22,.09,scale=1.12,damp=.69)
    s.tap(.449,.101,2720,.08)
    s.touch(.518,BUSH,.14,-.05,damp=.76)


def rollers(s):
    # Open the same keeper under less pressure. A felt pad wipes the travelling case.
    s.touch(.013,BUSH,.42,-.08,damp=.77)
    s.rub([(.008,0),(.041,.17),(.085,.071),(.128,0)],480,1770,-.16)
    s.touch(.059,STEEL,.51,-.15,scale=.82,damp=.72)
    s.tap(.057,.26,2480,-.18,.035)
    s.touch(.096,STEEL,.17,-.04,scale=1.11,damp=.51)
    s.touch(.105,PANEL,.33,attack=.004)
    s.rub([(.087,0),(.166,.13),(.314,.19),(.475,.156),(.660,.129),(.817,.044),(.921,0)],
          104,421,0.,.017,.52)
    s.rub([(.096,0),(.231,.087),(.402,.133),(.663,.046),(.875,0)],
          404,1060,.12,.004,.58)
    # Distance between rollers is fixed. Time between contacts lengthens as the load slows.
    for i, at in enumerate((.165,.248,.339,.441,.561,.702,.867)):
        strength = (.50,.41,.465,.365,.291,.23,.175)[i]
        side = -.18+.061*i
        s.touch(at,BUSH,strength,side,scale=1.+.035*(i%3),attack=.0042)
        s.tap(at+.009,.21*strength,1410,side,.042)
        s.touch(at+.023,DESK,.37*strength,side,scale=.86,damp=.71,attack=.003)
    s.touch(.884,PAD,.226,.13,scale=.91,attack=.005)
    s.touch(.894,PANEL,.16,scale=1.1,damp=.63,attack=.004)
    s.tap(.891,.073,1130,.19,.034)


def retract(s):
    # Slide the slip back under the spring clip. No loaded skids or receiving rollers.
    s.rub([(.008,0),(.037,.35),(.078,.22),(.127,.27),(.182,0)],
          368,1504,.12,.005,.52)
    s.rub([(.012,0),(.049,.141),(.093,.127),(.162,0)],1430,3440,-.10,.001,.67)
    s.touch(.039,CARD,.19,.19,scale=.90,damp=.84)
    s.touch(.159,STEEL,.34,-.16,scale=1.24,damp=.51)
    s.tap(.157,.15,2480,-.16)
    s.touch(.176,PAD,.52,-.09,scale=1.27,damp=.75)
    s.touch(.179,DESK,.32,damp=.61)
    s.touch(.214,CARD,.15,-.17,scale=.94)
    s.tap(.219,.095,1530,-.13)


# Seconds, integrated RMS, strongest 150 ms RMS, soft peak ceiling (dBFS, before codec).
TAKES = {
    "pier_waybill": (waybill, .704, -29.4, -23.8, -12.6),
    "pier_lock": (lock, .956, -27.2, -21.1, -10.8),
    "pier_rollers": (rollers, 1.248, -28.3, -22.6, -12.2),
    "pier_retract": (retract, .448, -30.7, -26.1, -14.1),
}


def bake(name):
    gesture, length, level, strongest, ceiling = TAKES[name]
    s = Pier(name, length)
    gesture(s)
    return encode(name, *s.finish(level, strongest, ceiling))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="rebuild in memory and require identical bytes")
    parser.add_argument("names", nargs="*", help="optional stems from TAKES")
    args = parser.parse_args()
    names = args.names or TAKES
    if any(name not in TAKES for name in names):
        parser.error("Choose from " + ", ".join(TAKES))
    if not args.check:
        ROOT.mkdir(exist_ok=True)
    for name in names:
        data = bake(name)
        path = ROOT / (name + ".ogg")
        if args.check:
            if path.read_bytes() != data:
                raise ValueError(f"{path} differs from the reference render")
        else:
            path.write_bytes(data)
        print(f"{path.name:22} {len(data):6d} bytes", "identical" if args.check else "rendered")


if __name__ == "__main__":
    main()
