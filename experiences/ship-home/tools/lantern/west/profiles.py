# SPDX-License-Identifier: GPL-3.0-or-later
"""Curved frame and bodywork sections used on Lantern's observation deck."""
from math import cos, pi, sin

from forge import ENAMEL, O, add, meshes, norm, pitch, place, shade


def loop(w, h, r, n):
    """XY perimeter with per-corner fillets in top right, TL, BL, BR order."""
    for j, (dx, dy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        radius = r[j] if isinstance(r, tuple) else r
        f = min(radius, w * .5, h * .5)
        for k in range(n + 1):
            a = .5 * pi * (j + k / n)
            u, v = cos(a), sin(a)
            yield dx * (w * .5 - f) + u * f, dy * (h * .5 - f) + v * f, u, v


def profile(p, sections, c, mat=ENAMEL, n=4, caps=False):
    """Stitch successive XY perimeters, preserving the tangent on rounded bevels.

    Sections are (width, height, fillet, depth, lateral normal, axial normal[, tint]).
    A zero fillet can transition from the square reveal to the curved window rim.
    """
    m = meshes[mat]
    previous = None
    for i, (w, h, r, z, side, axial, *tone) in enumerate(sections):
        tint = shade(c, tone[0]) if tone else c
        ring = []
        for x, y, u, v in loop(w, h, r, n):
            normal = norm((u * side, v * side, axial))
            ring.append(m.vertex(add(p, (x, y, z)), normal, tint, x * .5 + z * .18, y * .5))
        ring.append(ring[0])
        if previous is not None:
            m.connect(previous, ring)
        if caps and i in (0, len(sections)-1):
            middle = m.vertex(add(p, (0, 0, z)), (0, 0, axial), tint, 0, 0)
            for j in range(len(ring)-1):
                m.tri(middle, ring[j], ring[j+1])
        previous = ring


def plate(p, size, c, mat=ENAMEL, r=.04, b=.009, n=3):
    """Enamel door / rail facing +Z, with a rolled edge and shallow return."""
    w, h, d = size
    b = min(b, d * .49, w * .49, h * .49)
    rim = tuple(max(0, f-b) for f in r) if isinstance(r, tuple) else max(0, r-b)
    profile(p, [
        (w, h, r, -d*.5, 0, -1), (w, h, r, -d*.5, 1, 0),
        (w, h, r, d*.5-b, 1, .14), (w-2*b, h-2*b, rim, d*.5, .15, 1),
        # Independent cap normals keep broad floor plates from reflecting
        # the overhead strip lights as a set of triangular wedges.
        (w-2*b, h-2*b, rim, d*.5, 0, 1),
    ], c, mat, n, True)


def table(p, size, c, mat=ENAMEL, r=.05, b=.01, n=3):
    with place(p, pitch(-pi*.5)):
        plate(O, (size[0], size[2], size[1]), c, mat, r, b, n)
