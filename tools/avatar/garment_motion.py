# SPDX-License-Identifier: GPL-3.0-or-later
"""Bake fabric response into the garment only. Keep all existing skeletal tracks."""

from pathlib import Path

import numpy as np
from build_pack import GLB, Builder
from workshop_binding import ease

CHANNELS = ["ClothLeft", "ClothRight", "ClothBack", "ClothFront", "ClothKneeL", "ClothKneeR"]
DRAPED = {
    "sundress",
    "sundress-skirt",
    "pleated-skirt",
    "traveller.top",
    "mage.top",
    "merchant.top",
    "captain.top",
    "botanist.top",
    "polar.top",
}


def fields(item, v):
    x, y, z = v.T
    # The top edge of every panel stays fixed. Derive the mask in bind space so
    # overlapping hems, embroidery and trims agree at duplicated material seams.
    hem = {
        "traveller.top": 0.35,
        "merchant.top": 0.32,
        "mage.top": 0.23,
        "botanist.top": 0.30,
        "captain.top": 0.34,
        "polar.top": 0.36,
    }.get(item, 0.28)
    free = ease(y, 0.463, hem)
    if item.endswith(".top"):
        free *= 1 - ease(abs(x), 0.127, 0.158) * ease(y, 0.375, 0.425)
        # Loose mantle at the back. Rigid bags stay close to their strap.
        cape = ease(-z, 0.052, 0.098) * ease(y, 0.629, 0.505) * ease(y, 0.435, 0.50)
        if item in ("mage.top", "traveller.top", "botanist.top"):
            free += 0.57 * cape
        if item in ("traveller.top", "merchant.top"):
            free *= 0.53
        if item == "polar.top":
            free += 0.57 * ease(z, 0.106, 0.124) * ease(y, 0.644, 0.50)
    lift = free * ease(z, -0.015, 0.078)
    for dx, dz in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        # Deflect the downwind side more than the side facing the legs.
        scale = free * (0.009 + 0.023 * ease(dx * x + dz * z, -0.08, 0.12))
        yield np.column_stack([dx * scale, 0.18 * scale, dz * scale])
    for side in (1, -1):
        support = lift * ease(side * x, -0.058, 0.055)
        yield np.column_stack([side * 0.019 * support, 0.026 * support, 0.058 * support])


def bake_motion(file: Path, item: str):
    if item not in DRAPED:
        return
    model = GLB(file)
    mesh = model.g["meshes"][0]
    names = mesh.setdefault("extras", {}).setdefault("targetNames", [])
    if any(k in names for k in CHANNELS):
        raise ValueError(f"Already baked {item}")
    writer = Builder.__new__(Builder)
    writer.g = model.g
    writer.b = bytearray(model.b)
    original = len(names)
    names.extend(CHANNELS)
    mesh.setdefault("weights", []).extend([0.0] * len(CHANNELS))
    for node in model.g["nodes"]:
        if "weights" in node:
            node["weights"].extend([0.0] * len(CHANNELS))
    for p in mesh["primitives"]:
        v = model.acc(p["attributes"]["POSITION"])
        for offset in fields(item, v):
            p.setdefault("targets", []).append({"POSITION": writer.acc(offset.astype("<f4"), sparse=True)})
    for clip in model.g.get("animations", []):
        for channel in clip["channels"]:
            if channel["target"]["path"] != "weights":
                continue
            sampler = clip["samplers"][channel["sampler"]]
            values = model.acc(sampler["output"]).reshape(-1, original)
            sampler["output"] = writer.acc(np.pad(values, ((0, 0), (0, len(CHANNELS)))).ravel())
    writer.save(file)
