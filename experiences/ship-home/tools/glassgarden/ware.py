# SPDX-License-Identifier: GPL-3.0-or-later
"""Wood, fired clay, wire and plant forms on the Pier 03 forge. Y-up metres."""
from math import pi, tau, cos, sin, sqrt, isfinite
from pathlib import Path
from random import Random
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "pier03" / "wharf"))
import forge as f

# Vertex alpha packs one finish and one mechanism. The support is static.
WOOD, BRASS, GLAZE, CLOTH, STONE, LEAF, LIGHT, PETAL = range(8)
WATER, GEM, SIGNAL, FRUIT, LOAM, PAINT, SEED, IRON = range(8,16)
WEST, EAST, BELL, SPRAY, WHEEL, NEEDLE, PRESS, GRAFT, SLEEVE, START, TRAY, CREEPER, ROOT, VENT, TANK = (16*i for i in range(1,16))
# The two transparent passes have their own finishes.
PANE, DRIP, SHAFT, DEW, HALO = range(5)

BRONZE, COPPER, HONEY, GOLD = "8e472f", "da7240", "e59342", "ffd177"
OAK, BARK, BIRCH, WALNUT = "b2693f", "824128", "e9ac65", "512731"
INK, SALT, CREAM, PAPER = "162a38", "b8d3cc", "ffe6b2", "fff5d4"
SLATE, LAGOON, TEAL, MINT = "2a4351", "124649", "147872", "65e6bb"
JADE, LIME, PEACH, POPPY = "1c9668", "c7f368", "ff9760", "ea4233"
ICE, BLUE, PLUM, BERRY = "c4ffee", "2b75a3", "522240", "bd2f43"
SIDES=(-1,1)
BIOMES=("orchard","autumn","reed","fen","steppe","prism","ember")
STYLES=("terrace","estuary","basin")
BULB=(1.08,0.,-.035)
BED=(-.855,.844,-.370)
PRIMER=(-.405,.882,-.380)


def tint(c,d,k):
    rgb = f.rgb(c) if isinstance(c,str) else c
    dye = f.rgb(d) if isinstance(d,str) else d
    return tuple(round(x) for x in f.mix(rgb,dye,k))


def curve(points,steps=3):
    """Piecewise Hermite centreline, passing through every tied point."""
    out = []
    for i in range(len(points)-1):
        a,b,c,d=points[max(i-1,0)],points[i],points[i+1],points[min(i+2,len(points)-1)]
        for j in range(steps):
            t=j/steps
            tangent=f.sub(f.scale(f.sub(c,a),1.-t),f.scale(f.sub(d,b),t))
            out.append(f.madd(f.mix(b,c,t*t*(3.-2.*t)),tangent,.5*t*(1.-t)))
    return out+[points[-1]]


def wire(points,r,c=GOLD,m=BRASS,n=6,steps=1):
    f.tube(curve(points,steps) if steps>1 else points,r,c,m,n)


def loop(points,r,c=GOLD,m=BRASS,n=6):
    f.tube(points+[points[0]],r,c,m,n,closed=True)


def collar(p,axis,r,width,c=GOLD,m=BRASS,n=16,cuts=5):
    with f.place(p,f.basis(axis)):
        f.hoop(f.O,r,width,c,m,n,cuts)


def pin(p,axis,r,depth,c=GOLD,m=BRASS,n=9):
    f.cyl(p,f.madd(p,axis,depth),r,c,m,n)


def medallion(p,axis,length,r,c,m,segments=9):
    # Flat boss with one bevel. Fewer rings than a cylinder with a rolled lip.
    with f.place(p,f.basis(axis)):
        f.turn(f.O,[(-length*.2,r*.8),(0.,r),(length*.79,r*.936),(length,r*.724)],c,m,segments)


def droplet(p,d,c,m,lobes=0,facets=10):
    """A plump, fluted seed case or flame, leaning toward local +Y."""
    mesh=f.meshes[m]
    prev=[]
    for j,(h,w,k) in enumerate(((-1.,.08,.65),(-.78,.68,.8),(-.34,1.,.94),
                                  (.24,.876,1.),(.65,.434,1.08),(1.,.035,1.18))):
        row=[]
        for i in range(facets+1):
            a=tau*i/facets
            r=w*(1.+.111*sin(lobes*a+.57*h)) if lobes else w
            pos=f.add(p,(d[0]*r*cos(a),d[1]*h,d[2]*r*sin(a)))
            n=f.norm((w*cos(a)/d[0],(h+.137)/d[1],w*sin(a)/d[2]))
            row.append(mesh.vertex(pos,n,f.shade(c,k),i/facets,j/5.))
        if prev:
            mesh.connect(prev,row)
        prev=row


def pack(target,key,make,*args):
    """Bake a complete batch of hardware or one repeatable article."""
    f.rand.seed("glassgarden/v1/"+key)
    surfaces=[f.Mesh() for _ in range(256)]
    with f.batch(surfaces):
        make(*args)
    result=f.Mesh()
    for tag,mesh in enumerate(surfaces):
        if not mesh.idx:
            continue
        base=len(result.pos)//3
        result.idx.extend(base+k for k in mesh.idx)
        result.pos.extend(mesh.pos)
        result.uv.extend(mesh.uv)
        for j in range(len(mesh.pos)//3):
            p=mesh.pos[3*j:3*j+3]
            n=f.norm(mesh.nrm[3*j:3*j+3])
            if not (all(map(isfinite,p)) and f.dot(n,n)>.98):
                raise ValueError((key,tag,"invalid direction",tuple(p)))
            if abs(p[0])>2.61 or p[1]>3.5401 or p[2]<-2.3801 or p[2]>.5451:
                raise ValueError((key,tag,"outside stall",tuple(p)))
            result.nrm.extend(n)
            result.col.extend(mesh.col[4*j:4*j+3])
            result.col.append(tag/255.)
    f.save(target/(key+".bin"),[[result]])
