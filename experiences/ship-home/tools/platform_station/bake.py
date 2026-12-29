# SPDX-License-Identifier: GPL-3.0-or-later
"""Bake in pad metres, reusing the Lantern machine shop and transfer lacquer."""
import struct
import sys
from array import array
from pathlib import Path
from contextlib import contextmanager
from mill import DESK, TINT, Mesh, LIT, LIGHT, batch, place, yaw, pi, O, rand
import canopy
import dials
import letters


class Stop:
    def __init__(self):
        self.batches=[[],[]]

    @contextmanager
    def section(self,drive=0,pivot=O):
        layers=[Mesh() for _ in range(LIT+1)]
        with batch(layers), place(DESK,yaw(-pi/2)):
            yield
        for finish,mesh in enumerate(layers):
            if mesh.idx:
                self.batches[int(drive>0)].append((mesh,finish,drive,pivot))

    def write(self,path,moving):
        pos,nrm,ink,uv,uv2=(array("f") for _ in range(5))
        order=array("I")
        for m,finish,drive,(u,v,w) in self.batches[int(moving)]:
            base=len(pos)//3
            order.extend(base+i for i in m.idx)
            pos.extend(m.pos)
            nrm.extend(m.nrm)
            for i in range(len(m.pos)//3):
                x,y,z=m.pos[3*i:3*i+3]
                # Nothing intersects the public optical line or sits on
                # the walking boards. Low pieces lie over the desk itself.
                if not (17.11<x<21.43 and .89<=y<5.62 and -5.11<z<1.22):
                    raise ValueError((path,x,y,z))
                if y<2.45 and not (18.246<x<19.352 and -.595<z<1.205):
                    raise ValueError(("Outside worktop",path,x,y,z))
                ink.extend(m.col[4*i:4*i+3])
                ink.append(finish/255.)
                if moving:
                    uv.extend((float(drive),DESK[0]-w))
                    uv2.extend((DESK[2]+u,v))
                    continue
                uv.extend(m.uv[2*i:2*i+2])
                # UV2 matches the visibility and lamp spill channels on
                # the original quay. Reuse its cabin reflection probes.
                shade=.83+.092*min(1.,abs(y-3.46)*2.4)
                light=.07+.084*max(0.,1.-abs(y-3.192))
                uv2.extend((1.,0.) if finish in (LIGHT,LIT) else (shade,light))
        print(path.stem,len(pos)//3,"vertices",len(order)//3,"triangles",flush=True)
        assert 0<len(order)<(19000 if moving else 42000) and len(pos)//3<32000
        with path.open("wb") as out:
            out.write(struct.pack("<5I",0x4c414e54,1,0,len(pos)//3,len(order)))
            for buf in (pos,nrm,uv,ink,uv2,order):
                if sys.byteorder!="little":
                    buf.byteswap()
                buf.tofile(out)


def build(folder,edition):
    rand.seed("Egregore/platform_station/1/"+edition)
    stage=Stop()
    with stage.section():
        canopy.sail(edition)
        letters.cabinet(edition)
        dials.yoke(edition)
    dials.drive(stage,edition)
    letters.tickets(stage,edition)
    stage.write(folder/(edition+".bin"),False)
    stage.write(folder/(edition+"_drive.bin"),True)


if __name__=="__main__":
    for key in (sys.argv[2:] or TINT):
        if key not in TINT:
            raise ValueError(key)
        build(Path(sys.argv[1]),key)
