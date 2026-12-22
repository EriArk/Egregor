# SPDX-License-Identifier: GPL-3.0-or-later
"""Wayfarer exterior in metres. Share the yard's mesh writer and light baker."""

import struct
from array import array
from contextlib import contextmanager
from itertools import pairwise
from math import cos, pi, sin, sqrt

from forge import (
    ALLOY,
    ENAMEL,
    O,
    Z,
    add,
    basis,
    cross,
    dot,
    meshes,
    mix,
    norm,
    pitch,
    place,
    scale,
    shade,
    sub,
    turn,
)
from foundry import GLASS

# Material indices are baked into the vertex alpha stream, see wayfarer_hull.gdshader.
DORSAL, VENTRAL, NACELLE, TREAD = 6, 7, 8, 10
IVORY, LINER, PEARL = "efdec7", "b4a088", "f5ebdf"
TEAL, JADE, DARK, INK = "0e6071", "16454e", "262e38", "0e1922"
STEEL, BRIGHT, BRONZE = "676874", "adb4b6", "bc8461"
CARMINE, AMBER, MINT, ICE = "c6402b", "ffc16a", "58ffdf", "67c9ff"
SIDES = (-1, 1)
SILL, CENTRE, HATCH_Z = -2.58, -1.60, 5.75
WHEEL = (0.56, 0, 1.14)
EQUATOR = 1.025
FACES = array("f")


@contextmanager
def collider():
    """Record only structural strips. Fittings and decals do not catch the suit."""
    offset = [len(m.idx) for m in meshes]
    yield
    for m, start in zip(meshes, offset):
        for i in m.idx[start:]:
            FACES.extend(m.pos[i * 3 : i * 3 + 3])


def envelope(cols, rows, point):
    """A second sampling of a structural patch for the EVA collider.

    Positions come from the same curves as the finish but omit decorative
    seams and thin rolled lips. These patches are in vessel coordinates.
    """
    last = []
    for j in range(rows + 1):
        row = [point(i / cols, j / rows) for i in range(cols + 1)]
        if last:
            for i in range(cols):
                p, q, r, s = last[i], last[i + 1], row[i + 1], row[i]
                for a, b, c in ((p, q, r), (p, r, s)):
                    n = cross(sub(b, a), sub(c, a))
                    if dot(n, n) > 1.0e-16:
                        FACES.extend(a)
                        FACES.extend(b)
                        FACES.extend(c)
        last = row


def save_collision(out):
    with open(out, "wb") as file:
        file.write(struct.pack("<I", len(FACES) // 3))
        file.write(FACES.tobytes())


def grid(mat, cols, rows, sample):
    """A curved patch. The sampler returns position, smooth normal, paint, u, v."""
    mesh = meshes[mat]
    last = []
    for i in range(rows + 1):
        row = [mesh.vertex(*sample(j / cols, i / rows)) for j in range(cols + 1)]
        if last:
            mesh.connect(last, row)
        last = row


def skin(mat, paint, cols, rows, fn, facing, stretch=(1.0, 1.0), origin=(0.0, 0.0)):
    """Cubic fairings and other free-form panels, with smooth edge derivatives."""

    def sample(u, v):
        h = 0.0001
        p = fn(u, v)
        du = sub(fn(min(1.0, u + h), v), fn(max(0.0, u - h), v))
        dv = sub(fn(u, min(1.0, v + h)), fn(u, max(0.0, v - h)))
        n = norm(cross(du, dv))
        if dot(n, facing(p) if callable(facing) else facing) < 0:
            n = scale(n, -1.0)
        return p, n, paint, origin[0] + u * stretch[0], origin[1] + v * stretch[1]

    grid(mat, cols, rows, sample)


def strip(mat, paint, a, b, n, slots=1):
    """Swept quadrilateral with supplied face normal."""
    grid(mat, slots, 1, lambda u, v: (mix(mix(a[0], a[1], u), mix(b[0], b[1], u), v), n, paint, u, v))


def plate(p, w, h, d, c, mat=ENAMEL, r=0.045, lip=0.007, steps=3):
    """Convex plate oriented towards +Z. A narrow front bevel catches light.

    Flush badges and seals do not need two rolled edges. Use a short
    profile for them. Upholstery and thick housings keep a closed back.
    """
    r = min(r, w * 0.5, h * 0.5)
    lip = min(lip, d * 0.47, r * 0.94)
    if d < 0.025 and r < 0.08:
        steps = min(steps, 2)
    if d < 0.01 and r < 0.026:
        steps = 1
    ring = list(rim(w * 0.5, h * 0.5, r, steps))
    stations = [(-0.5 * d, 0.0, -0.19), (0.5 * d - lip, 0.0, 0.23), (0.5 * d, lip, 1.0)]
    if d > 0.03:
        stations.insert(0, (-0.5 * d, lip, -1.0))
        stations[1] = (-0.5 * d + lip, 0.0, -0.19)
    v = meshes[mat]
    prev = []
    for j, (z, inset, nz) in enumerate(stations):
        weight = sqrt(max(0.0, 1.0 - nz * nz))
        row = []
        for x, y, nx, ny in ring:
            pt = add(p, (x - inset * nx, y - inset * ny, z))
            row.append(v.vertex(pt, (nx * weight, ny * weight, nz), c, x * 0.6, y * 0.6))
        row.append(row[0])
        if prev:
            v.connect(prev, row)
        if abs(nz) == 1.0:
            mid = v.vertex(add(p, (0.0, 0.0, z)), (0.0, 0.0, nz), c, 0.0, 0.0)
            for i in range(len(ring)):
                v.tri(mid, row[i], row[i + 1])
        prev = row


def insert(p, w, h, r, c, mat):
    """Flat clipped-corner face on top of an existing light or trim."""
    v = meshes[mat]
    ids = [v.vertex(add(p, (x, y, 0.0)), Z, c, x, y) for x, y, _, _ in rim(0.5 * w, 0.5 * h, r, 1)]
    for i in range(1, len(ids) - 1):
        v.tri(ids[0], ids[i], ids[i + 1])


def rim(w, h, r, n=6):
    """Rounded aperture contour, counterclockwise from the right, in XY."""
    for i, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        for j in range(n + 1):
            a = (i + j / n) * pi * 0.5
            yield (w - r) * sx + r * cos(a), (h - r) * sy + r * sin(a), cos(a), sin(a)


def surround(at, w, h, r, stations, n=6, trim=None):
    """Extrude an annular bezel along Z. Each station is inset, depth, paint, material."""
    rings = list(rim(w, h, r, n))
    for (s, z, c, m), (t, f, _, _) in pairwise(stations):
        v = meshes[m]
        rows = []
        for inset, depth in ((s, z), (t, f)):
            row = []
            for x, y, nx, ny in rings:
                height = y - inset * ny
                if trim is not None:
                    height = max(-trim, min(trim, height))
                p = add(at, (x - inset * nx, height, depth))
                normal = norm((nx * (f - z), ny * (f - z), t - s))
                row.append(v.vertex(p, normal, c, x * 0.6, y * 0.6))
            rows.append(row + row[:1])
        v.connect(*rows)


def studs(points, r=0.02, metal=BRIGHT, n=6):
    """Flush hex fasteners and their dark countersinks on a +Z panel."""
    for x, y, z in points:
        with place((x, y, z), pitch(pi / 2)):
            turn(
                O,
                [(-0.005, r, 0.27), (0.005, 0.81 * r), (0.006, 0.46 * r), (0.002, 0.0, 0.12)],
                metal,
                ALLOY,
                n,
                caps=False,
            )


def four(w, h, z, **kw):
    studs([(i * w, j * h, z) for i in SIDES for j in SIDES], **kw)


def bezier(a, b, c, d, t):
    return mix(mix(mix(a, b, t), mix(b, c, t), t), mix(mix(b, c, t), mix(c, d, t), t), t)


# The hot points are shared between the enamel contact map and the light
# scatter on the glass. They follow the modelling transform exactly.
OPTICS = []


def source(at, n, colour, reach, energy=1.0):
    import forge

    p = add(forge.T, forge.xv(forge.M, at))
    normal = norm(forge.xv(forge.M, n))
    return p, normal, shade(colour, energy), reach


def glow(at, n, colour, reach, energy=1.0):
    OPTICS.append(source(at, n, colour, reach, energy))


def scatter_cards(items=OPTICS):
    v = meshes[ALLOY]
    for p, n, ink, reach in items:
        x, _, z = basis(n)
        ids = []
        for a, b in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
            # Small (non-degenerate) quads expand and face the camera in the
            # vertex shader. Keep the metre radius in both texture axes.
            q = add(p, scale(add(scale(x, a), scale(z, b)), 0.001))
            ids.append(v.vertex(q, n, ink, a * reach, b * reach))
        v.quad(*ids)


def write_surfaces(stream):
    for slot, mesh in enumerate(meshes):
        if not mesh.idx or slot == GLASS:
            continue
        stream.write(struct.pack("<III", slot, len(mesh.pos) // 3, len(mesh.idx)))
        mesh.pos.tofile(stream)
        mesh.idx.tofile(stream)


def write_optics(stream):
    stream.write(struct.pack("<III", 0, len(OPTICS), 0))
    for p, n, ink, reach in OPTICS:
        stream.write(struct.pack("<5f", *p, reach, 1.0 if ink[0] > ink[2] else -1.0))
