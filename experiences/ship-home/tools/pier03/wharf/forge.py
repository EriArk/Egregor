# SPDX-License-Identifier: GPL-3.0-or-later
"""Small Y-up mesh baker for the Echo Orchard pier study. Standard Python only."""

import pathlib
import struct
import sys
from array import array
from contextlib import contextmanager
from functools import lru_cache
from math import cos, pi, sin, sqrt, tau
from random import Random

rand = Random(327331)
rr = rand.uniform
choose = rand.choice


def add(p, q):
    return (p[0] + q[0], p[1] + q[1], p[2] + q[2])


def sub(p, q):
    return (p[0] - q[0], p[1] - q[1], p[2] - q[2])


def scale(p, s):
    return (p[0] * s, p[1] * s, p[2] * s)


def madd(p, q, s):
    return (p[0] + s * q[0], p[1] + s * q[1], p[2] + s * q[2])


def mix(p, q, s):
    return madd(p, sub(q, p), s)


def dot(p, q):
    return p[0] * q[0] + p[1] * q[1] + p[2] * q[2]


def cross(p, q):
    return (p[1] * q[2] - p[2] * q[1], p[2] * q[0] - p[0] * q[2], p[0] * q[1] - p[1] * q[0])


def length(p):
    return sqrt(dot(p, p))


def norm(p):
    return scale(p, 1.0 / max(1e-7, length(p)))


X = (1.0, 0.0, 0.0)
Y = (0.0, 1.0, 0.0)
Z = (0.0, 0.0, 1.0)
O = (0.0, 0.0, 0.0)


def basis(v):
    v = norm(v)
    u = norm(cross(v, Z if abs(v[2]) < 0.9 else X))
    return u, v, cross(u, v)


def yaw(a):
    return (cos(a), 0.0, -sin(a)), Y, (sin(a), 0.0, cos(a))


def roll(a):
    return (cos(a), sin(a), 0.0), (-sin(a), cos(a), 0.0), Z


def pitch(a):
    return X, (0.0, cos(a), sin(a)), (0.0, -sin(a), cos(a))


def xv(m, v):
    a, b, c = m
    x, y, z = v
    return (a[0] * x + b[0] * y + c[0] * z, a[1] * x + b[1] * y + c[1] * z, a[2] * x + b[2] * y + c[2] * z)


M = (X, Y, Z)
T = O


@contextmanager
def place(p=O, B=(X, Y, Z)):
    global M, T
    old = M, T
    T = add(T, xv(M, p))
    M = tuple(xv(M, v) for v in B)
    try:
        yield
    finally:
        M, T = old


@lru_cache(None)
def rgb(s):
    return tuple(int(s[i : i + 2], 16) for i in (0, 2, 4))


def shade(col, k=1.0):
    if type(col) == str:
        col = rgb(col)
    return min(255, round(col[0] * k)), min(255, round(col[1] * k)), min(255, round(col[2] * k))


WOOD, ALLOY, ENAMEL, CANVAS, LIGHT, LEAF, CORD, PLAIN, POT = range(9)


def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def splay(p):
    # The film widened the shore end in the vertex shader. Apply it here
    # so the geometry, contact atlas, shadow caster and collision agree.
    x, y, z = p
    offset = 0.481 * smooth(-10.65, -2.45, z) * smooth(-6, -2.7, x) * (1 - smooth(-1.8, -1.06, x))
    return x + offset, y, z


class Mesh:
    def __init__(self, flared=False):
        self.flared = flared
        self.patches = []
        self.pos = array("f")
        self.nrm = array("f")
        self.uv = array("f")
        self.col = array("f")
        self.idx = array("I")

    def vertex(self, p, n, col, u, v, a=255):
        position = add(T, xv(M, p))
        self.pos.extend(splay(position) if self.flared else position)
        self.nrm.extend(xv(M, n))
        self.uv.extend((u, v))
        r, g, b = rgb(col) if type(col) == str else col
        self.col.extend((r / 255.0, g / 255.0, b / 255.0, a / 255.0))
        return len(self.col) // 4 - 1

    def tri(self, i, j, k):
        # Godot: clockwise winding as seen from the outside.
        p = self.pos
        x, y, z = i * 3, j * 3, k * 3
        a, b, c = p[x : x + 3], p[y : y + 3], p[z : z + 3]
        dp = cross(sub(b, a), sub(c, a))
        if dot(dp, dp) < 1e-25:
            return
        self.idx.extend((i, k, j) if dot(dp, self.nrm[x : x + 3]) > 0 else (i, j, k))

    def quad(self, i, j, k, l):
        self.tri(i, j, k)
        self.tri(k, l, i)

    def connect(self, left, right):
        for i in range(1, len(left)):
            self.quad(left[i - 1], left[i], right[i], right[i - 1])

    def export(self, out, k):
        print(k, len(self.pos) // 3, "verts ·", len(self.idx) // 3, "triangles")
        out.write(struct.pack("<III", k, len(self.pos) // 3, len(self.idx)))
        for buf in [self.pos, self.nrm, self.uv, self.col, self.idx]:
            if sys.byteorder != "little":
                buf.byteswap()
            buf.tofile(out)
            if sys.byteorder != "little":
                buf.byteswap()


meshes = [Mesh() for _ in range(9)]


@contextmanager
def batch(group):
    previous = meshes.copy()
    meshes[:] = group
    yield
    meshes[:] = previous


@contextmanager
def hanging(tag):
    """Tie all parts of one prop to the same wind phase. Tints stay opaque.
    Alpha bytes 0..249 are ordinary sail/leaf weights; 250..254 are rigid
    suspension groups. 255 is fixed. A pot reserves alpha for glaze variation."""
    assert 250 <= tag < 255
    offsets = [len(m.col) for m in meshes]
    yield
    for k, m in enumerate(meshes):
        if k == POT:
            continue
        for i in range(offsets[k] + 3, len(m.col), 4):
            m.col[i] = tag / 255.0


def save(path, groups):
    surfaces = [mesh for group in groups for mesh in group]
    count = sum(bool(m.idx) for m in surfaces)
    with pathlib.Path(path).open("wb") as f:
        f.write(struct.pack("<II", 0x334B4344, count))
        for k, m in enumerate(surfaces):
            if m.idx:
                m.export(f, k)


def box(p, d, c, mat=WOOD, r=0.015, grain=None, seed=None):
    """Convex beam with a full chamfer, consistent texture across all 6 faces."""
    mesh = meshes[mat]
    v = mesh.vertex
    a, b, h = (s * 0.5 for s in d)
    r = min(a * 0.77, b * 0.77, h * 0.77, r)
    axis = grain if grain is not None else d.index(max(d))
    if seed is None:
        seed = (rr(0, 1), rr(0, 1))

    def vert(x, n, k=1.0):
        return v(
            add(p, x),
            n,
            shade(c, k),
            x[axis] * 0.34 + seed[0],
            (x[(axis + 1) % 3] + x[(axis + 2) % 3]) * 0.64 + seed[1],
        )

    if not r:
        for axis1 in range(3):
            for s in [-1, 1]:
                n = scale((X, Y, Z)[axis1], s)
                out = []
                for i, j in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
                    q = [0, 0, 0]
                    q[axis1] = s
                    q[(axis1 + 1) % 3] = i
                    q[(axis1 + 2) % 3] = j
                    x = (a * q[0], b * q[1], h * q[2])
                    out.append(vert(x, n))
                mesh.quad(*out)
        return
    # One chamfer, normals tilted near the chamfer to soften edges.
    f = {}
    for i in [-1, 1]:
        for j in [-1, 1]:
            for k in [-1, 1]:
                q = (i, j, k)
                for axis1 in range(3):
                    n = [i * 0.09, j * 0.09, k * 0.09]
                    n[axis1] = q[axis1]
                    x = [i * (a - r), j * (b - r), k * (h - r)]
                    x[axis1] += r * q[axis1]
                    f[i, j, k, axis1] = vert(x, norm(n), 1.018)
                mesh.tri(f[i, j, k, 0], f[i, j, k, 1], f[i, j, k, 2])
    for axis1 in range(3):
        for s in [-1, 1]:
            out = []
            for i, j in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
                q = [0, 0, 0]
                q[axis1] = s
                q[(axis1 + 1) % 3] = i
                q[(axis1 + 2) % 3] = j
                out.append(f[*q, axis1])
            mesh.quad(*out)
            for u in [-1, 1]:
                q = [0, 0, 0]
                q[axis1] = s
                q[(axis1 + 1) % 3] = u
                q[(axis1 + 2) % 3] = -1
                o = [f[*q, axis1], f[*q, (axis1 + 1) % 3]]
                q[(axis1 + 2) % 3] = 1
                mesh.quad(*o, f[*q, (axis1 + 1) % 3], f[*q, axis1])


def beam(a, b, dx, dz, c, mat=WOOD, r=0.014):
    with place(mix(a, b, 0.5), basis(sub(b, a))):
        box(O, (dx, length(sub(b, a)), dz), c, mat, r, 1)


def turn(p, profile, c, mat=ALLOY, N=16, caps=True, sc=(1.0, 1.0), slope_shading=False):
    # Axisymmetrical profile as pairs of height and radius.
    m = meshes[mat]
    v = m.vertex
    u0, v0 = rr(0, 1), rr(0, 1)
    y0, yp = profile[0][0], profile[-1][0]
    if caps:
        profile = [(y0, 0.0), *profile, (yp, 0.0)]
    last = []
    for j, pair in enumerate(profile):
        y, r = pair[:2]
        coef = pair[2] if len(pair) > 2 else 1.0
        a = profile[max(j - 1, 0)]
        b = profile[min(j + 1, len(profile) - 1)]
        dy1 = y - a[0]
        dy2 = b[0] - y
        dr1 = r - a[1]
        dr2 = b[1] - r
        k1 = max(1.0e-8, sqrt(dy1 * dy1 + dr1 * dr1))
        k2 = max(1.0e-8, sqrt(dy2 * dy2 + dr2 * dr2))
        rows = []
        if caps and j in (1, len(profile) - 2) and not slope_shading:
            rows = (
                [(0, -dr1 / k1), (dy2 / k2, -dr2 / k2)] if j == 1 else [(dy1 / k1, -dr1 / k1), (0, -dr2 / k2)]
            )
        else:
            rows = [(dy1 / k1 + dy2 / k2, -dr1 / k1 - dr2 / k2)]
        for u, t in rows:
            row = []
            for i in range(N + 1):
                ang = tau * i / N
                cs = cos(ang)
                sn = sin(ang)
                x = (sc[0] * r * cs, y, sc[1] * r * sn)
                n = norm((u * cs / sc[0], t, u * sn / sc[1]))
                color = shade(c, coef)
                if mat == POT:
                    row.append(
                        v(
                            add(p, x),
                            n,
                            color,
                            (y - y0) / max(0.00001, yp - y0) * 0.836,
                            i / N,
                            round(v0 * 255),
                        )
                    )
                else:
                    row.append(v(add(p, x), n, color, y * 0.36 + u0, i / N))
            if last:
                m.connect(last, row)
            last = row


def cyl(a, b, r, c, mat=ALLOY, N=12):
    with place(a, basis(sub(b, a))):
        turn(O, [(0.0, r), (length(sub(b, a)), r)], c, mat, N)


def ell(p, d, c, mat=PLAIN, N=12, H=8, grad=0.0):
    m = meshes[mat]
    last = []
    for i in range(H + 1):
        a = pi * i / H
        y = -cos(a)
        r = sin(a)
        row = []
        for j in range(N + 1):
            x = r * cos(tau * j / N)
            z = r * sin(tau * j / N)
            n = norm((x / d[0], y / d[1], z / d[2]))
            q = add(p, (x * d[0], y * d[1], z * d[2]))
            row.append(m.vertex(q, n, shade(c, 1.0 - grad * (1.0 - i / H)), j / N, i / H))
        if last:
            m.connect(last, row)
        last = row


def tube(points, r, c, mat=ALLOY, N=8, uvscale=1.0, closed=False):
    m = meshes[mat]
    last = []
    run = 0.0
    x = None
    for i, p in enumerate(points):
        if i:
            run += length(sub(p, points[i - 1]))
        prev = points[i - 1] if i else (points[-2] if closed else p)
        nxt = points[i + 1] if i + 1 < len(points) else (points[1] if closed else p)
        d = norm(sub(nxt, prev))
        if x is None:
            x = basis(d)[0]
        z = norm(cross(x, d))
        x = cross(d, z)
        row = []
        for k in range(N + 1):
            a = tau * k / N
            n = add(scale(x, cos(a)), scale(z, sin(a)))
            pt = madd(p, n, r if type(r) != list else r[i])
            row.append(m.vertex(pt, n, c, run * uvscale, k / N))
        if last:
            m.connect(last, row)
        last = row


def hoop(center, r, t, c, mat=ALLOY, N=16, h=6):
    tube(
        [add(center, (r * cos(i * tau / N), 0.0, r * sin(i * tau / N))) for i in range(N + 1)],
        t,
        c,
        mat,
        h,
        closed=True,
    )


def rounded(p, d, c, mat=ENAMEL, r=0.055, b=0.016, N=4):
    """Y-up soft case with independent plan-view corner and rolled edge radii."""
    x, y, z = (s * 0.5 for s in d)
    r = min(x, z, r)
    b = min(b, y * 0.995, r * 0.995)
    v = meshes[mat]
    seed = rr(0.0, 1.0)
    dirs = [(x - r, z - r), (-x + r, z - r), (-x + r, -z + r), (x - r, -z + r)]
    prev = []
    stations = [
        (-y, b, -1.0, 0.0),
        (-y + 0.2929 * b, b * 0.2929, -0.7071, 0.7071),
        (-y + b, 0.0, -0.12, 0.993),
        (y - b, 0.0, 0.12, 0.993),
        (y - b * 0.2929, b * 0.2929, 0.7071, 0.7071),
        (y, b, 1.0, 0.0),
    ]
    for h, inset, ny, w in stations:
        points = []
        for j, (a, t) in enumerate(dirs):
            for k in range(N + 1):
                an = pi * 0.5 * (j + k / N)
                cs, sn = cos(an), sin(an)
                u = a + (r - inset) * cs
                f = t + (r - inset) * sn
                pt = add(p, (u, h, f))
                n = (cs * w, ny, sn * w)
                points.append(v.vertex(pt, n, c, (u + h * 0.31) * 0.6 + seed, (f + h * 0.23) * 0.6))
        points.append(points[0])
        if prev:
            v.connect(prev, points)
        if abs(ny) > 0.999:
            mid = v.vertex(add(p, (0.0, h, 0.0)), (0.0, ny, 0.0), c, h * 0.186 + seed, h * 0.138)
            for i in range(1, len(points)):
                v.tri(mid, points[i - 1], points[i])
        prev = points
