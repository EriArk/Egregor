# SPDX-License-Identifier: GPL-3.0-or-later
"""Group by bearing, bake self-contact in each moving frame, then pack."""
import sys
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from bake import samples  # tools/frontier/bake.py
import apron
import boom
import freight
import helm
import latch
import mill as m


def shade(piece):
    vertices = np.frombuffer(piece.pos, "f4").reshape(-1, 3)
    faces = np.frombuffer(piece.idx, "u4").reshape(-1, 3)
    colour = np.frombuffer(piece.col, "f4").reshape(-1, 4)
    normal = np.frombuffer(piece.nrm, "f4").reshape(-1, 3)
    magnitude = np.linalg.norm(normal, axis=1)
    assert np.isfinite(vertices).all() and magnitude.min() > .01
    normal /= magnitude[:, None]
    # Put shelter only on things that move together. The jib must not leave
    # a fixed streak across the goods when they reach their destination.
    if len(vertices) < 120:
        return
    mask = ~np.isin(np.rint(colour[:, 3]*255), (m.LIGHT,m.CORD,m.UP,m.SLEW,m.DOWN,m.WORK))
    for spread, weight in ((.046, .29), (.19, .30)):
        cell = max(spread/3, np.ptp(vertices,axis=0).max()/166)
        pos = (vertices-vertices.min(axis=0))/cell+7
        field = np.zeros((pos.max(axis=0)+8).astype(int),np.float32)
        for pts in samples(pos, faces, 1.16):
            field[tuple(np.rint(pts).astype(int).T)] = 1.
        sigma = spread/cell*.49
        gaussian_filter(field, sigma=sigma, output=field)
        value = map_coordinates(field, (pos+normal*(spread/cell)).T, order=1)
        shadow = np.clip((value*sigma-.053)*2.7, 0., 1.)
        colour[mask,:3] *= (1-weight*shadow[mask,None])


def part(key, builder):
    m.rand.seed("Derrick/1/"+key)
    stock = [m.Mesh() for _ in range(m.LENS+1)]
    with m.batch(stock):
        builder()
    group = m.Mesh()
    for finish, piece in enumerate(stock):
        if not piece.idx:
            continue
        first = len(group.pos)//3
        group.idx.extend(i+first for i in piece.idx)
        group.pos.extend(piece.pos)
        group.nrm.extend(piece.nrm)
        group.uv.extend(piece.uv)
        group.col.extend(piece.col)
        np.frombuffer(group.col,"f4").reshape(-1,4)[first:,3] = finish/255.
    shade(group)
    return group


def foundation():
    apron.plinth()
    apron.skid()
    apron.manifold()
    helm.face()


def main(folder):
    tools = (foundation, boom.tower, boom.jib, boom.drum, boom.crown, boom.sheave,
             boom.sleeve, boom.rod, boom.fall, latch.head, lambda: latch.jaw(-1),
             lambda: latch.jaw(1), helm.wheel, helm.needle, helm.pinion, latch.bridle)
    groups = [part("pin%d"%i, make) for i, make in enumerate(tools)]
    m.save(folder/"derrick.bin", [groups])
    with m.place(m.O, m.VIEW):
        for make in freight.LOADS:
            item = part(make.__name__, make)
            m.save(folder/(make.__name__+".bin"), [[item]])


if __name__ == "__main__":
    main(Path(sys.argv[1]))
