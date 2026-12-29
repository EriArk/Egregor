# SPDX-License-Identifier: GPL-3.0-or-later
"""Lantern joinery for the three outboard machine shops. Y up, metres.

A row of sockets is viewed from the transfer deck (-X). Never generate
textures or triangles during play. Level 0 is the quay, 1 the fly-by,
2 the very small silhouette on the other side of the approach.
"""
from joinery import *

GLASS_INK = 12
PILOT = 13
SLOW_HAND = 14
SPIN_X = 16
SPIN_Y = 32
MIDNIGHT = "192640"
SLATE = "384b66"
SEA = "4cbdb5"
HONEY = "ffad52"
LINEN = "f6e7c6"
AMETHYST = "9782e5"


def race(p, radius, w, h, col, mat=ALLOY, n=24, arc=tau, start=0.):
    """Square section, used for bright piping and the two cruise levels."""
    with place(p):
        a, b = w * .5, h * .5
        ring(radius, [(-a,-b), (a,-b), (a,b), (-a,b)], col, mat, n, start, start+arc)


def stripe(p, r, h, c, mat=LIT, n=16):
    turn(p, [(-.5*h,r), (.5*h,r)], c, mat, n, False)


def line(path, w, c, mat=ALLOY, n=6):
    tube(path, w, c, mat, n)


def cubic(a, b, c, d, steps):
    return [mix(mix(mix(a,b,t),mix(b,c,t),t),mix(mix(b,c,t),mix(c,d,t),t),t)
            for t in (i/steps for i in range(steps+1))]


def blade(rails, col, mat=ENAMEL, bevel=.26):
    """Loft a tapered, curved, eight-facet blade along a rail in YZ.

    Each station is (x,y,z, half depth, half width, optional tint).
    The broad faces can be bowed independently of the edge lips.
    """
    m = meshes[mat]
    last = []
    for i, row in enumerate(rails):
        a = rails[max(i-1,0)]
        b = rails[min(i+1,len(rails)-1)]
        side = norm((0., a[2]-b[2], b[1]-a[1]))
        face = norm(cross(side, sub(b,a)))
        center = row[:3]
        r, w = row[3:5]
        lip = bevel*min(r,w)
        colour = shade(col,row[5] if len(row)>5 else 1.)
        outline = []
        for sx, sy in SIDES_PAIRS:
            for flat in (sx*sy > 0, sx*sy < 0):
                u, v = (r,w-lip) if flat else (r-lip,w)
                q = madd(madd(center,face,sx*u),side,sy*v)
                normal = norm(add(scale(face,sx*(1 if flat else .25)),scale(side,sy*(.25 if flat else 1))))
                outline.append(m.vertex(q,normal,colour,0.,0.))
        if last:
            m.connect(last+[last[0]],outline+[outline[0]])
        if i in (0,len(rails)-1):
            normal = scale(norm(sub(b,a)), -1 if i==0 else 1)
            mid = m.vertex(center,normal,colour,0.,0.)
            for j, pt in enumerate(outline):
                m.tri(mid,outline[j-1],pt)
        last = outline


SIDES_PAIRS = ((-1,-1),(1,-1),(1,1),(-1,1))


@contextmanager
def rotor(axis, pivot):
    """Bake global shaft centres into UV, reserving two bits of the finish byte.

    Only the contents rotate. The fixed bearing, truss and fluid connections
    are in the same draw. UV uses absolute hub coordinates even for subparts.
    """
    import forge
    center = add(forge.T, xv(forge.M, pivot))
    uv = (center[1],center[2]) if axis == SPIN_X else (center[0],center[2])
    group = [Mesh() for _ in range(16)]
    with batch(group):
        yield
    for k, src in enumerate(group):
        if src.idx:
            dst = meshes[axis+k]
            base = len(dst.pos)//3
            dst.pos.extend(src.pos)
            dst.nrm.extend(src.nrm)
            dst.col.extend(src.col)
            dst.uv.extend(uv*(len(src.pos)//3))
            dst.idx.extend(base+j for j in src.idx)


def lantern(p, radius, colour, level):
    """On a socket, with two cap rings, a coloured Fresnel lens and finial."""
    n = (10,8,6)[level]
    r = radius
    with place(p):
        if level < 2:
            turn(O,[(-1.3*r,.75*r),(-.61*r,1.21*r),(-.27*r,r)],GOLD,ALLOY,n)
            cyl((0,-.41*r,0),(0,1.26*r,0),r,colour,PILOT,n)
            turn(O,[(1.12*r,1.12*r),(1.43*r,r),(2.16*r,.15*r)],COPPER,ALLOY,n)
        else:
            turn(O,[(-r,.79*r),(0,1.39*r),(1.97*r,.25*r)],colour,LIT,5)
        if level == 0:
            for i in range(4):
                with place(O,yaw(tau*i/4)):
                    beam((0,-.48*r,r),(0,1.21*r,r),.13*r,.16*r,BRONZE,ALLOY,0)
            stripe((0,.61*r,0),r*1.05,r*.16,IVORY,LIT,n)
