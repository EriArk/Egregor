# SPDX-License-Identifier: GPL-3.0-or-later
"""Original Keel castings, milled with the Anchorages and Crown tooling.

All heights, shafts and travel limits are in metres. +Z runs outboard.
Each function builds one of three actual silhouettes, near first.
"""
from mill import *  # Lantern metals, profile lathe, curved blade and shaft
import forge

RUNWAY, TRACE, DYE = 3, 14, 15
SHUTTLE, HEAVE, AXLE_Z, REVERSE_Y = 48, 64, 80, 96
FROST, LAKE, IRON, VERMILION = "a2edff", "21557b", "324462", "d94c27"
SILK, BRASS, TILE, SOOT = "ffefca", "ec9c57", "537891", "101526"


@contextmanager
def motor(mode, data):
    """A carriage travels along local part Y/Z. Wheels rotate in part space."""
    if mode in (AXLE_Z, SPIN_Y, REVERSE_Y):
        x, y, z = add(forge.T, xv(forge.M, data))
        data = (x, y if mode == AXLE_Z else z)
    assert len(data) == 2
    group = [Mesh() for _ in range(16)]
    with batch(group):
        yield
    for k, src in enumerate(group):
        if src.idx:
            dst = meshes[mode + k]
            base = len(dst.pos) // 3
            dst.pos.extend(src.pos)
            dst.nrm.extend(src.nrm)
            dst.col.extend(src.col)
            dst.uv.extend(data * (len(src.pos) // 3))
            dst.idx.extend(base + j for j in src.idx)


def plate_y(outline, base, top, wall, face, mat=ALLOY):
    """Convex cut plate with a contrasting edge. Crown face is horizontal."""
    mesh = meshes[mat]
    for y, normal, c in ((base, (0, -1, 0), shade(wall, .77)), (top, Y, face)):
        row = [mesh.vertex((x, y, z), normal, c, 0, 0) for x, z in outline]
        for i in range(2, len(row)):
            mesh.tri(row[0], row[i-1], row[i])
    for i, (x, z) in enumerate(outline):
        a, b = outline[i-1]
        n = norm((z-b, 0, a-x))
        mesh.quad(*[mesh.vertex(pt, n, shade(wall, tint), 0, 0)
                    for pt, tint in (((a, base, b), .61), ((x, base, z), .61),
                                     ((x, top, z), 1.), ((a, top, b), 1.))])


def cut(x, z, w, d, k):
    return [(x+a, z+b) for a, b in ((k-w, -d), (w-k, -d), (w, k-d), (w, d-k),
                                    (w-k, d), (k-w, d), (-w, d-k), (-w, k-d))]


def bar(p, q, size, col, mat=ALLOY):
    beam(p, q, size, size, col, mat, 0)


def seat(level):
    """Through-bolted pressure socket shared by each of the three arms."""
    n = (14, 10, 6)[level]
    turn(O, [(-6.8, 2.7), (-5.7, 4.05), (-3.25, 4.05), (-1.55, 5.6), (.94, 5.6)],
         IRON, ALLOY, n)
    if level < 2:
        stripe((0, -2.34, 0), 5.3, 1., BRASS, ALLOY, n)
        stripe((0, -4.21, 0), 4.12, .48, LAMP, LIT, n)
        if not level:
            for i in range(10):
                with place(O, yaw(i*tau/10)):
                    beam((0, -5.87, 3.35), (0, -1.4, 5.7), .59, .63, SILVER, ALLOY, 0)
                    box((0, -5.2, 4.11), (.42, .68, .24), GOLD, ALLOY, 0)


def trestle(a, b, height, size, count, level, col=IRON):
    """Arch-backed Warren truss. Keep the negative spaces at flight range."""
    top = (0, height*.5, 0)
    for side in SIDES:
        u, v = madd(a, top, side), madd(b, top, side)
        beam(u, v, size*1.14, size, col if side > 0 else BRONZE, ALLOY, 0)
        if level == 0:
            d = (0, side*size*.47, 0)
            beam(add(u, d), add(v, d), size*1.23, size*.2, GOLD, ALLOY, 0)
    bays = count if level < 2 else max(2, count//2)
    for i in range(bays):
        s = 1 if i%2 else -1
        p, q = madd(mix(a, b, i/bays), top, s), madd(mix(a, b, (i+1)/bays), top, -s)
        bar(p, q, size*.54 if level < 2 else size*.82, COPPER)
        if level == 0 and i:
            box(p, (size*1.34, size*1.21, size*1.23), SILVER, ALLOY, 0)
    for p in (a, b):
        box(p, (size*1.27, height+size, size*1.29), col, ALLOY, 0)


def conduit(a, b, r, level, col=PEARL):
    n = (12, 8, 5)[level]
    cyl(a, b, r, col, ENAMEL, n)
    if level < 2:
        axis = norm(sub(b, a))
        for t in (.12, .41, .68, .93):
            p = mix(a, b, t)
            cyl(madd(p, axis, -r*.4), madd(p, axis, r*.4), r*1.18, NAVY, ALLOY, n)
            if level == 0:
                cyl(madd(p, axis, -r*.28), madd(p, axis, r*.11), r*1.2, GOLD, ALLOY, n)


def capstan(p, r, width, level, colour=LAMP):
    """Live X-axis winding drum. Only the sleeve and detent turn."""
    n = (16, 10, 6)[level]
    with place(p):
        cyl((-width*.73, 0, 0), (width*.73, 0, 0), r*.43, STEEL, ALLOY, n)
        with rotor(SPIN_X, O), place(O, roll(-pi*.5)):
            h = width*.5
            turn(O, [(-h, r*.88), (.0, r*.79), (h, r*.88)], BRONZE, ALLOY, n)
            for s in SIDES:
                stripe((0, s*h*.84, 0), r*.88, h*.15, colour, LIT, n)
                if level < 2:
                    cyl((0, s*h*.89, 0), (0, s*h*1.05, 0), r, GOLD, ALLOY, n)
                    cyl((0, s*h*1.04, 0), (0, s*h*1.08, 0), r*.84, NAVY, ALLOY, n)
                    for i in range(4):
                        with place(O, yaw(i*tau/4)):
                            box((0, s*h*1.09, r*.62), (r*.18, h*.13, r*.46),
                                colour if i == 0 else SILVER, LIT if i == 0 else ALLOY, 0)
            if level == 0:
                for j in range(-3, 4):
                    stripe((0, j*h*.2, 0), r*(.812+abs(j)*.018), h*.105, COPPER, ALLOY, n)


def strip(a, b, width, col, level, count=5, mat=TRACE):
    if level == 2:
        bar(a, b, width*1.3, col, LIT)
        return
    for j in range(count):
        bar(mix(a, b, j/count), mix(a, b, (j+.68)/count), width, col, mat)
