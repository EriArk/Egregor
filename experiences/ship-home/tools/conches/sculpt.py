# SPDX-License-Identifier: GPL-3.0-or-later
"""Millimetre-scale stock for the seven conches. +Y up, +Z towards the beach."""
from array import array
from functools import lru_cache
from math import cos, pi, sin, sqrt, tau
import struct
import sys

SKIN, NACRE, TRIM, LIGHT, INK, SPARK, BIB, SILK, GROOVE, GLASS, JEWEL = range(11)
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)


def add(p, q):
    return (p[0]+q[0], p[1]+q[1], p[2]+q[2])


def sub(p, q):
    return (p[0]-q[0], p[1]-q[1], p[2]-q[2])


def mul(p, k):
    return (p[0]*k, p[1]*k, p[2]*k)


def cross(p, q):
    return (p[1]*q[2]-p[2]*q[1], p[2]*q[0]-p[0]*q[2], p[0]*q[1]-p[1]*q[0])


def unit(p):
    x, y, z = p
    return mul(p, 1./max(.0000001, sqrt(x*x+y*y+z*z)))


def mix(p, q, t):
    return add(mul(p, 1-t), mul(q, t))


def smooth(t):
    t = max(0., min(t, 1.))
    return t*t*(3.-2.*t)


@lru_cache(None)
def rgb(hexcode):
    return tuple(int(hexcode[i:i+2], 16)/255. for i in (0, 2, 4))


def wash(*inks):
    table = [rgb(x) if isinstance(x, str) else x for x in inks]

    def sample(t, _a):
        slot = min(len(table)-2, int(t*(len(table)-1)))
        return mix(table[slot], table[slot+1], t*(len(table)-1)-slot)
    return sample


def spline(points, t):
    """Interpolating cubic. Duplicate the shoulders of the two end knots."""
    i = min(len(points)-2, int(t*(len(points)-1)))
    u = t*(len(points)-1)-i
    b, c = points[i:i+2]
    a, d = points[max(0, i-1)], points[min(i+2, len(points)-1)]
    return add(mix(b, c, smooth(u)),
               mul(sub(mul(sub(c, a), 1.-u), mul(sub(d, b), u)), .5*u*(1.-u)))


def bend(base, tip, lo=.18, hi=.8):
    return lambda t, a: (base, tip, smooth((t-lo)/(hi-lo)))


class Sculpt:
    def __init__(self):
        self.pos, self.norm, self.uv, self.color = (array('f') for _ in range(4))
        self.bones, self.weights = array('i'), array('f')
        self.levels = [array('i') for _ in range(3)]
        # Absolute rest pivots. The runtime subtracts the parent pivot.
        self.pivots = [
            (0, 0, 0), (0, 55, 0), (0, 106, -43), (0, 117, 103),
            (-60, 177, 194), (60, 177, 194), (-60, 177, 194), (60, 177, 194),
            (-80, 202, 114), (80, 202, 114), (-112, 257, 119), (112, 257, 119),
            (-108, 85, 0), (108, 85, 0), (-177, 98, -24), (177, 98, -24),
            (-69, 37, 134), (69, 37, 134),
            (-39, 280, -50), (39, 280, -50), (0, 270, -56), (0, 392, 68),
            (198, 17, 170), (-180, 15, 170), (180, 15, 170)
        ]

    def _vertex(self, pos, normal, uv, pigment, finish, joint):
        self.pos.extend(mul(pos, .001))
        self.norm.extend(normal)
        self.uv.extend(uv)
        self.color.extend((*pigment, finish/16.))
        if isinstance(joint, int):
            joint = (joint, 0, 0.)
        a, b, ratio = joint
        self.bones.extend((a, b, 0, 0))
        self.weights.extend((1.-ratio, ratio, 0., 0.))

    def grid(self, rows, sides, point, ink, finish, joint, *, closed=True, flip=False,
             lod=2, keep=(2, 3), flat=False):
        """Rows run along the growth axis. Keep the end knots in every LOD.
        Each surface ring folds back to vertex zero. UV.y is a continuous
        growth parameter; UV.x is a circumferential sine, without a seam.
        """
        if isinstance(ink, str):
            ink = rgb(ink)
        start = len(self.pos)//3
        width = sides if closed else sides+1
        us = [i/rows for i in range(rows+1)]
        vs = [i*tau/sides if closed else i/sides for i in range(width)]
        surface = [[point(t, a) for a in vs] for t in us]
        for i, t in enumerate(us):
            row = surface[i]
            for j, a in enumerate(vs):
                left, right = (j-1, (j+1) % width) if closed else (max(0, j-1), min(j+1, sides))
                du = sub(surface[min(rows, i+1)][j], surface[max(0, i-1)][j])
                normal = unit(cross(sub(row[right], row[left]), du))
                color = ink(t, a) if callable(ink) else ink
                weights = joint(t, a) if callable(joint) else joint
                self._vertex(row[j], mul(normal, -1.) if flip else normal,
                             (sin(a) if closed else a, t), color, finish, weights)
        for k, layer in enumerate(self.levels[:lod+1]):
            # For gem cuts and frills keep the silhouette even at low detail.
            skip = (1, 2, 4)[k]
            slices = max(keep[0], round(rows/skip)) if rows > keep[0] else rows
            cols = max(keep[1], round(sides/skip)) if sides > keep[1] else sides
            rings = [start+round(i*rows/slices)*width for i in range(slices+1)]
            arc = [round(j*sides/cols) % width for j in range(cols+1)]
            for lo, hi in zip(rings, rings[1:]):
                for left, right in zip(arc, arc[1:]):
                    a, b, c, d = lo+left, hi+left, hi+right, lo+right
                    layer.extend((a, c, b, a, d, c) if flip else (a, b, c, a, c, d))
        # Duplicate shared corners only for genuinely hard-edged crystal cuts.
        if flat:
            tail = self.levels[0][-rows*sides*6:]
            for off in range(0, len(tail), 3):
                a, b, c = tail[off:off+3]
                va, vb, vc = [self.pos[i*3:i*3+3] for i in (a, b, c)]
                n = unit(cross(sub(vc, va), sub(vb, va)))
                for at in (a, b, c):
                    self.levels[0][-len(tail)+off] = len(self.pos)//3
                    off += 1
                    self.pos.extend(self.pos[3*at:3*at+3])
                    self.norm.extend(n)
                    self.uv.extend(self.uv[2*at:2*at+2])
                    self.color.extend(self.color[4*at:4*at+4])
                    self.bones.extend(self.bones[4*at:4*at+4])
                    self.weights.extend(self.weights[4*at:4*at+4])

    def egg(self, center, radii, ink, finish, joint, shape=(6, 10), deform=None, **opts):
        def point(t, a):
            phi = (t-.5)*(pi-.004)
            p = (radii[0]*cos(phi)*cos(a), radii[1]*sin(phi), -radii[2]*cos(phi)*sin(a))
            return add(center, deform(*p) if deform else p)
        self.grid(*shape, point, ink, finish, joint, **opts)

    def pearl(self, center, size, ink, finish, joint, lod=1):
        self.egg(center, (size, size, size), ink, finish, joint, (4, 6), lod=lod)

    def sweep(self, path, radius, ink, finish, joint, shape=(10, 6), axis=X, **opts):
        """Taper a section along a spline or analytic spine with the wide axis
        parallel to 'axis' in each normal plane. Width and thickness are radii.
        """
        spine = path if callable(path) else lambda t: spline(path, t)
        rows, sides = shape
        frames = []
        for i in range(rows+1):
            t = i/rows
            tangent = unit(sub(spine(min(1., t+.001)), spine(max(0., t-.001))))
            v = unit(cross(tangent, axis(t) if callable(axis) else axis))
            u = cross(v, tangent)
            r = radius(t) if callable(radius) else radius
            x, y = r if isinstance(r, tuple) else (r, r)
            frames.append((spine(t), mul(u, x), mul(v, y)))

        def point(t, a):
            p, u, v = frames[round(t*rows)]
            return add(p, add(mul(u, cos(a)), mul(v, sin(a))))
        self.grid(rows, sides, point, ink, finish, joint, **opts)

    def leaf(self, path, width, inks, joint, *, axis=X, thick=.20, vein=None,
             finish=SILK, shape=(10, 8), lod=2):
        gradient = wash(*inks)

        def tint(t, a):
            return mix(gradient(t, a), rgb('ffef9b'), .26*abs(cos(a))**4)

        def section(t):
            h = .025+sin(pi*t)**.76*(1.16-.34*t)
            return (width*h, width*thick*h)
        self.sweep(path, section, tint, finish, joint, shape, axis=axis, lod=lod,
                   keep=(4, 4))
        if vein:
            self.sweep(path, lambda t: .3+width*thick*1.1*sin(pi*t)**.6,
                       vein, TRIM, joint, (shape[0], 5), axis=axis, lod=min(lod, 1))

    def dump(self, path):
        with open(path, 'wb') as f:
            f.write(struct.pack('<6I', 0x43484f31, len(self.pivots), len(self.pos)//3,
                                *(len(level) for level in self.levels)))
            pivots = array('f', (v*.001 for p in self.pivots for v in p))
            for values in (pivots, self.pos, self.norm, self.uv, self.color,
                           self.bones, self.weights, *self.levels):
                if sys.byteorder == 'big':
                    values.byteswap()
                values.tofile(f)
