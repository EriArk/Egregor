# SPDX-License-Identifier: GPL-3.0-or-later
"""Bake one opaque Lantern surface and a local exposure field per section."""
import struct
import sys
from array import array
from pathlib import Path

from forge import Mesh, batch, rand
from framing import GLASS, SKYLIGHT, LIGHT, LIT
import halls
import floors
import shoulders


def exposure(p, normal):
    # Analytic skylight and timber occlusion. UV2 on the existing stock is
    # unchanged. The original parquet and bench maps stay in the shader.
    x, y, z = p
    gap = min(abs(3.72-abs(x)), abs(4.21-z), abs(y))
    lip = min(1.,gap*2.6)
    contact = .852+.081*lip+.038*normal[1]
    if y>2.25:
        contact += .054
    spill = .0
    for dx, dy, dz in ((abs(x)-1.12,y-2.04,z+1.51), (x,y-2.67,z-1.164),
                       (abs(x)-3.49,y-1.81,min(abs(z+1.106),abs(z-2.197)))):
        d = max(.0,1.-.55*(dx*dx+dy*dy+dz*dz))
        spill += .156*d*d
    return min(1.,contact), spill


def save(path, groups):
    pos, nrm, uv, col, light = (array("f") for _ in range(5))
    ids = array("I")
    for finish, m in enumerate(groups):
        if not m.idx:
            continue
        base = len(pos)//3
        ids.extend(i+base for i in m.idx)
        pos.extend(m.pos)
        nrm.extend(m.nrm)
        uv.extend(m.uv)
        for i in range(len(m.pos)//3):
            col.extend(m.col[i*4:i*4+3])
            col.append(finish/255.)
            p = m.pos[i*3:i*3+3]
            if abs(p[0])>4.2 or abs(p[2])>6.42 or not -.24<=p[1]<=6.52:
                raise ValueError((path,p))
            if finish in (GLASS,SKYLIGHT,LIGHT,LIT):
                light.extend((1.,0.))
            else:
                light.extend(exposure(p,m.nrm[i*3:i*3+3]))
    print(path.stem,"vertices",len(pos)//3,"triangles",len(ids)//3,flush=True)
    assert 0<len(ids)//3<26000 and len(pos)//3<48000 and max(ids)<len(pos)//3
    path.parent.mkdir(exist_ok=True)
    with path.open("wb") as out:
        out.write(struct.pack("<IIIII",0x4c414e54,1,0,len(pos)//3,len(ids)))
        for buffer in (pos,nrm,uv,col,light,ids):
            if sys.byteorder!="little":
                buffer.byteswap()
            buffer.tofile(out)


def bake(target, selected):
    available = set(halls.TRADES)|set(floors.PLANS)|set(shoulders.KNEES)
    if set(selected)-available:
        raise ValueError("Unknown part "+str(set(selected)-available))
    for group, names, recipe in (("hall",halls.TRADES,halls.build),("floor",floors.PLANS,floors.build),
                                  ("shoulder",shoulders.KNEES,shoulders.build)):
        for name in names:
            if selected and name not in selected:
                continue
            rand.seed("Egregore/roofcraft/1/"+name)
            stock = [Mesh() for _ in range(SKYLIGHT+1)]
            with batch(stock):
                recipe(name)
            save(target/group/(name+".bin"),stock)


if __name__ == "__main__":
    bake(Path(sys.argv[1]),sys.argv[2:])
