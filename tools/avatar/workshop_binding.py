# SPDX-License-Identifier: GPL-3.0-or-later
"""Bind separate tailoring panels to the SDK's humanoid in its standing pose.

A nearest skin lookup jumps across the arm/chest gap and even picks fingertips
for the edges of coats. Use connected pattern pieces and continuous bend zones.
"""

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components


def ease(x, start, stop):
    a = np.clip((x - start) / (stop - start), 0, 1)
    return a * a * (3 - 2 * a)


def islands(v, faces):
    # Join UV and hard-normal splits on the same piece.
    _, group = np.unique(v.round(6), axis=0, return_inverse=True)
    tri = group.ravel()[faces]
    edges = coo_matrix(
        (np.ones(tri.size), (tri.ravel(), tri[:, [1, 2, 0]].ravel())), shape=(group.max() + 1,) * 2
    )
    n, labels = connected_components(edges, directed=False)
    return [np.flatnonzero(labels[group.ravel()] == i) for i in range(n)]


def bind(slot, material, positions, faces, bones):
    xyz = positions * 1000.0
    x, y, z = xyz.T
    weights = np.zeros((len(y), len(bones)))

    def add(name, amount):
        weights[:, bones.index(name)] += amount

    if slot == "Hat":
        add("head", 1.0)
    elif slot == "Top":
        # The same fabric can also be the bib, mantle or apron. Classify
        # complete pieces, so the inside seam follows the same elbow as the outside.
        sleeve = np.zeros(len(y), bool)
        for piece in islands(positions, faces):
            side = np.abs(x[piece])
            if side.min() > 25 and side.max() > 148 and np.ptp(x[piece]) < 200:
                sleeve[piece] = True
        spine = ease(y, 478, 562)
        chest = ease(y, 535, 612)
        # Let long skirts turn with the thighs, without attaching the centre
        # line to a single leg. The belt and pouches stay on the pelvis.
        skirt = 0.95 * ease(y, 448, 312)
        if material in ("tan", "hide", "brass") and y.min() > 360:
            skirt *= 0
        left = ease(x, -62, 62)
        add("thigh.L", ~sleeve * skirt * left)
        add("thigh.R", ~sleeve * skirt * (1 - left))
        add("pelvis", ~sleeve * (1 - spine - skirt))
        add("spine", ~sleeve * (spine - chest))
        add("chest", ~sleeve * chest)
        # Upper sleeve cap blends towards clavicle along the arm axis.
        along = y - 0.32 * (np.abs(x) - 92)
        elbow = ease(y, 568, 500)
        shoulder = ease(along, 595, 657)
        for s, mask in (("L", sleeve & (x > 0)), ("R", sleeve & (x <= 0))):
            add("clavicle." + s, mask * shoulder * 0.6)
            add("shoulder_blend." + s, mask * shoulder * 0.4)
            add("upper_arm." + s, mask * (1 - elbow - shoulder))
            add("forearm." + s, mask * elbow)
    else:
        if slot not in ("Bottom", "Boots"):
            raise ValueError(slot)
        # Trouser panels cross the midline at the crotch. Resolve laterality
        # once per connected leg to prevent stitching the two legs together.
        pelvis = np.zeros(len(y))
        left = np.zeros(len(y), bool)
        for piece in islands(positions, faces):
            if np.ptp(x[piece]) > 170:
                pelvis[piece] = 1
            else:
                left[piece] = x[piece].mean() > 0
                pelvis[piece] = ease(y[piece], 367, 457)
        # The back of the calf follows the shin higher than the kneecap.
        # A centred hinge pulls the trouser leg through the calf in sprint.
        front = ease(z, -42, 35)
        knee = ease(y, 314 - 10 * front, 207 - 5 * front)
        ankle = ease(y, 123, 62)
        toes = ankle * ease(z, -4, 78)
        add("pelvis", pelvis)
        for s, mask in (("L", left), ("R", ~left)):
            add("thigh." + s, mask * (1 - pelvis - knee))
            add("shin." + s, mask * (knee - ankle))
            add("foot." + s, mask * (ankle - toes))
            add("toes." + s, mask * toes)

    ids = np.argsort(-weights, axis=1, kind="stable")[:, :4]
    w = np.take_along_axis(weights, ids, axis=1)
    if weights.min() < -1e-6 or not np.allclose(w.sum(axis=1), 1):
        raise ValueError(f"Invalid weights on {slot}/{material}")
    return ids.astype("<u2"), w.clip(0, 1).astype("<f4")
