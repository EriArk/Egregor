#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Rebuild the Echo Orchard park in a disposable workspace with Python 3.11+.

python3 tools/pier03/park/bake.py --godot /path/to/godot --output assets/pier03/park
"""
import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE.parent / "wharf"))
from forge import LEAF, Mesh, batch, rand, save
from furniture import bench, lamp
from flowers import brick, cedar
from pavilion import cupola, linen

MODELS = [bench, lamp, cedar, brick, cupola, linen]


def build(model):
    """Pack all finishes of the model and its simpler versions in a single draw."""
    prop = Mesh()
    levels = []
    for detail in (2, 1, 0):
        rand.seed(3179)
        materials = [Mesh() for _ in range(9)]
        with batch(materials):
            model(detail)
        indices = []
        for kind, m in enumerate(materials):
            if not m.idx:
                continue
            offset = len(prop.pos) // 3
            prop.pos.extend(m.pos)
            prop.nrm.extend(m.nrm)
            prop.uv.extend(m.uv)
            # One byte stores both finish and plant flexibility.
            for i in range(3, len(m.col), 4):
                flex = round(15 * m.col[i]) if kind == LEAF else 0
                m.col[i] = (kind * 16 + flex) / 255
            prop.col.extend(m.col)
            indices.extend(i + offset for i in m.idx)
        levels.append(len(indices))
        prop.idx.extend(indices)
    print(model.__name__, [n // 3 for n in levels], "triangles", flush=True)
    return prop, levels


def bake(path, engine):
    props = [build(model) for model in MODELS]
    save(path / "park.bin", [[p] for p, _ in props])
    (path / "levels.txt").write_text("".join(
        model.__name__ + " " + " ".join(map(str, levels)) + "\n"
        for model, (_, levels) in zip(MODELS, props)
    ))
    (path / "project.godot").write_text("config_version=5\n")
    shutil.copyfile(HERE / "pack.gd", path / "pack.gd")
    subprocess.run([engine, "--headless", "--path", path, "--script", "res://pack.gd"],
                   check=True, timeout=60)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if sys.byteorder != "little":
        parser.error("This tool expects a little-endian host.")
    with TemporaryDirectory(dir=os.environ.get("PC_SCRATCH")) as work:
        path = Path(work).resolve()
        bake(path, args.godot)
        args.output.mkdir(parents=True, exist_ok=True)
        for model in MODELS:
            name = model.__name__ + ".res"
            shutil.copyfile(path / name, args.output / name)


if __name__ == "__main__":
    main()
