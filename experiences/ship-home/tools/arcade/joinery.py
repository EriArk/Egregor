# SPDX-License-Identifier: GPL-3.0-or-later
"""Covered walk. Coordinates in metres, floor y=0, double doors to the south."""
from math import cos, pi, sin, tau
from forge import Z, box, cross, meshes, norm, place, roll, sub, turn, yaw
from casting import METAL, PAINT, band

# Lantern combines solid finishes into one surface, with the tag in COLOR.a.
# Keep slot 9 vacant (the packer's optically clear stream).
(WOOD, METAL, PAINT, CLOTH, HOT, LEAF, HOUSE, PLASTER, STONE, CLEAR, TRIM,
 OPAL, TILE, SCENE, FAN, SKY, POINTER, BOB, WHEEL, PINION, CANE,
 SIGNAL, SIGNAL_1, SIGNAL_2, SHADE, SHADE_1, SHADE_2, PENNANT, BADGE) = range(29)
OAK, FIR, CEDAR, HONEY = "5f332e", "402635", "9d5033", "dc8b4a"
IRON, INK, SEA, LAKE = "252433", "202839", "235054", "227675"
SOAP, CREAM, LINEN = "fffdf0", "ffdea2", "eed7b3"
COPPER, BRASS, GOLD, SUN = "ba6543", "da914e", "ffc666", "ffeeb2"
MINT, RED, PEAR, TERRACOTTA = "96ffe5", "d54738", "cfe262", "c95b3b"
LIME, GRASS, PINE = "dfff86", "80bf67", "266453"
SIDES = (-1, 1)
BAYS = (((-4,0,.10), pi/2), ((0,0,-3.35),0), ((4,0,.10),-pi/2))
STYLES = ("terrace","basin","estuary")
LAYOUTS = ("gallery","mews","elbow")


def bay(slot):
    point, angle = BAYS[slot]
    return place(point,yaw(angle))


def rose(centre, radius, count=16, offset=0):
    x,y,z = centre
    return [(x+radius*cos(i*tau/count+offset), y+radius*sin(i*tau/count+offset),z)
            for i in range(count)]


def ellipse(x,y,z,w,h,n,start=0,end=pi):
    return [(x+w*cos(a), y+h*sin(a), z) for a in
            (start+(end-start)*i/n for i in range(n+1))]


def tablet(points, c, mat=PAINT, normal=Z):
    """Flat insert in the plane of an opening. Convex or a triangle fan."""
    mesh = meshes[mat]
    ids = [mesh.vertex(p,normal,c,p[0]*.46+p[2]*.19,p[1]*.46) for p in points]
    for i in range(2,len(ids)):
        mesh.tri(ids[0],ids[i-1],ids[i])


def plaque(p,w,h,c,mat=PAINT):
    x,y,z = p
    tablet([(x-w/2,y-h/2,z),(x+w/2,y-h/2,z),(x+w/2,y+h/2,z),(x-w/2,y+h/2,z)],c,mat)


def sheet(path0,path1,c,mat=PAINT,normal=Z):
    m = meshes[mat]
    for i,(p,q) in enumerate(zip(path0,path1)):
        u = i/(len(path0)-1)
        pair = [m.vertex(pt,normal,c,u,k) for k,pt in enumerate((p,q))]
        if i:
            m.quad(prev[0],pair[0],pair[1],prev[1])
        prev = pair


def petal(p,angle,w,h,c,mat=PAINT,bulge=.022):
    """Hammered hollow ornament, from the stem to the point along +Y."""
    with place(p,roll(angle)):
        ridge = (0,h*.42,bulge)
        edge = [(0,0,0),(w*.74,h*.19,0),(w,h*.49,0),(0,h,0),
                (-w,h*.49,0),(-w*.74,h*.19,0)]
        for a,b in zip(edge,edge[1:]+edge[:1]):
            n = norm(cross(sub(a,ridge),sub(b,ridge)))
            tablet([ridge,a,b],c,mat,n)


def star(p,r,c=GOLD,mat=METAL,count=6):
    for i in range(count):
        petal(p,tau*i/count,r*(.19 if count<8 else .13),r,c,mat,min(.027,r*.19))


def seat(p,levels,c=BRASS,mat=METAL,n=12):
    turn(p,levels,c,mat,n,caps=False)


def edge(points,w,c=BRASS,mat=METAL):
    # Narrow glass leading. Use the same cross section on a curved and straight cut.
    band(points,w,w*.78,c,mat)


def candle(p,scale_y=1.,radius=.106):
    """Small pressed glass lamp in a spun brass cup."""
    x,y,z = p
    for s in SIDES:
        turn((x,y+s*scale_y*.161,z),[(-.032,radius*.94),(.032,radius*.94)],BRASS,METAL,8)
    seat(p,[(-.15*scale_y,radius*.82),(-.07*scale_y,radius),(.07*scale_y,radius),
            (.15*scale_y,radius*.82)],SUN,HOT,10)
    for s in SIDES:
        box((x+s*radius*.76,y,z+radius*.56),(.015,scale_y*.31,.016),COPPER,METAL,0)
