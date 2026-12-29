# SPDX-License-Identifier: GPL-3.0-or-later
"""Build the original field landing assemblies with Frontier's offline forge."""
from pathlib import Path
import sys

from bake import bake
from dial import dial
from stamps import stamps
import heads
import machinery


def build(path):
    dial(path)
    stamps(path)
    for shape in (machinery.flare, machinery.west, machinery.east,
                  heads.mast, heads.dish, heads.orrery):
        bake(path, "pad_" + shape.__name__, shape)
    for biome, pair in heads.SURVEY.items():
        for side, shape in zip(("west", "east"), pair):
            bake(path, "pad_" + biome + "_" + side, shape)


if __name__ == "__main__":
    build(Path(sys.argv[1]))
