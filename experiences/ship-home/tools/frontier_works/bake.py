# SPDX-License-Identifier: GPL-3.0-or-later
"""Shop roof additions. Write named single-surface pieces for Village's packer."""
import json
from pathlib import Path
import sys

tools = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(tools / "village"), str(tools / "lantern")]
import kit as k
import fittings
import glasshouses
import mills
import beacons
import freight


def build(out):
    modules = {}

    def part(name, author, *args):
        key = "pw_" + name
        k.begin(key)
        author(*args)
        k.f.save(out / (key + ".bin"), k.GROUPS)
        modules[key] = []

    for biome in fittings.SHORES:
        part("saddle_" + biome, fittings.saddle, biome)
    for op in (glasshouses.conservatory, glasshouses.condenser,
               glasshouses.panes_conservatory, glasshouses.panes_condenser,
               mills.mill, beacons.kiln, beacons.observatory, freight.derrick,
               freight.exchange, freight.hawser):
        part(op.__name__, op)
    for op, trades in ((glasshouses.garden, ("research", "nursery")),
                       (glasshouses.wheel, ("coolant", "fishery")),
                       (mills.sails, ("loom", "range", "homes")),
                       (beacons.cowl, ("mine", "glass")),
                       (beacons.survey, ("council", "lodge"))):
        for trade in trades:
            part(trade, op, trade)
    (out / "modules.json").write_text(json.dumps(modules), encoding="utf-8")


if __name__ == "__main__":
    build(Path(sys.argv[1]))
