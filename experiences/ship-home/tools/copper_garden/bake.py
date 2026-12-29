# SPDX-License-Identifier: GPL-3.0-or-later
"""Emit one opaque draw per logical unit plus a thin window for the jars."""
import struct
import sys
from array import array
from pathlib import Path

from atelier import LEAF, SLOTS, Surface, batch, rand
import aqueduct
import court
import grove
import lift
import register
import shelter


def works():
    lift.build()
    grove.cuttings()


ROOFS=("pavilion","sail","vault")
RECIPES={"court":court.build,"beds":aqueduct.build,"headwater":aqueduct.main,
         "bypass":aqueduct.relief,"archive":register.build,"glass":register.glass,
         "needle":register.needle,"workshop":works,"wheel":lift.rotor,
         "handle":lift.handle,"pressure":lift.pressure,"nursery":grove.stock}
for kind in grove.KINDS:
    RECIPES[kind]=lambda k=kind:grove.graft(k)
for roof in ROOFS:
    RECIPES[roof]=lambda key=roof:shelter.build(key)


def make(directory,name):
    parts=[Surface() for _ in range(SLOTS)]
    rand.seed("Rain terrace/1/"+name)
    with batch(parts):
        RECIPES[name]()
    assert not parts[LEAF].idx, 'Bind foliage to a garden growth socket'
    vertices,normals,dye,uv,pivot=(array("f") for i in range(5))
    triangles=array("I")
    for i,m in enumerate(parts):
        if not m.idx:
            continue
        base=len(vertices)//3
        triangles.extend(base+k for k in m.idx)
        vertices.extend(m.pos)
        normals.extend(m.nrm)
        m.col[3::4]=array("f",[i/255.])*(len(m.col)//4)
        dye.extend(m.col)
        uv.extend(m.uv)
        pivot.extend(m.link)
    n=len(vertices)//3
    assert len(vertices)==len(normals)==3*n and 0<n<65536
    assert len(dye)==4*n and len(uv)==len(pivot)==2*n
    assert len(triangles)%3==0 and max(triangles)<n
    with (directory/(name+".bin")).open("wb") as out:
        out.write(struct.pack("<II",n,len(triangles)))
        for buf in (vertices,normals,dye,uv,pivot,triangles):
            if sys.byteorder!="little":
                buf.byteswap()
            buf.tofile(out)
    print(name,len(triangles)//3,"triangles",n,"vertices",flush=True)
    return len(triangles)//3


if __name__=="__main__":
    counts={name:make(Path(sys.argv[1]),name) for name in sys.argv[2:] or RECIPES}
    if len(counts)==len(RECIPES):
        shells=sum(counts[p] for p in counts if p not in ROOFS+grove.KINDS)
        print("Upper bound with all five trees and both water routes",
              shells+max(counts[n] for n in ROOFS)+5*max(counts[n] for n in grove.KINDS))
