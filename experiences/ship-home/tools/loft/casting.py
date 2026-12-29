# SPDX-License-Identifier: GPL-3.0-or-later
"""Metres, Y up. All sections are cast in the same watch coordinates."""
from math import atan2, cos, pi, sin, sqrt, tau
from forge import (O, X, Y, Z, add, batch, beam, box, cross, cyl, dot, ell, hoop,
                   length, madd, meshes, mix, norm, pitch, place, roll, rounded,
                   scale, shade, sub, tube, turn, xv, yaw)

# One physical finish per patch, grouped into a single opaque stream per bay.
# Slot nine is reserved by Lantern for crystal. Our pressure seal is separate.
(WOOD, METAL, PAINT, CLOTH, HOT, LEAF, HOUSE, BLACK, NICKEL, CLEAR, FLAG,
 OPAL, DECK, TRACK, RELIEF, POINTER, IRIS, LATCH, METER, BEACON, WORK,
 RUNNER, BRAKE, TIDE, SHELL) = range(25)
INK, MOSS, SEA = "212636", "2f4950", "27605d"
SOOT, TAR, GUN = "141922", "35262b", "54596a"
CEDAR, HONEY, OAK = "914937", "dc844b", "68342c"
BRASS, COPPER, SUN, GOLD = "d48c4c", "bc6242", "ffe7a5", "ffd178"
WHITE, PEARL, MINT, JADE = "fff6db", "ded0ae", "7effe1", "5ba495"
RED, SILVER, ROPE = "d44933", "acbfc3", "d5ab76"
SIDES = (-1, 1)
FAMILIES = ("prism", "cinder", "sounding")


def slab(p, d, c, mat=PAINT):
    box(p, d, c, mat, 0)


def rod(a, b, r, c=BRASS, mat=METAL, n=8):
    cyl(a, b, r, c, mat, n)


def bar(a, b, w, h, c=BRASS, mat=METAL):
    beam(a, b, w, h, c, mat, 0)


def disk(p, r, h, c, mat=METAL, n=16):
    """Lens or coin pointing +Z, p at its back."""
    with place(p, pitch(pi/2)):
        turn(O, [(0, r), (h, r)], c, mat, n)


def rim(p, r, t, c=BRASS, mat=METAL, n=24, k=5):
    with place(p, pitch(pi/2)):
        hoop(O, r, t, c, mat, n, k)


def arc(p, r, start, end, steps):
    return [add(p, (r*cos(t), r*sin(t), 0))
            for t in (start+(end-start)*i/steps for i in range(steps+1))]


def spun(p, width, height, c, mat=METAL, n=16):
    turn(p, [(0, width*.85), (height*.16, width), (height*.83, width),
             (height, width*.86)], c, mat, n)


def band(path, width, depth, c, mat=METAL):
    """Closed rectangular rolled stock along an XY centre line, mitred joins.
    A shared row keeps long, curved vaults inexpensive and catches edge light.
    """
    mesh = meshes[mat]
    advance = 0.
    prev = None
    for i, p in enumerate(path):
        if i:
            advance += length(sub(p,path[i-1]))
        a = norm(sub(p,path[i-1])) if i else norm(sub(path[1],p))
        b = norm(sub(path[i+1],p)) if i+1<len(path) else a
        tangent = norm(add(a,b))
        n = cross(tangent,Z)
        spread = min(1.72,1./max(.1,dot(tangent,b)))
        section = []
        for u,v in ((1,1),(-1,1),(-1,-1),(1,-1)):
            section.append(madd(madd(p,n,u*spread*width*.5),Z,v*depth*.5))
        row = []
        for j, normal in enumerate((Z,scale(n,-1),scale(Z,-1),n)):
            for k in range(2):
                row.append(mesh.vertex(section[(j+k)%4],normal,c,advance*.41,k*.29))
            if prev:
                s = j*2
                mesh.quad(prev[s],prev[s+1],row[s+1],row[s])
        if i in (0,len(path)-1):
            f = -1 if not i else 1
            mesh.quad(*(mesh.vertex(pt,scale(tangent,f),c,j%2,j//2)
                        for j,pt in enumerate(section)))
        prev = row


def ray(p, size, c, mat=METAL, spokes=4):
    """Compass rose stamped in a plate. Tangible raised centre and deep cuts."""
    m = meshes[mat]
    mid = madd(p,Z,size*.12)
    loop = [add(p,scale((cos(a*pi/spokes),sin(a*pi/spokes),0),
                 size*(.245 if a%2 else 1.))) for a in range(spokes*2)]
    for a,b in zip(loop,loop[1:]+loop[:1]):
        n = norm(cross(sub(a,mid),sub(b,mid)))
        m.tri(m.vertex(mid,n,c,.5,.5),m.vertex(a,n,c,0,0),m.vertex(b,n,c,1,0))


def rivets(xs, y, z, radius=.024, paint=BRASS):
    for x in xs:
        disk((x,y,z),radius,.013,paint,METAL,6)


def globe(p, r, c=SUN, mat=HOT):
    ell(p,(r,r,r),c,mat,10,5)


def repeat_arc(p, count, radius, size, c=GOLD, mat=METAL):
    for i in range(count):
        with place(p,roll(tau*i/count)):
            slab((0,radius,0),size,c,mat)
