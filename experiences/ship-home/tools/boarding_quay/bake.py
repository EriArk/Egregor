# SPDX-License-Identifier: GPL-3.0-or-later
"""Each resource has one draw and three authored projection levels."""
import struct
import sys
from array import array
from pathlib import Path

import bough
import goods
import kiln
import market
import raft
import seine
from tackle import Mesh, STALL, batch, pi, place, rand, yaw

BUILDERS={"landing":raft.build,"kiln":kiln.build,"seine":seine.build,
          "bough":bough.build,"shutter":market.shutter}


def emit(out,parts):
    xyz, normals, dye, uv=(array("f") for _ in range(4))
    order=array("I")
    for slot,m in enumerate(parts):
        if not m.idx:
            continue
        start=len(xyz)//3
        order.extend(k+start for k in m.idx)
        xyz.extend(m.pos)
        normals.extend(m.nrm)
        uv.extend(m.uv)
        m.col[3::4]=array("f",[slot/255.])*(len(m.col)//4)
        dye.extend(m.col)
    assert order and len(order)%3==0
    assert len(xyz)==len(normals) and 2*len(uv)==len(dye)==len(xyz)//3*4
    out.write(struct.pack("<II",len(xyz)//3,len(order)))
    for buf in (xyz,normals,dye,uv,order):
        if sys.byteorder!="little":
            buf.byteswap()
        buf.tofile(out)
    return len(order)//3,len(xyz)//3


def make(folder,name):
    if name not in BUILDERS and name not in goods.STOCK:
        raise ValueError(name)
    counts=[]
    with (folder/(name+".bin")).open("wb") as out:
        for lod in range(3):
            rand.seed("quay/1/"+name+"/"+str(lod))
            parts=[Mesh() for _ in range(32)]
            with batch(parts):
                if name=="landing":
                    raft.build(lod)
                else:
                    with place(STALL,yaw(pi*.5)):
                        if name in goods.STOCK:
                            goods.build(name,lod)
                        else:
                            BUILDERS[name](lod)
            counts.append(emit(out,parts))
    print(name,counts,flush=True)
    assert counts[0][0]>counts[1][0]>counts[2][0]


if __name__=="__main__":
    for name in sys.argv[2:] or [*BUILDERS,*goods.STOCK]:
        make(Path(sys.argv[1]),name)
