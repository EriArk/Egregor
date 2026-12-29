# SPDX-License-Identifier: GPL-3.0-or-later
"""One packed mesh per moving or separately visible element of the terminal."""
from pathlib import Path
import sys
from bake import bake
import kit as k
import terminal
import windows
import lighters
import painting

PIECES = {
    "deck": terminal.floor, "rails": terminal.rails, "gate": terminal.hatch,
    "dispatch": windows.board, "index": windows.needle, "semaphore": windows.arm,
    "workshop": windows.bench, "impeller": windows.wheel, "pointer": windows.ticker,
    "spanner": windows.wrench, "coupling": windows.coupler, "tug": lighters.tug,
    "berth": lighters.cradle, "saddle": lighters.saddle, "tender": lighters.tender, "cargo": lighters.ore,
    "tanker": lighters.tanker, "escort": lighters.escort,
}
for style in ["sounding","cinder","prism"]:
    PIECES[style] = lambda name=style: terminal.crown(name)


def main(path):
    for key, draw in PIECES.items():
        bake(path, "copper_port_"+key, draw)
    painting.estuary(path)
    painting.mosaic(path)


if __name__ == "__main__":
    main(Path(sys.argv[1]))
