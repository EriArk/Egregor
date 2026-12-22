# SPDX-License-Identifier: GPL-3.0-or-later
"""Fit the existing shoulder corrective channels of the v1 avatar in pose space.

Run after fit_joint_weights.py. See sdk/AVATAR.md for reproducible inputs.
"""

import argparse
import hashlib
import json
import struct
from pathlib import Path

import numpy as np
from build_pack import GLB
from scipy.sparse import coo_matrix, diags
from scipy.sparse.linalg import spsolve
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parents[2]
TARGETS = {"RaiseMid": "T_Pose5", "RaiseHigh": "Arms_Up5", "Reach": "Squat5"}
SKIN_ROW = np.dtype([("row", "<u4"), ("bone", "u1", 4), ("weight", "<u2", 4)])


def skins(file):
    data = file.read_bytes()
    if data[:4] != b"SKN1":
        raise ValueError("Expected the v1 skin table")
    result = {}
    offset = 4
    while offset < len(data):
        key = data[offset : offset + 32]
        count = struct.unpack_from("<I", data, offset + 32)[0]
        result[key] = np.frombuffer(data, SKIN_ROW, count, offset + 36)
        offset += 36 + count * SKIN_ROW.itemsize
    return result


def unit(x):
    return x / np.maximum(np.linalg.norm(x, axis=-1, keepdims=True), 1e-9)


def normals(pos, faces):
    a, b, c = pos[faces].transpose(1, 0, 2)
    cross = np.cross(b - a, c - a)
    result = np.zeros_like(pos)
    for col in faces.T:
        np.add.at(result, col, cross)
    return unit(result)


def correction(pos, faces, live, rotation, movable, anchor, strength):
    # Minimise changes in edge vectors relative to the rotated bind surface.
    # Edges touching the fixed boundary are included to prevent cracks.
    i, k = np.unique(
        np.sort(np.vstack([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [0, 2]]]), axis=1), axis=0
    ).T
    selected = (movable[i] | movable[k]) & (i != k)
    i, k = i[selected], k[selected]
    rest = pos[i] - pos[k]
    goal = np.einsum("nij,nj->ni", (rotation[i] + rotation[k]) * 0.5, rest)
    # Respect the original fold direction as well as the surrounding bones.
    goal = unit(0.20 * unit(live[i] - live[k]) + 0.80 * unit(goal)) * np.linalg.norm(
        rest, axis=1, keepdims=True
    )
    stiffness = 1 / (0.20 + np.sum(rest**2, axis=1) / 0.005**2)
    diff = goal - (live[i] - live[k])
    n = len(i)
    d = coo_matrix(
        (np.tile([1.0, -1.0], n), (np.repeat(np.arange(n), 2), np.column_stack([i, k]).ravel())),
        shape=(n, len(pos)),
    ).tocsr()[:, movable]
    w = d.T @ diags(stiffness)
    lhs = w @ d + diags(strength[movable])
    rhs = w @ diff + strength[movable, None] * anchor[movable]
    delta = np.zeros_like(live)
    delta[movable] = spsolve(lhs.tocsc(), rhs)
    return delta


def streams(asset, mesh):
    # Primitives often share the body accessors but use separate face lists.
    batches = {}
    for prim in mesh["primitives"]:
        attr = prim["attributes"]
        key = tuple(attr[k] for k in ("POSITION", "JOINTS_0", "WEIGHTS_0"))
        batches.setdefault(key, []).append(prim)
    for keys, group in batches.items():
        yield (
            [asset.acc(key) for key in keys],
            np.vstack([asset.acc(p["indices"]).reshape(-1, 3) for p in group]),
            group[0]["targets"],
        )


def stored_indices(asset, index):
    accessor = asset.g["accessors"][index]
    sparse = accessor.get("sparse")
    if not sparse:
        # The two sleeves can have different storage even on one mesh.
        # Do not repurpose an all-zero channel shared by other parts.
        if "bufferView" in accessor and np.any(asset.acc(index)):
            return np.arange(accessor["count"])
        return np.array([], dtype=int)
    entry = sparse["indices"]
    view = asset.g["bufferViews"][entry["bufferView"]]
    return np.frombuffer(
        asset.b,
        {5121: "u1", 5123: "<u2", 5125: "<u4"}[entry["componentType"]],
        sparse["count"],
        view.get("byteOffset", 0) + entry.get("byteOffset", 0),
    )


def record(table, asset, accessor, delta, scale):
    ids = stored_indices(asset, accessor)
    if not len(ids):
        return
    quantized = np.rint(delta[ids] * scale)
    selected = np.flatnonzero(np.any(quantized != 0, axis=1))
    if not len(selected):
        return
    if np.abs(quantized).max() > 32767 or len(ids) > 65535:
        raise ValueError("Corrective table overflow")
    data = np.empty(len(selected), dtype=[("row", "<u2"), ("delta", "<i2", 3)])
    data["row"] = selected
    data["delta"] = quantized[selected]
    original = asset.acc(accessor)[ids].tobytes()
    layout = ids.tobytes() if "sparse" in asset.g["accessors"][accessor] else b"DENSE"
    key = hashlib.sha256(layout + original).digest()
    payload = struct.pack("<II", scale, len(data)) + data.tobytes()
    if table.setdefault(key, payload) != payload:
        raise ValueError("Shared morph has different edits")


def fit(asset, mesh_id, poses, skin_table, table, donors, body=False):
    mesh = asset.g["meshes"][mesh_id]
    names = mesh["extras"]["targetNames"]
    bones = [asset.g["nodes"][i]["name"] for i in asset.g["skins"][0]["joints"]]
    cuff = None
    for (xyz, joints, weights), indices, targets in streams(asset, mesh):
        key = hashlib.sha256(xyz.tobytes() + joints.tobytes() + weights.tobytes()).digest()
        if key not in skin_table:
            continue
        skin = skin_table[key]
        joints[skin["row"]] = skin["bone"]
        weights[skin["row"]] = skin["weight"] / 65535.0
        # Weld UV seams inside each surface while keeping overlapping panels separate.
        pos, first, inverse = np.unique(xyz, axis=0, return_index=True, return_inverse=True)
        faces = inverse[indices]
        pos = pos.astype(float)
        x, y, z = pos.T
        for name, frame in TARGETS.items():
            slots = [targets[names.index(name + "." + side)] for side in ("L", "R")]
            available = np.zeros(len(xyz), bool)
            for slot in slots:
                available[stored_indices(asset, slot["POSITION"])] = True
            eligible = np.ones(len(pos), bool)
            np.logical_and.at(eligible, inverse, available)
            eligible &= (abs(x) > 0.042) & (abs(x) < 0.157) & (y > 0.535) & (y < 0.683)
            if not eligible.any():
                continue
            sample = poses[frame]
            matrices = np.array([sample["bones"][b] for b in bones]).reshape(-1, 3, 4)
            transform = np.einsum("ni,nijk->njk", weights[first], matrices[joints[first]])
            rotation = transform[:, :, :3]
            surface = pos.copy()
            for shape, slot in zip(names, targets):
                factor = sample["morph"].get(shape,0.0)
                if factor:
                    surface += factor * asset.acc(slot["POSITION"])[first]
            live = np.einsum("nij,nj->ni", rotation, surface) + transform[:, :, 3]
            # Tether the outer cap, collar and arms. Permit more movement at the
            # short, compressed edges between the chest and the inner upper arm.
            band = np.exp(
                -(((abs(x) - 0.081) / 0.043) ** 4 + ((y - 0.596) / 0.046) ** 4 + (z / 0.056) ** 4)
            )
            anchor = np.zeros_like(pos)
            strength = 0.062 + 1.85 * (1 - band)
            if not body:
                # Follow the nearest section of the already corrected underarm.
                tree, offset = donors[name]
                dist, near = tree.query(live, 6)
                mix = 1 / (dist**2 + 0.002**2)
                anchor = np.einsum("ni,nij->nj", mix / mix.sum(1, keepdims=True), offset[near])
                anchor *= np.clip((0.035 - dist[:, 0]) / 0.02, 0, 1)[:, None]
                # Keep a small allowance under a sleeve in the raised pose.
                # Move in the direction of the garment's original clearance.
                drape = live - tree.data[near[:, 0]]
                anchor += 0.002 * unit(drape) * band[:, None]
                # Protect both faces of the short sleeve at the crease.
                depth = np.clip((np.abs(z) - 0.009) / 0.020, 0, 1)
                anchor[:, 2] += np.sign(z) * depth * 0.005 * band
                strength += 1.45
            delta = correction(pos, faces, live, rotation, eligible, anchor, strength)
            # The short sleeve crosses the inside of the lifted arm. Give the
            # gusset clearance below the fold and along both faces, fading
            # before the outer sleeve and neckline.
            if mesh.get("name") in ("everyday-tee", "polo-short-sleeve") and name == "RaiseHigh":
                gusset = np.exp(
                    -(((abs(x) - 0.075) / 0.015) ** 4 + ((y - 0.577) / 0.031) ** 4 + (z / 0.047) ** 4)
                )
                gusset *= eligible
                delta[:, 1] -= 0.006 * gusset
                delta[:, 2] += 0.006 * gusset * np.clip(z / 0.018, -1, 1)
                # A relaxed diagonal sleeve becomes a pair of sharp points under
                # high abduction. Square the open ring to the posed upper arm.
                # Reuse this field on piping and the folded return so the layers
                # cannot choose different sleeve lengths.
                if cuff is None:
                    edge = np.vstack([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]])
                    edge, count = np.unique(np.sort(edge, axis=1), axis=0, return_counts=True)
                    rim = np.unique(edge[count == 1])
                    rim = rim[eligible[rim] & (abs(x[rim]) > 0.078) & (y[rim] < 0.59)]
                    if len(rim) < 5:
                        raise ValueError("Expected an open short sleeve on the primary surface")
                    arm = matrices[bones.index("upper_arm.L"), :, :3] @ [0.25, -1.0, 0.0]
                    axis = unit(np.array([arm]))[0]
                    length = np.sum(
                        (live + delta)[rim]
                        * axis
                        * np.column_stack((np.sign(x[rim]), np.ones((len(rim), 2)))),
                        axis=1,
                    )
                    cuff = cKDTree(pos[rim]), np.median(length) - length, axis
                edge_tree, shift, axis = cuff
                distance, near = edge_tree.query(pos, 5)
                influence = 1 / (distance**2 + 0.003**2)
                move = (influence * shift[near]).sum(1) / influence.sum(1)
                move *= eligible * np.exp(-((distance[:, 0] / 0.029) ** 2))
                delta += move[:, None] * axis * np.column_stack((np.sign(x), np.ones((len(x), 2))))
            # Invert linear skinning locally, with regularisation for folded vertices.
            rt = rotation.transpose(0, 2, 1)
            bind = np.linalg.solve(rt @ rotation + 0.002 * np.eye(3), rt @ delta[:, :, None])[:, :, 0]
            bind *= np.minimum(1, 0.050 / np.maximum(np.linalg.norm(bind, axis=1), 1e-8))[:, None]
            bind[np.linalg.norm(bind, axis=1) < 0.00008] = 0
            if body:
                donors[name] = (cKDTree(live), np.einsum("nij,nj->ni", rotation, bind))
            # Preserve authored shading. Only transfer the change in surface normal.
            # Large inverse rotations can amplify tiny changes under a folded
            # arm. Limit shading changes to the visible, posed surface.
            deformed = live + np.einsum("nij,nj->ni", rotation, bind)
            error = normals(deformed, faces) - normals(live, faces)
            change = np.einsum("nij,nj->ni", rt, error)
            change *= np.minimum(1.0, 0.40 / np.maximum(np.linalg.norm(change, axis=1), 1e-8))[:, None]
            change[~eligible] = 0
            for slot, side in zip(slots, [1, -1]):
                mask = (xyz[:, 0] * side > 0)[:, None]
                record(table, asset, slot["POSITION"], bind[inverse] * mask, 500000)
                if "NORMAL" in slot:
                    record(table, asset, slot["NORMAL"], change[inverse] * mask, 16000)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--poses", type=Path, required=True)
    parser.add_argument("--pack", type=Path, default=ROOT / "assets/avatar/packs/trainer-avatar-1")
    parser.add_argument("--output", type=Path, default=ROOT / "sdk/qt/shoulders-v1.bin")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    poses = json.loads(args.poses.read_text())
    skin = skins(ROOT / "sdk/qt/humanoid-v1.bin")
    table = {}
    donors = {}
    fit(GLB(args.pack / "template.glb"), 7, poses, skin, table, donors, True)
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
    ]:
        fit(GLB(args.pack / ("wear-" + item + ".glb")), 0, poses, skin, table, donors)
    output = b"AXL1" + b"".join(key + value for key, value in table.items())
    print(len(table), "channels,", len(output), "bytes")
    if args.check:
        if args.output.read_bytes() != output:
            raise ValueError("Shoulder table differs")
    else:
        args.output.write_bytes(output)


if __name__ == "__main__":
    main()
