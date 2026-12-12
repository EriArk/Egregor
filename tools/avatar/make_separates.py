# SPDX-License-Identifier: GPL-3.0-or-later
"""Independent patterns and beachwear cut from the SDK revision 17 masters."""

import copy
from pathlib import Path

import numpy as np
from build_pack import GLB, Builder
from finish_wardrobe import Garment
from tailor_wardrobe import Pattern
from workshop_binding import islands

# source, slot, dyeable channel, default
CUTS = {
    "racing-jacket": ("racing-suit", "top", "race", "#42788c"),
    "racing-trousers": ("racing-suit", "bottom", "race", "#42788c"),
    "rose-racing-jacket": ("rose-racing-suit", "top", "rose", "#df91ad"),
    "rose-racing-trousers": ("rose-racing-suit", "bottom", "rose", "#df91ad"),
    "sundress-top": ("sundress", "top", "dress", "#efa58b"),
    "sundress-skirt": ("sundress", "bottom", "dress", "#efa58b"),
    "reef-top": ("polo-short-sleeve", "top", "ivory", "#228ca2"),
    "reef-shorts": ("golf-shorts", "bottom", "forest", "#196580"),
    "reef-suit": ("polo-sleeveless", "top", "forest", "#184976"),
    "sunset-shorts": ("golf-shorts", "top", "forest", "#512f7d"),
    "aloha-shorts": ("golf-shorts", "top", "forest", "#1e958f"),
}


def beachwear(g, name):
    # Surface-projected graphics keep the same skinning as the cloth.
    short = name.endswith("-shorts")
    g.mesh["primitives"] = [g.fabric]
    for name0, color in (
        ("sun", [1, 0.68, 0.10]),
        ("surf", [0.03, 0.65, 0.68]),
        ("coral", [1, 0.18, 0.18]),
    ):
        m = copy.deepcopy(g.model.g["materials"][0])
        m["name"] = name0
        m["pbrMetallicRoughness"]["baseColorFactor"] = color + [1.0]
        g.materials[name0] = len(g.model.g["materials"])
        g.model.g["materials"].append(m)
    t = Pattern(g.model, g.fabric)
    x, y, z = t.v.T
    if name in ("reef-top", "reef-shorts"):
        # Cut at the actual intersection, including skin and corrective deltas.
        g.mesh["primitives"] = []
        t.panel(CUTS[name][2], y - (513 if name == "reef-top" else 337), lift=0.0)
    if short:
        t.band("ivory" if name != "reef-shorts" else "surf", y, 462, 482)
        t.band("coral" if name != "reef-shorts" else "surf", y, 446, 453)
        if name == "aloha-shorts":
            t.band("ivory", y, 313, 322)
            # Five lobes and a contrasting centre on each hibiscus.
            for i, (a, b, r) in enumerate(
                [(-79, 405, 21), (-52, 348, 16), (50, 421, 16), (80, 366, 23), (44, 335, 9), (-43, 380, 8)]
            ):
                angle = np.arange(40) * np.pi / 20
                radius = r * (0.78 + 0.22 * np.cos(5 * angle + i))
                xy = (
                    np.vstack(
                        [[a, b], np.column_stack((a + radius * np.cos(angle), b + radius * np.sin(angle)))]
                    )
                    / 1000
                )
                g.patch(
                    xy,
                    [[0, k + 1, (k + 1) % 40 + 1] for k in range(40)],
                    "ivory" if i % 2 else "coral",
                    False,
                    0.003,
                )
                g.button(a / 1000, b / 1000, r * 0.00024, "sun")
                g.patch(
                    xy,
                    [[0, k + 1, (k + 1) % 40 + 1] for k in range(40)],
                    "coral" if i % 2 else "ivory",
                    True,
                    0.003,
                )
            t.band("sun", y, 327, 331)
        elif name == "sunset-shorts":
            for color, low, high in (
                ("sun", 350, 376),
                ("coral", 376, 398),
                ("peach", 398, 407),
                ("surf", 322, 341),
            ):
                t.band(color, y + 3 * np.sin(x / 19), low, high)
            for back in (False, True):
                for side in (-1, 1):

                    def palm(path, width, side=side, back=back):
                        g.ribbon(
                            [(side * a / 1000, b / 1000) for a, b in path],
                            width / 1000,
                            "dark",
                            back,
                            0.005,
                        )

                    palm([(82, 327), (72, 365), (65, 395)], 7)
                    for dx, dy in [(-29, -11), (-24, 9), (-6, 28), (17, 23), (28, 6), (22, -15)]:
                        palm([(65, 395), (65 + 0.58 * dx, 401 + 0.60 * dy), (65 + dx, 395 + dy)], 6)
        else:
            t.band("coral", y, 337, 345)
            t.panel("surf", abs(x) - 100, 438 - y, y - 347)
    elif name == "reef-suit":
        arc = y - abs(x) * 0.36
        t.band("surf", arc, 534, 574)
        t.band("ivory", arc, 520, 529)
        t.band("coral", arc, 499, 518)
        t.panel("surf", abs(x) - 72, 611 - y)
    else:
        # Sport swim shirt with a contrasting waist band.
        arc = y - 8 * np.sin((x + 12) / 25)
        t.band("peach", arc, 548, 577)
        t.band("surf", arc, 581, 586)
        t.panel("forest", abs(x) - 84, y - 545)
        t.band("forest", y + 0.12 * z, 660, 690)
        t.band("forest", y, 513, 528)
        g.button(0.038, 0.608, 0.009, "sun")
    for color, panels in t.parts.items():
        g.parts[color].extend(panels)


def select(name, v, f):
    if name.startswith("sundress"):
        return f[v[f, 1].mean(1) > 0.464] if name.endswith("top") else f[v[f, 1].mean(1) < 0.491]
    # Race jackets include sleeves below the waist. Split by connected
    # pattern, never a horizontal cut through the wrists.
    upper = np.zeros(len(v), bool)
    for ids in islands(v, f):
        xyz = v[ids]
        upper[ids] = xyz[:, 1].max() > 0.49 or xyz[:, 1].min() > 0.465 or abs(xyz[:, 0]).min() > 0.13
        if xyz[:, 1].min() < 0.30:
            upper[ids] = False
    return f[upper[f[:, 0]] == name.endswith("jacket")]


def join_swimsuit(g, writer, shorts):
    # Both panels use the SDK rig. Use a single primary tint on the whole suit.
    lower = GLB(shorts)
    mesh = g["meshes"][0]
    assert lower.g["meshes"][0]["extras"]["targetNames"] == mesh["extras"]["targetNames"]
    for p in lower.g["meshes"][0]["primitives"]:
        for key, idx in p["attributes"].items():
            p["attributes"][key] = writer.acc(lower.acc(idx))
        p["indices"] = writer.acc(lower.acc(p["indices"]))
        for t in p["targets"]:
            for k, idx in t.items():
                t[k] = writer.acc(lower.acc(idx), sparse=True)
        mesh["primitives"].append(p)


def separate(source: Path, name: str, output: Path):
    master, _, fabric, _ = CUTS[name]
    path = source / ("wear-" + master + ".glb")
    beach = name.startswith(("reef-", "aloha-", "sunset-"))
    if beach:
        piece = Garment(path, fabric)
        beachwear(piece, name)
        piece.save(output)
        path = output
    a = GLB(path)
    g = copy.deepcopy(a.g)
    writer = Builder(g)
    mesh = g["meshes"][0]
    mesh["name"] = name
    next(n for n in g["nodes"] if "mesh" in n)["name"] = name
    skin = g["skins"][0]
    skin["inverseBindMatrices"] = writer.acc(a.acc(skin["inverseBindMatrices"]), "MAT4")
    # The host already supplies the original skeleton clips.
    for clip in g["animations"]:
        (channel,) = [c for c in clip["channels"] if c["target"]["path"] == "weights"]
        sampler = clip["samplers"][channel["sampler"]]
        for k in ("input", "output"):
            sampler[k] = writer.acc(a.acc(sampler[k]))
        channel["sampler"] = 0
        clip.update(samplers=[sampler], channels=[channel])
    prims = []
    for p in mesh["primitives"]:
        f = a.acc(p["indices"]).reshape(-1, 3)
        v = a.acc(p["attributes"]["POSITION"])
        if not beach:
            f = select(name, v, f)
        if not len(f):
            continue
        used, local = np.unique(f.ravel(), return_inverse=True)
        for key, idx in p["attributes"].items():
            p["attributes"][key] = writer.acc(a.acc(idx)[used])
        p["indices"] = writer.acc(local.astype("<u4"))
        for target in p["targets"]:
            for key, idx in target.items():
                target[key] = writer.acc(a.acc(idx)[used], sparse=True)
        prims.append(p)
    mesh["primitives"] = prims
    if name == "reef-suit":
        join_swimsuit(g, writer, output.with_name("wear-reef-shorts.glb"))
    writer.save(output)
