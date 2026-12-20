# SPDX-License-Identifier: GPL-3.0-or-later
"""Tessellate the same seam lines on neighbouring stripes at each LOD."""

from array import array
from itertools import pairwise


def cloth_lod(mesh, step, output):
    original = mesh.idx
    mesh.idx = array("I")
    previous = 0
    for begin, end, vertex, width, height, lift in mesh.patches:
        mesh.idx.extend(original[previous:begin])
        previous = end
        # Omit the embroidery in the distance. Keep the edging, its entire
        # perimeter and the shared endpoints of each neighbouring panel.
        if lift and width == height == 1:
            continue
        columns = [*range(0, width, step), width]
        rows = [*range(0, height, step), height]
        for a, b in pairwise(rows):
            left = [vertex + (width + 1) * a + i for i in columns]
            right = [vertex + (width + 1) * b + i for i in columns]
            mesh.connect(left, right)
    mesh.idx.extend(original[previous:])
    with output.open("wb") as stream:
        mesh.idx.tofile(stream)
    mesh.idx = original
