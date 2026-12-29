# SPDX-License-Identifier: GPL-3.0-or-later
"""Offline surface, vertex shelter and ground contact bake. No game imports."""
from pathlib import Path
import sys

import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates

import camp
import freight
import landing
import market
import watch
from kit import BIOMES, TRACE, Mesh, batch, rand, save


def samples(vertices, triangles, spacing):
    """Stratify faces by edge length so narrow straps retain their contact."""
    tri = vertices[triangles]
    edges = np.roll(tri, 1, axis=1) - tri
    lengths = np.linalg.norm(edges, axis=2)
    order = np.argsort(lengths, axis=1)
    # Shortest edge and next-longest start at the far end of the longest.
    start = (order[:, 2] + 1) % 3
    rows = np.arange(len(tri))
    a = tri[rows, start]
    p = tri[rows, (start+1) % 3] - a
    q = tri[rows, (start+2) % 3] - a
    count = np.ceil(lengths[rows, order[:, 2]]/spacing).astype(int).clip(1, 128)
    level = np.power(2, np.ceil(np.log2(count))).astype(int)
    for n in np.unique(level):
        i = level == n
        u, v = np.tril_indices(n+1)
        u, v = (u-v).reshape(-1, 1)/n, v.reshape(-1, 1)/n
        yield (a[i, None] + u*p[i, None] + v*q[i, None]).reshape(-1, 3)


def bake(tool, key, builder, *args):
    # Seed per piece so adding a variant cannot change the rest of the kit.
    rand.seed("frontier/" + key)
    pieces = [Mesh() for _ in range(TRACE+1)]
    with batch(pieces):
        builder(*args)
    combined = Mesh()
    for tag, mesh in enumerate(pieces):
        if not mesh.idx:
            continue
        offset = len(combined.pos)//3
        combined.idx.extend(j+offset for j in mesh.idx)
        combined.pos.extend(mesh.pos)
        combined.nrm.extend(mesh.nrm)
        combined.uv.extend(mesh.uv)
        combined.col.extend(mesh.col)
        np.frombuffer(combined.col, 'f4').reshape(-1, 4)[offset:, 3] = tag/255.
    xyz = np.frombuffer(combined.pos, 'f4').reshape(-1, 3)
    normal = np.frombuffer(combined.nrm, 'f4').reshape(-1, 3)
    albedo = np.frombuffer(combined.col, 'f4').reshape(-1, 4)
    faces = np.frombuffer(combined.idx, 'u4').reshape(-1, 3)
    magnitude = np.linalg.norm(normal, axis=1)
    if not (np.isfinite(magnitude).all() and magnitude.min() > .01):
        raise ValueError(f"{key}: invalid normal at {xyz[magnitude.argmin()]}")
    normal /= magnitude[:, None]

    # Soft self-occlusion from two filtered occupancy grids. The near one
    # catches latches on cases; the far one catches the underside of eaves.
    if key != "extension":
        for field, size, weight in ((.069, .025, .29), (.28, .087, .32)):
            cell = max(size, np.ptp(xyz, axis=0).max()/245.)
            positions = (xyz-xyz.min(axis=0))/cell+8
            grid = np.zeros((positions.max(axis=0)+9).astype(int), np.float32)
            for pts in samples(positions, faces, 1.08):
                grid[tuple(np.rint(pts).astype(int).T)] = 1.
            sigma = field/cell*.48
            gaussian_filter(grid, sigma=sigma, output=grid)
            occupancy = map_coordinates(grid, (positions+normal*(field/cell)).T, order=1)
            occlusion = np.clip((occupancy*sigma-.067)*2.4, 0., 1.)
            albedo[:, :3] *= (1-weight*occlusion[:, None])
    print(key, flush=True)
    save(tool/(key+".bin"), [[combined]])
    return xyz, faces


def deck_mask(path, base, settlement, trade):
    """RGB holds one continuous 40 texel/metre shadow field per building stage."""
    def projection(parts, workers=()):
        w, h = 440, 360
        near = np.ones((h, w), dtype='f4')*5.
        for vertices, faces in parts:
            low = faces[np.min(vertices[faces, 1], axis=1) < 1.9]
            for p in samples(vertices, low, .03):
                x = (p[:, 0]*40).astype(int)
                z = ((p[:, 2]+4.5)*40).astype(int)
                y = p[:, 1]
                clip = (x >= 0) & (x < w) & (z >= 0) & (z < h) & (y >= .009)
                np.minimum.at(near, (z[clip], x[clip]), y[clip])
        for x, z in workers:
            i, j = int(x*40), int((z+4.5)*40)
            near[j-4:j+4, i-5:i+5] = 0.
        shadow = np.zeros_like(near)
        for radius, blur, weight in ((.094, 1.1, .78), (.317, 4., .46), (1., 15., .31)):
            shadow += weight*gaussian_filter(np.exp(-near/radius), blur)
        return np.clip(1-shadow, .16, 1.)
    free = projection(base)
    camped = projection(base+settlement, [(4.424, -2.94)])
    built = projection(base+trade, [(6.538, -2.699), (6.114, 2.84)])
    (np.stack((free, camped, built), axis=-1)*255+.5).astype("u1").tofile(path/"shade.raw")


def main(path):
    def piece(key, fun, *args):
        return bake(path, key, fun, *args)

    piece("extension", landing.extension)
    beacon, idx = piece("beacon", landing.beacon)
    piece("sweep", landing.scanner)
    fence = piece("fence", landing.guardrail)
    repeat = piece("camp", camp.camp)
    piece("dish", camp.dish)
    for shape in range(3):
        tent, triangles = piece("tent%d" % shape, camp.tent, shape)
    cabin = piece("watch", watch.tower)
    desk = piece("stall", market.stall)
    piece("folio", market.folio)
    for biome in BIOMES:
        def roofs():
            with watch.place((4.13, 4.06, -2.95)):
                watch.crown(biome)
            market.canopy(biome)
        piece("eaves_"+biome, roofs)
    track = piece("rail", freight.rail)
    for key in ("turntable", "carriage", "reeving", "clamp", "parcel", "lever"):
        piece(key, getattr(freight, key))

    def east(p):
        return p[:, [2, 1, 0]]*[1, 1, -1]
    deck_mask(path, [(east(beacon)+[4.7, 0., 0.], idx)],
              [fence, repeat, (east(tent)+[5.06, 0., 2.97], triangles),
               (east(tent)+[7.40, 0., -2.97], triangles)],
              [fence, track, cabin, desk])


if __name__ == "__main__":
    main(Path(sys.argv[1]))
