#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Bake the playable pier from the Echo Orchard film's modelling sources.

Run on Linux with Python 3.11+, C++17, zlib and the project's Godot editor.
    python3 tools/pier03/wharf/bake.py --godot /path/to/godot --output assets/pier03/wharf
Intermediate files live in PC_SCRATCH or the system temporary directory.
"""
import argparse
import os
import shlex
import shutil
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

sys.dont_write_bytecode = True

from botanics import displays
from forge import CANVAS, Mesh, batch, save
from sails import cloth_lod
from cooperative import promenade, packing_house
from nursery import kiosk
from quay import handrails, leaves_underfoot, pier_deck, terminal, trunk
from tickets import ticket_punch

HERE = Path(__file__).resolve().parent


def bake(tmp: Path, engine: str):
    compiler = shlex.split(os.environ.get("CXX", "g++"))
    for source, libs in (("grain", []), ("contacts", ["-lz"])):
        subprocess.run(
            [*compiler, "-std=c++17", "-O3", HERE / f"{source}.cpp", *libs, "-o", tmp / source],
            check=True,
        )
    subprocess.run([tmp / "grain", tmp / "grain.bin"], check=True)
    # Each group has its own bounds. At the gate the renderer can cull the
    # nursery, or lower the detail of the plants while keeping the punch sharp.
    groups = [[Mesh(flared=i < 2) for _ in range(9)] for i in range(7)]
    deck, approach, gate, nursery, cart, path, work = groups
    with batch(deck):
        pier_deck()
    with batch(approach):
        handrails(deck)
        trunk((-2.791, 0, -8.36), -0.16)
    with batch(gate):
        terminal()
        ticket_punch()
    with batch(nursery):
        kiosk()
        displays(cart)
    with batch(approach):
        leaves_underfoot()
    with batch(path):
        promenade()
    with batch(work):
        packing_house()
    for label, group in (("nursery", nursery), ("packing", work)):
        for step in (2, 4):
            cloth_lod(group[CANVAS], step, tmp / f"{label}{step}.bin")
    save(tmp / "pier.bin", groups)
    subprocess.run([tmp / "contacts", tmp / "pier.bin"], check=True)
    (tmp / "project.godot").write_text("config_version=5\n")
    shutil.copyfile(HERE / "pack.gd", tmp / "pack.gd")
    subprocess.run(
        [engine, "--headless", "--path", tmp, "--script", "res://pack.gd"],
        check=True, timeout=120,
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if sys.byteorder != "little":
        parser.error("The authoring tools expect a little-endian host.")
    with TemporaryDirectory(dir=os.environ.get("PC_SCRATCH")) as work:
        tmp = Path(work).resolve()
        bake(tmp, args.godot)
        args.output.mkdir(parents=True, exist_ok=True)
        for name in (
            "deck.res", "approach.res", "gate.res", "nursery.res", "cart.res", "shade.res",
            "promenade.res", "packing.res", "awning.res", "grain.res", "contacts.res",
        ):
            shutil.copyfile(tmp / name, args.output / name)


if __name__ == "__main__":
    main()
