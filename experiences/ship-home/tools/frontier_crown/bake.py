# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline surface assembly. Slot numbers keep Lantern's finish semantics."""
import struct
import sys
from array import array
from math import hypot
from pathlib import Path
from mill import LIT, SPIN_Y, SPIN_X, Mesh, batch, rand
import prism
import cinder
import sounding
import gallery


def write_surface(stream, build, level):
    groups = [Mesh() for _ in range(48)]
    with batch(groups):
        build(level)
    positions, normals, colours, pivots = (array("f") for _ in range(4))
    indices = array("I")
    for finish, m in enumerate(groups):
        if not m.idx:
            continue
        indices.extend(i+len(positions)//3 for i in m.idx)
        positions.extend(m.pos)
        normals.extend(m.nrm)
        for i in range(len(m.pos)//3):
            colours.extend(m.col[i*4:i*4+3])
            colours.append(finish/255.)
            x, y, z = m.pos[i*3:i*3+3]
            u, v = m.uv[i*2:i*2+2]
            pivots.extend((u,v) if finish >= SPIN_X else (0.,0.))
            extent = hypot(x,y,z)
            min_x = x
            if finish >= SPIN_Y:
                r = hypot(x-u,z-v)
                extent = hypot(y,hypot(u,v)+r)
                min_x = u-r
            elif finish >= SPIN_X:
                extent = hypot(x,hypot(u,v)+hypot(y-u,z-v))
            if not (extent < 125 and min_x > -82 and y > -12):
                raise ValueError((build.__name__,level,extent,x,y,z))
    assert len(indices) > 0 and len(indices)%3 == 0
    stream.write(struct.pack("<II",len(positions)//3,len(indices)))
    for buf in (positions,normals,colours,pivots,indices):
        if sys.byteorder != "little":
            buf.byteswap()
        buf.tofile(stream)


if __name__ == "__main__":
    path = Path(sys.argv[1])
    for module in (prism,cinder,sounding,gallery):
        for build in module.PARTS:
            name = module.__name__ + "_" + build.__name__
            with (path/(name+".bin")).open("wb") as dst:
                for level in range(3):
                    rand.seed("crown/1/"+name)
                    write_surface(dst,build,level)
