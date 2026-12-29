# SPDX-License-Identifier: GPL-3.0-or-later
"""Common castings for the water clock. +Y up, dials face +Z, in metres."""
import json
from math import atan2, hypot
from joinery import *

# Use the original Lantern material slots for light baking. GLAZE is the
# regional enamel. Alloy, tile and cedar are overlaid with the quay's grain.
COPPER, GOLD, SUN, MILK = "d68650", "f1bb67", "ffbc56", "fff1c7"
BLUE, INK, SLATE, IRON = "224456", "102037", "344760", "192c3b"
MOSS, PATINA, RIME, TEAL = "306763", "358885", "a7e9de", "165858"
CHERRY, IVY, JADE, PLUM = "de5641", "52b889", "59edcd", "67374f"
LIME, PALE, STAR, MIST = "a5ed7d", "d7c098", "ffdf91", "7feaff"
TILE, DYE = FLOOR, COAT
CORE, LAW, LINK, GLOBE, SEAL, STREAM, CLUE, RIVER = range(12,20)
PIN = pitch(pi*.5)
FRONT = pitch(-pi*.5)
HALL = (0, 0, -3.75)
SUN_AT = (0, 8.32, -10.36)
AXIS = .145
FACE = (0, 2.23, -6.19)
CROWN = 6.26
BOTTOM, TOP = -10., 2.50
BERTH, RETURN, RAMP = 4.91, 7.80, 11.22
END, LIP = -12.93, -5.73
DECK, DOOR = 6.35, 10.52
BRIDGE = 5.42
HATCH = 3.65
GAP = .86
LANDINGS = [(0., 7.), (-3.65, -3.75), (2.8, -3.85), (4.9, .35)]


def bar(a,b,w,d,c=GOLD,m=ALLOY):
    if length(sub(b,a)) > .0001:
        beam(a,b,w,d,c,m,0)


def billet(p,size,c=GOLD,m=ALLOY):
    box(p,size,c,m,0)


def rib(r, y, w, h, c=GOLD,m=ALLOY,n=36,start=0.,end=tau):
    a,b=w*.5,h*.5
    ring(r,[(-a,y-b),(a,y-b),(a,y+b),(-a,y+b)],c,m,n,start,end)


def race(r,z,w,h,c=GOLD,m=ALLOY,n=36,start=0.,end=tau):
    """Circular section about Z. 0 at top, positive clockwise."""
    with place(O,FRONT):
        rib(r,-z,w,h,c,m,n,start,end)


def point(r,a,z=0.):
    return sin(a)*r,cos(a)*r,z


def circular(r,start,end,n,z=0.):
    return [point(r,start+(end-start)*i/n,z) for i in range(n+1)]


def face(a,b,c,d,normal,tone,finish=ALLOY):
    mesh = meshes[finish]
    mesh.quad(*[mesh.vertex(p,normal,tone,u,v) for p,(u,v) in zip((a,b,c,d),((0,0),(1,0),(1,1),(0,1)))])


def relief(points,z,depth,c,mat=ALLOY):
    """Small convex cast silhouette with flat facings and shadowed edges."""
    mesh=meshes[mat]
    for side in (-1,1):
        row=[mesh.vertex((x,y,z+side*depth*.5),(0,0,side),c,x,y) for x,y in points]
        for j in range(1,len(row)-1):
            mesh.tri(row[0],row[j],row[j+1])
    area=sum(x*points[(i+1)%len(points)][1]-y*points[(i+1)%len(points)][0]
             for i,(x,y) in enumerate(points))
    for i,(x,y) in enumerate(points):
        xx,yy=points[i-1]
        h=z-depth*.5
        n=norm((y-yy,xx-x,0))
        face((xx,yy,h),(x,y,h),(x,y,h+depth),(xx,yy,h+depth),
             scale(n,1 if area>0 else -1),shade(c,.78),mat)


def foil(p,w,h,tip=GOLD,c=BRONZE,m=ALLOY,angle=0.):
    """A ridged acanthus leaf or compass needle, folded along its long axis."""
    with place(p,roll(angle)):
        g=meshes[m]
        mid=(0,h*.39,w*.31)
        for s in SIDES:
            q=(w*s,h*.34,0)
            for i,k in enumerate((O,(0,h,0))):
                n=norm(cross(sub(q,k),sub(mid,k)))
                if n[2]<0:
                    n=scale(n,-1)
                g.tri(*[g.vertex(t,n,shade(tip if s>0 else c,1 if i else .83),t[0],t[1])
                        for t in (k,q,mid)])


def ripple(p,w,h,c=MILK,mat=LIT):
    """Rising triple wave found on the public water gauges."""
    with place(p):
        for j in (-1,0,1):
            tube([(w*(i/8.-.5),h*(.30*j+.098*sin(i*pi/4)),0) for i in range(9)],
                 .041*h,c,mat,4)


def seal(p,r):
    """A reused island mark. UVs sample one cell of the pad stamp sheet."""
    with place(p):
        disc(O,r,GOLD,ALLOY,.058,16)
        g=meshes[SEAL]
        middle=g.vertex((0,0,.011),Z,INK,.5,.5)
        rim=[]
        for i in range(17):
            x,y,_=point(.47,i*tau/16)
            rim.append(g.vertex((x*1.91*r,y*1.91*r,.011),Z,INK,.5+x,.5-y))
        for i in range(16):
            g.tri(middle,rim[i],rim[i+1])


def sweep(points,r,c=COPPER,m=ALLOY,n=8):
    """Pipe with flanged ends and connecting rings at its sockets."""
    tube(points,r,c,m,n)
    for a,b in ((points[0],points[1]),(points[-1],points[-2])):
        unit=norm(sub(b,a))
        cyl(a,madd(a,unit,1.19*r),r*1.34,BRONZE,ALLOY,n)
        cyl(madd(a,unit,r),madd(a,unit,1.28*r),1.39*r,GOLD,ALLOY,n)


class Part:
    """Aggregate finishes per joint. Store a matching low-poly walk liner."""
    def __init__(self,dst,key):
        self.key=key
        self.dst=pathlib.Path(dst)
        self.pieces=[Mesh() for _ in range(RIVER+1)]
        self.job=batch(self.pieces)
        self.floors=[]
        self.stops=[]
        self.blocks=[]

    def __enter__(self):
        rand.seed("Copper Gardens/Drive/v1/"+self.key)
        self.job.__enter__()
        return self

    def __exit__(self,*errors):
        self.job.__exit__(*errors)
        if errors[0] is not None:
            return
        vertices=sum(len(m.pos)//3 for m in self.pieces)
        tris=sum(len(m.idx)//3 for m in self.pieces)
        assert 0<vertices<63000 and tris>0,(self.key,vertices,tris)
        print(f"{self.key:14s} {vertices:6d} vertices {tris:6d} triangles",flush=True)
        save(self.dst/(self.key+".bin"),[self.pieces])
        if self.floors:
            meta=dict(floors=self.floors,stops=self.stops,blocks=self.blocks)
            (self.dst/(self.key+".json")).write_text(json.dumps(meta,separators=(",",":")))

    def walk(self,x0,x1,z0,z1,y0=0.,y1=0.):
        self.floors.extend((min(x0,x1),max(x0,x1),z0,z1,y0,y1))

    def stop(self,a,b,h=4.4):
        self.stops.extend((*a,*b,h))

    def block(self,p,size):
        self.blocks.extend((*p,*size))
