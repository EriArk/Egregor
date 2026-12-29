#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Bake original Wayfarer SFX. Run with --out to render outside the game."""
import argparse
from functools import partial
from pathlib import Path

import engines
import fixtures
import ordnance
from synth import Take, encode

ROOT = Path(__file__).resolve().parents[2] / "assets/audio"

# Instrument, duration, whole-loop RMS, overlap. Different periods avoid
# phase locking, even if the pilot holds a steady speed for several minutes.
LOOPS = {
    "hull": (engines.hull, 13.48, -19, 2.7),
    "port": (engines.port, 15.16, -19, 2.55),
    "vent": (engines.vent, 7.8, -20, 1.45),
    "drive": (engines.drives, 10.41, -18, 2.16),
    "thrust": (partial(engines.drives, load=True), 8.83, -18, 1.94),
    "pass": (engines.flyby, 6.28, -19, 1.5),
    "field": (engines.field, 11.37, -18, 2.44),
    "rise": (engines.rise, 4.47, -18, 1.17),
    "scanner": (fixtures.scanner, 2.38, -19, .56),
}

# Instrument, duration, strongest 150 ms RMS, ceiling, room send, decay.
SHOTS = {
    "launch": (engines.launch, 2.09, -15, -5, .18, .46),
    "boost": (engines.boost, 1.27, -14, -5, .17, .49),
    "bleed": (engines.bleed, .97, -18, -6, .12, .33),
    "cruise": (engines.cruise, 1.48, -16, -6, .16, .51),
    "jump": (engines.jump, 2.88, -14, -5, .26, .94),
    "arrive": (engines.arrive, 1.79, -15, -5, .21, .77),
    "approach": (engines.approach, .97, -17, -6, .14, .42),
    "touch": (engines.touch, .97, -15, -5, .21, .55),
    "moor": (engines.moor, 1.25, -17, -6, .17, .48),
    "toggle": (fixtures.toggle, .185, -23, -8, .075, .132),
    "relay": (fixtures.relay, .25, -21, -7, .087, .138),
    "rail": (fixtures.rail, .357, -20, -7, .072, .157),
    "latch": (fixtures.latch, .702, -17, -6, .16, .357),
    "lift": (fixtures.lift, 1.39, -17, -6, .14, .36),
    "pressure": (fixtures.pressure, 1.36, -17, -6, .17, .443),
    "flex": (fixtures.flex, 1.522, -18, -6, .15, .451),
    "loose": (fixtures.loose, .751, -19, -6, .11, .236),
    "jet": (fixtures.jet, .766, -17, -6, .1, .304),
    "pickup": (fixtures.pickup, .425, -21, -8, .075, .165),
    "spinner": (fixtures.spinner, 1.245, -19, -7, .115, .279),
    "mast": (fixtures.mast, 1.346, -18, -6, .152, .394),
    "freight": (fixtures.freight, 1.19, -16, -5, .21, .573),
    "ping": (fixtures.ping, .595, -21, -8, .14, .325),
    "clear": (partial(fixtures.ping, clear=True), .846, -20, -7, .2, .485),
    "warn": (fixtures.warning, .629, -19, -7, .1, .232),
    "incoming": (partial(fixtures.warning, urgent=True), .58, -18, -7, .087, .207),
    "cannon": (ordnance.cannon, .895, -15, -5, .23, .43),
    "beam": (ordnance.beam, .804, -16, -6, .16, .391),
    "seeker": (ordnance.seeker, 1.13, -16, -6, .16, .429),
    "shield": (ordnance.shield, .814, -16, -6, .23, .38),
    "armour": (ordnance.armour, .856, -15, -5, .18, .455),
    "collapse": (ordnance.collapse, 1.12, -15, -5, .23, .515),
    **{f"deck{i}": (partial(fixtures.deck, variant=i), .436, -19, -7, .12, .29)
       for i in range(3)},
}

# Godot places these sources in the room. Pre-baking stereo here would
# defeat positional panning or waste a channel at decode time.
MONO = {"vent", "pass", "relay", "rail", "flex", "loose", "shield", "armour"}


def render(name, out):
    if name in LOOPS:
        instrument, duration, level, overlap = LOOPS[name]
        s = Take(name, duration, overlap)
        instrument(s)
        ceiling = -5
        folder = "effects" if name in {"rise", "scanner"} else "ambience"
    else:
        instrument, duration, level, ceiling, send, decay = SHOTS[name]
        s = Take(name, duration)
        instrument(s)
        s.room(send, decay)
        folder = "effects"
    path = out / folder / (name + ".ogg")
    encode(path, s.master(level, ceiling, name in MONO))
    print(f"{folder}/{path.name}  {path.stat().st_size:,} bytes", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, default=ROOT, help="Root for ambience/ and effects/")
    parser.add_argument("names", nargs="*", help="Only render these stems")
    args = parser.parse_args()
    library = list(LOOPS) + list(SHOTS)
    for stem in args.names or library:
        if stem not in library:
            parser.error("No such stem: " + stem)
        render(stem, args.out)
