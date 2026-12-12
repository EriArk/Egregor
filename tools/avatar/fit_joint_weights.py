# SPDX-License-Identifier: GPL-3.0-or-later
"""Bake and validate the shared 54-joint skin. See sdk/AVATAR.md for inputs.

All optimisation is offline. Coordinates are metres in the v1 bind pose.
The generated table contains skin deltas only, keyed to original GLB streams.
"""

import argparse
import hashlib
import json
import struct
from pathlib import Path

import numpy as np
from build_pack import GLB
from scipy.optimize import minimize
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parents[2]
PICKS = [
    "Arms_Up5",
    "Wave5",
    "Flex4",
    "T_Pose5",
    "Sit5",
    "Squat5",
    "Walk2",
    "Walk6",
    "Sprint2",
    "Sprint5",
    "Sprint7",
    "Roll4",
    "Roll5",
    "Roll6",
    "Crouch_Idle4",
    "Jump3",
    "Interact5",
    "PickUp_Table4",
    "mobility/slide4",
]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pack", type=Path, default=ROOT / "assets/avatar/packs/trainer-avatar-1")
    parser.add_argument(
        "--poses", type=Path, required=True, help="snapshot from sdk/godot/tests/skin_poses.gd"
    )
    parser.add_argument("--output", type=Path, default=ROOT / "sdk/qt/humanoid-v1.bin")
    parser.add_argument(
        "--check", action="store_true", help="validate without writing and compare to --output"
    )
    args = parser.parse_args()
    path = args.pack
    poses = json.loads(args.poses.read_text())
    if len(poses) != 162:
        raise ValueError("Expected 18 clips with nine samples each")
    g = GLB(path / "template.glb")
    bones = [g.g["nodes"][i]["name"] for i in g.g["skins"][0]["joints"]]
    mats = np.array([[frame["bones"][b] for b in bones] for frame in poses.values()]).reshape(
        -1, len(bones), 3, 4
    )
    m = g.g["meshes"][7]
    prim = m["primitives"][0]
    v, j, w = [g.acc(prim["attributes"][key]) for key in ("POSITION", "JOINTS_0", "WEIGHTS_0")]
    fs = np.vstack([g.acc(p["indices"]).reshape(-1, 3) for p in m["primitives"]])
    names = m["extras"]["targetNames"]
    morph = np.array([[f["morph"][k] for k in names] for f in poses.values()])
    dv = np.array([g.acc(t["POSITION"]) for t in prim["targets"]])
    if len(bones) != 54 or len(dv) != 46:
        raise ValueError("Requires trainer-humanoid-54-v1 with corrective shapes")

    def zones(v):
        x, y, _z = v.T
        x = abs(x)
        return {
            "shoulder": (x > 0.052) & (x < 0.15) & (y > 0.57) & (y < 0.668),
            "elbow": (x > 0.098) & (x < 0.17) & (y > 0.48) & (y <= 0.57),
            "hip": (x < 0.115) & (y > 0.34) & (y < 0.49),
            "knee": (y > 0.20) & (y < 0.32),
        }

    # Report on actual primitive edges, omitting sub-millimetre edges whose
    # ratios are dominated by roundoff. Include morphs before linear skinning.
    e = np.unique(np.sort(np.vstack((fs[:, [0, 1]], fs[:, [1, 2]], fs[:, [2, 0]])), axis=1), axis=0)
    length = np.linalg.norm(v[e[:, 0]] - v[e[:, 1]], axis=-1)
    e = e[length > 0.001]
    length = length[length > 0.001]
    mask = zones(v[e].mean(1))
    sel = np.logical_or.reduce(list(mask.values()))
    e = e[sel]
    length = length[sel]
    mask = {k: t[sel] for k, t in mask.items()}
    index, idx = np.unique(e, return_inverse=True)

    def mapped(j, w, frames):
        verts = v[index][None] + (morph[frames] @ dv[:, index].reshape(len(dv), -1)).reshape(
            -1, len(index), 3
        )
        skin = np.zeros_like(verts)
        for k in range(4):
            transform = mats[frames][:, j[index, k]]
            skin += w[index, k][None, :, None] * (
                np.einsum("fvij,fvj->fvi", transform[:, :, :, :3], verts) + transform[:, :, :, 3]
            )
        return skin

    def metrics(j, w):
        frames = np.arange(len(mats))

        def sliced(frame):
            skin = mapped(j, w, frame)
            return np.linalg.norm(skin[:, idx[:, 0]] - skin[:, idx[:, 1]], axis=-1) / length

        return np.vstack([sliced(frames[n : n + 8]) for n in range(0, len(frames), 8)])

    def fit():
        # Tie UV seams. The fit sees neighbouring edges outside the editable bands,
        # but displacements outside them remain locked.
        unique, orig, wr = np.unique(v, axis=0, return_index=True, return_inverse=True)
        all_e = np.unique(
            np.sort(wr[np.vstack([fs[:, [0, 1]], fs[:, [1, 2]], fs[:, [2, 0]]])], axis=1), axis=0
        )
        edge = all_e[np.logical_or.reduce(list(zones(unique).values()))[all_e].any(axis=1)]
        edge = edge[edge[:, 0] != edge[:, 1]]
        vi, order = np.unique(edge, return_inverse=True)
        sel = orig[vi]
        co = unique[vi]
        i, k = order.T
        jj = j[sel]
        ww = w[sel]
        allow = ww > 0
        # Permit local cross-fades even if a joint used to be rigid. At the
        # pelvis retain each vertex's original anatomical support.
        for name, band in zones(co).items():
            if name == "hip":
                continue
            for side, sign in [("L", 1), ("R", -1)]:
                candidates = {
                    "shoulder": [
                        "chest",
                        "clavicle." + side,
                        "shoulder_blend." + side,
                        "upper_arm." + side,
                    ],
                    "elbow": ["upper_arm." + side, "forearm." + side],
                    "knee": ["thigh." + side, "shin." + side],
                }[name]
                ids = np.array([bones.index(b) for b in candidates])
                mask = band & (co[:, 0] * sign >= 0) & ((ww == 0) | np.isin(jj, ids)).all(1)
                for n in np.where(mask)[0]:
                    for c in ids:
                        if c in jj[n, allow[n]]:
                            continue
                        loc = np.argmin(allow[n])
                        allow[n, loc] = True
                        jj[n, loc] = c
        # Parameterise the three secondary weights as deltas. The dominant
        # influence absorbs the remainder. Bound each increase by <= 1/3 of it.
        rank = np.argsort(-ww, axis=1)
        jj, ww = [np.take_along_axis(arr, rank, axis=1) for arr in [jj, ww]]
        frames = [list(poses).index(key) for key in PICKS]
        rest = np.linalg.norm(co[i] - co[k], axis=1)
        verts = co[None] + (morph[frames] @ dv[:, sel].reshape(len(dv), -1)).reshape(-1, len(sel), 3)
        tp = mats[frames][:, jj]
        pos = np.einsum("fnkab,fnb->nfka", tp[:, :, :, :, :3], verts) + tp[:, :, :, :, 3].transpose(
            1, 0, 2, 3
        )
        tar = np.einsum("nfka,nk->nfa", pos, ww)
        dpos = pos[:, :, 1:] - pos[:, :, :1]
        var = (
            (np.take_along_axis(allow, rank, axis=1)[:, 1:])
            & np.logical_or.reduce(list(zones(co).values()))[:, None]
        )
        dist = np.sqrt(rest**2 + 0.001**2)

        # Edge strain + directional regularisation + displacement tether.
        # The quartic term gives severe pinches extra influence.
        def fun(a):
            dw = np.zeros((len(ww), 3))
            dw[var] = a
            move = np.einsum("nfka,nk->nfa", dpos, dw)
            live = tar + move
            delta = live[i] - live[k]
            mag = np.sqrt(np.einsum("efa,efa->ef", delta, delta) + 1e-16)
            err = (mag - rest[:, None]) / dist[:, None]
            cost = np.sum(err**2 + 0.8 * err**4)
            force = delta * ((err + 1.6 * err**3) / (dist[:, None] * mag))[:, :, None]
            angle = (move[i] - move[k]) / dist[:, None, None]
            cost += 0.08 * np.sum(angle * angle)
            force += 0.08 * angle / dist[:, None, None]
            g = np.zeros_like(live)
            np.add.at(g, i, force)
            np.add.at(g, k, -force)
            smoothing = 8500
            g += smoothing * move
            cost += smoothing * np.sum(move**2) + 4 * np.sum(a * a)
            grad = np.einsum("nfa,nfka->nk", g, dpos)[var] + 4 * a
            return cost, grad * 2

        initial = ww[:, 1:][var].astype(float)
        limit = np.select([zones(co)["shoulder"], zones(co)["knee"]], [0.17, 0.065], default=0.125)
        lower = np.minimum(ww[:, 1:], limit[:, None])[var]
        upper = np.minimum(limit[:, None], ww[:, 0:1] * 0.33) + np.zeros_like(ww[:, 1:])
        upper[(ww[:, 1:] < 0.012) & (ww[:, 1:] > 0) & ~zones(co)["shoulder"][:, None]] = 0.0
        r = minimize(
            fun,
            np.zeros(len(initial)),
            method="L-BFGS-B",
            bounds=list(zip(-lower, upper[var])),
            jac=True,
            options={"maxiter": 185, "maxcor": 5},
        )
        print("fit", r.fun, r.nit, len(initial), np.max(abs(r.x)), flush=True)
        ww[:, 1:][var] += r.x
        ww[:, 0] = 1 - ww[:, 1:].sum(1)
        assert ww.min() >= 0 and ww.max() <= 1
        outj = j.copy()
        outw = w.copy()
        outw[sel] = ww
        outj[sel] = jj
        outw = outw[orig][wr]
        outj = outj[orig][wr]
        return outj, outw

    def densify(j, w):
        a = np.zeros((len(w), len(bones)))
        np.add.at(a, (np.arange(len(w))[:, None], j), w)
        return a

    def sparse(x):
        cols = np.argsort(-x, axis=1)[:, :4]
        z = np.take_along_axis(x, cols, axis=1)
        return cols, z / z.sum(1)[:, None]

    jfit, wfit = fit()
    ref = densify(j, w)
    new = densify(jfit, wfit)
    # Tight sleeves have only a few millimetres of clearance in the axilla.
    # Taper the joint redistribution where it would pull the torso through
    # fabric. Keep the four fitted slots, even at previously rigid vertices.
    shoulder = zones(v)["shoulder"]
    sample = [list(poses).index(name) for name in PICKS]
    active = np.where(shoulder)[0]
    change = new[active] - ref[active]
    points = v[active][None] + (morph[sample] @ dv[:, active].reshape(len(dv), -1)).reshape(
        -1, len(active), 3
    )
    delta = np.einsum("vb,fbik->fvik", change, mats[sample])
    motion = np.einsum("fvik,fvk->fvi", delta[:, :, :, :3], points) + delta[:, :, :, 3]
    max_motion = np.linalg.norm(motion, axis=2).max(axis=0)
    clearance = 0.001 + 0.018 * np.exp(-((v[active, 2] / 0.014) ** 4))
    new[active] = ref[active] + change * (clearance / np.hypot(clearance, max_motion))[:, None]
    # Preserve some of the original fold on the back of a deeply bent knee.
    crease = zones(v)["knee"] & (v[:, 2] < 0)
    retained = 0.20 * np.clip(-v[crease, 2] / 0.018, 0, 1)
    new[crease] += retained[:, None] * (ref[crease] - new[crease])
    tree = cKDTree(v)

    def transfer(pos, base):
        d, k = tree.query(pos, 8)
        # Similar bone assignments disambiguate adjacent armpit and torso panels.
        d2 = np.sum((ref[k] - base[:, None]) ** 2, axis=2)
        a = np.exp(-d2 / 0.12) / (d**2 + 0.002**2)
        confidence = np.clip(1 - np.min(d2, 1) / 0.14, 0, 1) * np.clip((0.04 - d[:, 0]) / 0.02, 0, 1)
        a = a / np.maximum(a.sum(1)[:, None], 1e-20)
        delta = np.einsum("nk,nkb->nb", a, new[k] - ref[k])
        return np.maximum(0, base + delta * confidence[:, None])

    table = {}

    def shoe(pos, base):
        result = base.copy()
        z = pos[:, 2]
        # Heel and cuff are unchanged. Move part of each foot's weight to
        # the toe joint, across the same forefoot band as the fitted skin.
        t = np.clip((np.round(z, 4) + 0.004) / 0.082, 0, 1)
        flex = t * t * (3 - 2 * t)
        for side in ("L", "R"):
            foot = bones.index("foot." + side)
            toe = bones.index("toes." + side)
            moved = base[:, foot] * flex
            result[:, foot] -= moved
            result[:, toe] += moved
        return result

    def add(a, mesh, body=False, footwear=False):
        aliases = {}
        for t in a.g["meshes"][mesh]["primitives"]:
            attr = t["attributes"]
            pos, ids, weights = [a.acc(attr[n]) for n in ("POSITION", "JOINTS_0", "WEIGHTS_0")]
            key = hashlib.sha256(pos.tobytes() + ids.tobytes() + weights.tobytes()).digest()
            base = densify(ids, weights)
            target = new if body else shoe(pos, base) if footwear else transfer(pos, base)
            js, ws = sparse(target)
            rows = np.where(abs(densify(js, ws) - base).max(1) > 0.0004)[0]
            q = np.rint(ws[rows] * 65535).astype(int)
            q[:, 0] += 65535 - q.sum(1)
            assert not len(rows) or (q.max() <= 65535 and q.min() >= 0)
            data = np.empty(len(rows), dtype=[("row", "<u4"), ("bone", "u1", 4), ("weight", "<u2", 4)])
            data["row"] = rows
            data["bone"] = js[rows]
            data["weight"] = q
            # Some primitives share a single bufferView (e.g. mirrored sandals).
            # They must agree about every byte that will be written in place.
            for field, stream in [("bone", "JOINTS_0"), ("weight", "WEIGHTS_0")]:
                accessor = a.g["accessors"][attr[stream]]
                slot = (accessor["bufferView"], accessor.get("byteOffset", 0))
                edits = data["row"].tobytes() + data[field].tobytes()
                if aliases.setdefault(slot, edits) != edits:
                    raise ValueError(f"Conflicting writes to {slot}")
            if len(rows) == 0:
                continue
            if not np.isfinite(ws).all() or js.max() >= len(bones):
                raise ValueError("Invalid joint or weight")
            if body:
                baked_ids[rows] = data["bone"]
                baked_weights[rows] = data["weight"] / 65535.0
            table[key] = key + struct.pack("<I", len(rows)) + data.tobytes()

    baked_ids, baked_weights = j.copy(), w.copy()
    add(g, 7, True)
    print("body", sum((len(m) - 36) // 16 for m in table.values()))
    add(g, 1)
    for item in [
        "everyday-tee",
        "polo-short-sleeve",
        "polo-sleeveless",
        "racing-suit",
        "rose-racing-suit",
        "sundress",
        "sundress-top",
        "racing-jacket",
        "rose-racing-jacket",
        "reef-top",
        "reef-suit",
        "sundress-skirt",
        "racing-trousers",
        "rose-racing-trousers",
        "reef-shorts",
        "aloha-shorts",
        "sunset-shorts",
        "denim-breeches",
        "denim-breeches-womens",
        "golf-shorts",
        "pleated-skirt",
    ]:
        add(GLB(path / ("wear-" + item + ".glb")), 0)
    add(g, 2, footwear=True)
    for item in [
        "canvas-shoes",
        "racing-boots",
        "rose-racing-boots",
        "golf-shoes-classic",
        "golf-shoes-sport",
    ]:
        add(GLB(path / ("wear-" + item + ".glb")), 0, footwear=True)
    out = b"SKN1" + b"".join(table.values())
    print("tables", len(table), "rows", sum((len(m) - 36) // 16 for m in table.values()), len(out))

    # Validate the decoded, quantised result, including the sparse cutoff.
    dense = densify(baked_ids, baked_weights)
    _, first, remap = np.unique(v, axis=0, return_index=True, return_inverse=True)
    if not np.allclose(dense, dense[first][remap], atol=1e-6):
        raise ValueError("Split skin at a UV seam")
    outside = ~np.logical_or.reduce(list(zones(v).values()))
    if not np.array_equal(ref[outside], dense[outside]):
        raise ValueError("Edited unrelated joints")
    old = metrics(j, w)
    live = metrics(baked_ids, baked_weights)
    if not np.isfinite(live).all():
        raise ValueError("Non-finite corrected skin")
    held = np.array([name not in PICKS for name in poses])
    for name, band in mask.items():

        def count(ratio):
            return int(np.count_nonzero((ratio < 0.4) | (ratio > 1.8)))

        before, after = old[:, band], live[:, band]
        print(
            name,
            "outliers",
            count(before),
            count(after),
            "held out",
            count(before[held]),
            count(after[held]),
            "max stretch",
            round(float(before.max()), 3),
            round(float(after.max()), 3),
        )
        if count(after) >= count(before) or count(after[held]) >= count(before[held]):
            raise ValueError(f"Regression at {name}")
    if args.check:
        if args.output.read_bytes() != out:
            raise ValueError("Rebuilt skin table differs")
    else:
        args.output.write_bytes(out)


if __name__ == "__main__":
    main()
