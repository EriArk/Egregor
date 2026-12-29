# SPDX-License-Identifier: GPL-3.0-or-later
"""Deterministic authoring recipes. All lengths are metres relative to Pad 01."""
import sys
from foundry import part, rand, meshes, batch, FLOOR, Mesh, ENAMEL, LIGHT, LIT
import cabins
import cruise
import facilities
import habitats
import instruments
import meridian
import outpost
import pier


def bake(key, *builders):
    rand.seed("anchorages/1/"+key)
    with part(sys.argv[1],key):
        for build in builders:
            build()


def pin_surface(src, dst):
    """Keep the flat lights, arrows and the entire 01 stencil when reducing."""
    other=Mesh()
    remap={}
    for i in range(0,len(src.idx),3):
        face=src.idx[i:i+3]
        out=dst if all(.006<src.pos[j*3+1]<.021 for j in face) else other
        for j in face:
            if (out,j) not in remap:
                remap[out,j]=len(out.pos)//3
                out.pos.extend(src.pos[j*3:j*3+3])
                out.nrm.extend(src.nrm[j*3:j*3+3])
                out.uv.extend(src.uv[j*2:j*2+2])
                out.col.extend(src.col[j*4:j*4+4])
            out.idx.append(remap[out,j])
    src.pos,src.nrm,src.uv,src.col,src.idx=other.pos,other.nrm,other.uv,other.col,other.idx


def deck(folder, *pieces):
    # Thin contact layers can collapse into their underlay during a normal
    # projection reduction. Give their top faces a dedicated LOD instead.
    with part(sys.argv[1],folder+"/plates"):
        plating=meshes.copy()
        for name,builders in pieces:
            key=folder+"/"+name
            rand.seed("anchorages/1/"+key)
            with part(sys.argv[1],key):
                group=meshes.copy()
                group[FLOOR]=plating[FLOOR]
                with batch(group):
                    for build in builders:
                        build()
                    for mat in (ENAMEL,LIGHT,LIT):
                        pin_surface(group[mat],plating[mat])


def gallery(family, pair, color):
    bake(family+"/exhibits",lambda:instruments.gallery(pair,color))


if __name__ == "__main__":
    deck("common",("apron",[pier.deck,pier.keel]))
    bake("common/bridges",pier.bridges)
    bake("common/envelope",cabins.shell,pier.portal,pier.transfer)
    bake("common/vestibule",cabins.locks)
    bake("common/finish",cabins.tiles,cabins.benches,cabins.freight,instruments.herbarium)
    bake("prism/meridian",meridian.meridian)
    bake("prism/relays",meridian.relays)
    bake("prism/vault",meridian.crown)
    gallery("prism",(instruments.etched_paths,instruments.shutters),instruments.PRISM)
    bake("cinder/heat",facilities.furnaces)
    bake("cinder/vault",facilities.forge_roof)
    gallery("cinder",(instruments.bearing,instruments.bells),instruments.CINDER)
    bake("sounding/array",facilities.sounders)
    bake("sounding/vault",facilities.acoustic_roof)
    gallery("sounding",(instruments.contour,instruments.wave),instruments.SOUNDING)
    deck("quay",("pier",[outpost.runway]),("pavilion",[outpost.shelter]))
    for name,full,reduced in (("prism",habitats.relay,cruise.relay),
                              ("cinder",habitats.foundry,cruise.foundry),
                              ("sounding",habitats.hydrophones,cruise.hydrophones)):
        bake("distant/"+name,full,outpost.socket,outpost.distant_pad)
        bake("cruise/"+name,reduced)
