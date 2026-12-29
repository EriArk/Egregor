# SPDX-License-Identifier: GPL-3.0-or-later
"""Reproducible small castings, baked in separate streams of common finish."""
from functools import partial
from math import isfinite
from join import *
import bench
import shop
import kiln
import pastry

# Keep the original carrier key and UID for the default orchard. Only the
# island's own casting is loaded. The other six stay out of the scene.
PANS = {("carrier" if dish == pastry.orchard else "carrier_"+dish.__name__): dish
        for dish in pastry.BATCHES}
PARTS = {fn.__name__: fn for fn in (
    bench.bench, shop.pantry, kiln.kiln,
    shop.gallery, shop.elbow, shop.mews,
    kiln.terrace, kiln.basin, kiln.estuary,
    shop.flour, pastry.serving, pastry.dough, *pastry.BATCHES
)}
PARTS.update({key: partial(pastry.carrier, dish) for key,dish in PANS.items()})


def grain(path):
    # An original, tileable two-channel brush. R is long growth rings. G has
    # short, grainy dabs for the copper, linen, tiled glaze and toasted crust.
    rand.seed("Bakehouse/1/brush")
    n=128
    values = [[rr(-1,1) for _ in range(n)] for _ in range(n)]
    def tap(x,y,dx,dy):
        i,j=x//dx,y//dy
        return values[j%(n//dy)][i%(n//dx)]
    def byte(x):
        return max(0,min(255,round(127.5*(1+x))))
    data=bytearray()
    for y in range(n):
        for x in range(n):
            u,v=x*tau/n,y*tau/n
            bend=.83*sin(u+sin(v*2))+.53*sin(2*u-3*v)+.29*sin(3*u+v)
            oil=.41*sin(15*v+2*bend)+.24*cos(32*v+3*bend)+.16*cos(5*v+2*u)
            speck=.48*tap(x,y,1,1)+.29*tap(x,y,3,2)+.26*tap(x,y,5,7)
            data.extend((byte(oil+.26*speck),byte(speck)))
    path.write_bytes(data)


def check(key, m):
    assert m.idx and max(m.idx)<len(m.pos)//3
    for i in range(0,len(m.pos),3):
        x,y,z = m.pos[i:i+3]
        normal = length(m.nrm[i:i+3])
        assert .98<normal<1.02 and all(isfinite(k) for k in (x,y,z)),(key,x,y,z,normal)
        if key in ("bench","pantry","kiln","terrace","basin","estuary","gallery","elbow","mews"):
            assert abs(x)<=2.61 and 0<=y<=3.54 and -2.38<=z<=.545,(key,x,y,z)
            assert not (-1.54<=x<=.22 and -1.54<=z<=-.52 and y<=1.9),(key,x,y,z)
            assert not (-1.24<=x<=-.08 and -.5<=z<=.22 and y>=.9),(key,x,y,z)


def check_pan(key, slots):
    # Each piece has its own lane across the middle metre of parchment.
    # Leave 10 mm on each side, including any toppings or folded leaves.
    assert sum(len(m.idx)//3 for m in slots)<=4120,key
    count = len(pastry.BATCHES[PANS[key]])
    support = [[] for _ in range(count)]
    for finish,m in enumerate(slots):
        if finish in (ALLOY,CLOTH) or not m.idx: continue
        lanes = []
        for x,y,z in zip(*[iter(m.pos)]*3):
            lane = int((x+.5)*count)
            centre = (lane+.5)/count-.5
            assert 0<=lane<count and abs(x-centre)<.5/count-.010,(key,x)
            assert pastry.PAPER-.00001<=y<=.210 and abs(z)<.138,(key,y,z)
            if abs(y-pastry.PAPER)<.00001: support[lane].append((x,z))
            lanes.append(lane)
        for a,b,c in zip(*[iter(m.idx)]*3):
            assert lanes[a]==lanes[b]==lanes[c],key
    for foot in support:
        assert foot and all(max(axis)-min(axis)>.10 for axis in zip(*foot)),key


def bake(folder, select):
    counts={}
    failures=[]
    select = set(select)
    if "carrier" in select: select.update(PANS)
    assert select<=PARTS.keys()
    for key,fn in PARTS.items():
        if select and key not in select: continue
        rand.seed("Bakehouse/1/"+key)
        slots=[Mesh() for i in range(DOOR+16)]
        with batch(slots):
            fn()
        assert not slots[GLASS].idx
        if key in PANS: check_pan(key, slots)
        for m in slots:
            if not m.idx: continue
            try:
                check(key,m)
            except AssertionError as exc:
                failures.append(str(exc))
        assert sum(len(m.pos)//3 for m in slots)<65536
        counts[key]=sum(len(m.idx)//3 for m in slots)
        save(folder/(key+".bin"),[slots])
    if failures: raise ValueError(failures)
    grain(folder/"brush.raw")
    print("Bakehouse triangles",counts)
    if select: return
    budget=(sum(counts[k] for k in ("bench","pantry","kiln","serving"))
            +3*counts["flour"]+2*counts["dough"]
            +max(counts[k] for k in ("gallery","elbow","mews"))
            +max(counts[k] for k in ("terrace","basin","estuary"))
            +max(counts[key]+3*counts[dish.__name__] for key,dish in PANS.items()))
    print("All outputs, previous portions still displayed:",budget)


if __name__=="__main__":
    bake(Path(sys.argv[1]),sys.argv[2:])
