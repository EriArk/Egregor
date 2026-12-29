# SPDX-License-Identifier: GPL-3.0-or-later
"""Lantern shop joinery. X runs across the passage, Z back towards the door."""
from math import sqrt, hypot, atan2
from forge import X, madd, sub, scale, cross, dot, length
from joinery_mill import *
from loft import inlay

SKYLIGHT = 12
MILK, BONE, LIME = 'fff4d1','eed6af','9cc442'
PINE, LACQUER, COCOA = 'e7ad6d','62412d','482931'
SLATE, GUN, STEEL, NICKEL = '556278','253443','8196a2','bdd0d0'
SEA, LAGOON, ICE, FOAM = '296570','2295a4','89eded','d5f5ec'
SAGE, NEEDLE, POMELO = '73ad60','21604d','f09136'
WINE, BERRY, ROSE, SAFFRON = '852c45','c74569','f39992','ea9823'
LAPIS, LILAC, BALTIC = '3b5992','a397ea','233354'
BAY, BACK, WIDTH = 1.225, -4.213, 3.76


def leaf_face(points, n, c, finish=PLAIN):
    """Planar polygon. Grain follows the two dominant axes of the panel."""
    m = meshes[finish]
    normal = norm(n)
    assert dot(normal,normal)>.99
    u,v = (X,Z) if abs(normal[1])>.7 else ((Z,Y) if abs(normal[0])>.7 else (X,Y))
    loop = [m.vertex(p,normal,c,dot(p,u)*.47,dot(p,v)*.47) for p in points]
    for i in range(2,len(loop)):
        m.tri(loop[0],loop[i-1],loop[i])


def strip(a,b,width,depth,col,mat=WOOD):
    beam(a,b,width,depth,col,mat,0)


def arc(center,radius,rise,n,start=0.,stop=pi):
    return [add(center,(radius*cos(a),rise*sin(a),0))
            for a in (start+(stop-start)*i/n for i in range(n+1))]


def bow(path,w,d,c,mat=WOOD):
    """Laminated bend following a continuous XY arch. Depth lies along Z."""
    m = meshes[mat]
    prev = None
    u = 0.
    for j,v in enumerate(path):
        before = path[max(0,j-1)]
        after = path[min(len(path)-1,j+1)]
        tangent = norm(sub(after,before))
        side = (-tangent[1],tangent[0],0)
        if j:
            u += length(sub(v,before))
        row = []
        for sx,sz in [(-1,-1),(1,-1),(1,1),(-1,1)]:
            pt = madd(madd(v,side,sx*.5*w),Z,sz*.5*d)
            nx = scale(side,sx)
            nz = scale(Z,sz)
            for flat in ((sx*sz<0),(sx*sz>0)):
                n = norm(madd(nz,nx,.075) if flat else madd(nx,nz,.075))
                row.append(m.vertex(pt,n,c,u*.61,(sx*w+sz*d)*.5))
        if prev:
            m.connect(prev+[prev[0]],row+[row[0]])
        if j in (0,len(path)-1):
            leaf_face([madd(madd(v,side,sx*w*.5),Z,sz*d*.5)
                       for sx,sz in [(-1,-1),(1,-1),(1,1),(-1,1)]],
                      scale(tangent,-1 if j==0 else 1),c,mat)
        prev = row


def pipework(path,r,c=BRASS,finish=ALLOY,n=7):
    tube(path,r,c,finish,n)


def garland(p,q,sag,n,drift=0.):
    return [add(mix(p,q,t),(0.,-4.*t*(1.-t)*sag,drift*sin(pi*t))) for t in (i/n for i in range(n+1))]


def peg(p,r,c=BRASS,finish=ALLOY):
    disc(p,r,c,finish,r*.4,9)
