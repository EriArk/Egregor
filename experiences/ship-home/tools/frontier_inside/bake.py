# SPDX-License-Identifier: GPL-3.0-or-later
"""Build only offline. No runtime generation of furniture or tools."""
import json
from pathlib import Path
import sys

from foundry import part, rand
import loft
import island_sill
import craft
import bakery
import metalwork
import studies
import fibres
import fieldwork
from trades import CRAFTS

RECIPES = bakery.RECIPES | metalwork.RECIPES | studies.RECIPES | fibres.RECIPES | fieldwork.RECIPES


def bake(out):
    def piece(key, recipe, *args):
        rand.seed("Egregore/windmill/01/" + key)
        with part(out, key):
            return recipe(*args)

    for fn in (loft.boards, loft.endcaps, loft.flanks, loft.ceiling, loft.cabinets, loft.sundries):
        piece("room/"+fn.__name__, fn)
    piece("moving/bell", loft.plunger)
    for style in ("terrace", "estuary", "basin"):
        piece("roof/"+style, loft.braces, style)

    for biome in island_sill.BIOMES:
        piece("sill/"+biome, island_sill.build, biome)

    assert set(RECIPES) == set(CRAFTS)
    pivots = {}
    for key, (work, drive, sample) in RECIPES.items():
        pivots[key] = piece("work/"+key, work)
        piece("drive/"+key, drive)
        piece("sample/"+key, craft.serving, sample)
    (out.parent / "project" / "pivots.json").write_text(json.dumps(pivots))


if __name__ == "__main__":
    bake(Path(sys.argv[1]))
