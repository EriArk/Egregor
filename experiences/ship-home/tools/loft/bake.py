# SPDX-License-Identifier: GPL-3.0-or-later
"""Original Loft foundry. One deterministic seed per physical casting."""
from functools import partial
from math import isfinite, sqrt
from pathlib import Path
import sys
from forge import Mesh, batch, rand, save
from casting import FAMILIES, SHELL
import shell
import brass
import vaults
import chart
import displays


def catalogue():
    pieces = {
        "hull":shell.hull, "deck":shell.deck, "sill":shell.observation,
        "laminate":shell.laminate, "aft":shell.bulkhead, "lift":shell.elevator,
        "west":partial(vaults.side,-1), "east":partial(vaults.side,1),
        "overhead":vaults.overhead, "bracket":shell.pedestal, "gimbal":chart.gimbal,
        "relief":chart.relief, "pennants":displays.bunting,
    }
    pieces.update({"shutters":brass.lift, "gauge":brass.sill, "rail":brass.survey})
    for family in FAMILIES:
        pieces[family] = getattr(vaults,family)
        pieces["mini_"+family] = partial(chart.model,family)
        for i,kind in enumerate(displays.WORKS[family]):
            pieces[family+"_"+kind] = partial(displays.trade,family,i)
    for kind in displays.EXPORTS:
        pieces["gallery_"+kind] = partial(displays.export,kind)
    return pieces


def check(key, mesh):
    count = len(mesh.pos)//3
    assert count and count < 65536
    assert max(mesh.idx) < count
    for i in range(0,len(mesh.pos),3):
        x,y,z = mesh.pos[i:i+3]
        assert abs(x)<=5.00001 and -.00001<=y<=5.00001 and -.00001<=z<=7.00001,(key,x,y,z)
        if key=="bracket":
            assert abs(x)<=.86001 and .51999<=z<=1.16001 and y<=.88501
        elif key!="laminate":
            assert not (abs(x)<3.6 and .7<y<3.72 and z<.49),(key,x,y,z)
            assert not (abs(x)<1.24 and y<2.8 and 1.151<z<6.30),(key,x,y,z)
            assert not (-3.66<x<-2.84 and y<2.4 and 2.79<z<3.61),(key,x,y,z)
        mag = sqrt(sum(v*v for v in mesh.nrm[i:i+3]))
        assert .99 < mag < 1.01 and isfinite(mag),(key,i,mag)


def build(folder, selected):
    pieces = catalogue()
    assert set(selected)<=set(pieces)
    # Keep all base surfaces in the AO fixture even for a targeted recast.
    static = ("deck","hull","bracket","sill","west","east","overhead","lift","aft","gimbal")
    totals = [0,0]
    failures = []
    for key,cast in pieces.items():
        if selected and key not in selected and key not in static:
            continue
        print("Cast",key)
        rand.seed("Loft/v1/"+key)
        parts = [Mesh() for i in range(SHELL+1)]
        with batch(parts):
            cast()
        for mesh in parts:
            if mesh.idx:
                try:
                    check(key,mesh)
                except AssertionError as error:
                    failures.append((key,str(error)))
                totals[0] += len(mesh.pos)//3
                totals[1] += len(mesh.idx)//3
        save(folder/(key+".bin"),[parts])
    if failures:
        raise ValueError(failures)
    print("Loft cast ·",totals[0],"vertices ·",totals[1],"triangles, all options")


if __name__=="__main__":
    build(Path(sys.argv[1]),sys.argv[2:])
