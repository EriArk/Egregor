# SPDX-License-Identifier: GPL-3.0-or-later
"""Build requested modules. The fixed walls share daylight, not a bounding box."""
import argparse
from functools import partial
from pathlib import Path

from forge import Mesh, batch, rand, save
import furniture
import garden
import keepsakes
import shell
import studio
import textiles
import vaults
import weaving

# Keep each joiner's original seed and cutting order. Draw the four walls
# and two work surfaces independently so the camera can drop hidden bays.
ROOM = {
    "boards": [("boards", shell.boards)],
    "envelope": [("boards", shell.casing), ("west", partial(shell.side, -1)),
                 ("east", partial(shell.side, 1)), ("envelope", shell.gallery),
                 ("entrance", shell.entrance)],
    "table": [("table", furniture.supper)],
    "service": [("service", partial(furniture.fixture, -1)), ("buffet", partial(furniture.fixture, 1))],
    "court": [("court", garden.court)],
}


def stock():
    return {
        "ribbons": textiles.ribbons, "wreaths": textiles.wreaths,
        **{"vault_"+key: partial(vaults.vault, key) for key in studio.STYLES},
        **{"cloth_"+key: partial(textiles.screens, key) for key in studio.LAYOUTS},
        **{"garden_"+key: partial(garden.garden, key) for key in garden.BIOMES},
        **{"trade_"+key: partial(keepsakes.trade, key) for key in keepsakes.TRADES},
    }


def emit(folder, groups):
    pieces = {}
    for seed, builders in groups.items():
        rand.seed("Egregore/hearth/01/"+seed)
        for name, fn in builders:
            if name not in pieces:
                pieces[name] = [Mesh() for _ in range(studio.PILE+1)]
            with batch(pieces[name]):
                fn()
    for name, parts in pieces.items():
        if not any(part.idx for part in parts):
            raise ValueError(name)
        print(name, sum(len(part.idx)//3 for part in parts), flush=True)
        save(folder/(name+".bin"), [parts])


def build(folder, keys):
    recipes = stock()
    fixed = {key for group in ROOM.values() for key, _ in group}
    chosen = set(keys or [*recipes, *fixed, "wool"])
    unknown = chosen-set(recipes)-fixed-{"wool"}
    if unknown:
        raise ValueError(f"Unknown pieces {sorted(unknown)}")
    if chosen & fixed:
        emit(folder, ROOM)
        (folder/"fixed.txt").write_text("\n".join(sorted(fixed))+"\n")
    if "wool" in chosen:
        weaving.pattern(folder/"wool.raw")
    for name, fn in recipes.items():
        if name in chosen:
            emit(folder, {name: [(name, fn)]})


if __name__=="__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("folder", type=Path)
    parser.add_argument("keys", nargs="*")
    args = parser.parse_args()
    build(args.folder, args.keys)
