# SPDX-License-Identifier: GPL-3.0-or-later
"""Pack all six stations as two surfaces with three drawn index sets."""
import struct
import sys
from array import array
from pathlib import Path

from trellis import (FLOOR_AT, GLASS, SCHEME, SPIN_X, Mesh, batch, place,
                     platform, rand, stem, vestibule)
from plants import planting
from vaults import instrument, ribs, rose


def save(stream, parts, transparent):
    pos, normal, colour, pivot = (array("f") for _ in range(4))
    indices = array("I")
    for slot, draw in enumerate(parts):
        if not draw.idx or (slot == GLASS) != transparent:
            continue
        base = len(pos)//3
        indices.extend(base+i for i in draw.idx)
        pos.extend(draw.pos)
        normal.extend(draw.nrm)
        for i in range(len(draw.pos)//3):
            colour.extend(draw.col[i*4:i*4+3])
            colour.append(slot/255.)
            pivot.extend(draw.uv[i*2:i*2+2] if slot>=SPIN_X else (0.,0.))
    assert indices and len(indices)%3==0
    stream.write(struct.pack("<II",len(pos)//3,len(indices)))
    for buf in (pos,normal,colour,pivot,indices):
        if sys.byteorder!="little":
            buf.byteswap()
        buf.tofile(stream)
    return len(indices)//3, len(pos)//3


def assemble(key, folder):
    family = key[:-1]
    variant = int(key[-1])
    rand.seed("Egregore/sky-garden/"+key)
    with (folder/(key+".bin")).open("wb") as steel, (folder/(key+"_glass.bin")).open("wb") as panes:
        for lod in range(3):
            group = [Mesh() for _ in range(48)]
            with batch(group):
                stem(family, lod)
                with place(FLOOR_AT):
                    platform(lod, family)
                    vestibule(family, lod)
                    rows = ribs(family, variant, lod)
                    rose(family, variant, lod)
                    instrument(family, variant, lod, rows)
                    planting(family, variant, lod)
            opaque = save(steel,group,False)
            clear = save(panes,group,True)
            print(key, lod, "triangles, vertices", opaque, clear)


if __name__ == "__main__":
    for profile in sys.argv[2:] or [k+str(i) for k in SCHEME for i in range(2)]:
        assemble(profile,Path(sys.argv[1]))
