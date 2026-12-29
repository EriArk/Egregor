# SPDX-License-Identifier: GPL-3.0-or-later
"""Use one random stream per prop, independent of the game's island survey."""
from pathlib import Path
import sys

from pottery import PALETTES, collect
from hob import kettle
from bakery import pantry, feast, garnish, DISH
from pantry import MIX
from table import table, cover


def generate(folder, kinds):
    for key in kinds or PALETTES:
        print(key, DISH[key], MIX[key], flush=True)
        for name, draw in (("hob",kettle),("pantry",pantry),("table",table),
                           ("cover",cover),("feast",feast)):
            collect(folder,key+"_"+name,draw,key)
        for i, name in enumerate(("fruit","leaves","berry")):
            collect(folder,key+"_"+name,garnish,key,i)


if __name__ == "__main__":
    generate(Path(sys.argv[1]),sys.argv[2:])
