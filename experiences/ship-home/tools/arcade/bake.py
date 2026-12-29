# SPDX-License-Identifier: GPL-3.0-or-later
"""Assemble the Arcade in world metres. Bounds are checked before packing."""
from functools import partial
from math import isfinite
from pathlib import Path
import sys
from forge import Mesh, batch, rand, save
from joinery import BADGE, LAYOUTS, STYLES
import arcades
import canopy
import clock
import gallery
import insignia
import nook
import scenes
import inlay


def catalogue():
    sections = {
        "pavement": gallery.ground, "walls": gallery.shell, "piers": gallery.pillars,
        "roses": gallery.lights, "return": clock.gate, "benches": nook.south,
        "shifts": insignia.shops,
    }
    for style in STYLES:
        sections[style] = partial(arcades.hall,style)
    for layout in LAYOUTS:
        sections[layout] = getattr(canopy,layout)
    return sections


def validate(patch,key):
    assert len(patch.pos)==len(patch.nrm) and max(patch.idx)<len(patch.pos)//3
    for k in range(0,len(patch.pos),3):
        x,y,z = patch.pos[k:k+3]
        a = abs(x)
        n = sum(v*v for v in patch.nrm[k:k+3])
        if not (.984<n<1.016 and isfinite(n)):
            raise ValueError((key,"normal",n,x,y,z))
        if a>6.4001 or not -.0001<=y<=6.8501 or abs(z)>5.7501:
            raise ValueError((key,"outer bounds",x,y,z))
        if key=="pavement":
            assert abs(y)<.0001
            continue
        if y<3.541:
            if (a<2.611 and -5.731<z<-2.804) or (3.454<a<6.381 and -2.511<z<2.711):
                raise ValueError((key,"shop",x,y,z))
        if y<4.201 and a<2.631 and -2.802<z<5.186:
            raise ValueError((key,"headroom",x,y,z))


def cast(dst):
    sizes = {}
    problems = []
    for key,build in catalogue().items():
        rand.seed("Egregore/Arcade/v1/"+key)
        pieces = [Mesh() for _ in range(BADGE+1)]
        with batch(pieces):
            build()
        for patch in pieces:
            if patch.idx:
                try:
                    validate(patch,key)
                except ValueError as problem:
                    problems.append(str(problem))
        verts = sum(len(p.pos) for p in pieces)//3
        sizes[key] = sum(len(p.idx) for p in pieces)//3
        print(key,verts,"vertices",sizes[key],"triangles")
        if dst:
            assert verts<65536
            save(dst/(key+".bin"),[pieces])
    print("Arcade facets",sum(sizes.values()),"combined",
          sum(n for k,n in sizes.items() if k not in STYLES+LAYOUTS)+
          sum(max(sizes[k] for k in group) for group in (STYLES,LAYOUTS)),"max in one room")
    for p in problems:
        print(p)
    if problems:
        raise ValueError("Outside shared boundaries")


if __name__=="__main__":
    output = Path(sys.argv[1]) if len(sys.argv)>1 else None
    cast(output)
    if output:
        scenes.make(output)
        inlay.make(output)
