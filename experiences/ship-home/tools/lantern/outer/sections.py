# SPDX-License-Identifier: GPL-3.0-or-later
"""Cross-sections of Lantern's pressure shell, in metres. The approach is from -Z."""
from math import cos, pi, sin, tau

from foundry import ALLOY, ENAMEL, O, Y, add, basis, meshes, norm, pitch, place, rounded, shade

DARK = "172e36"
RUBBER = "1f2c32"
IRON = "354553"
GUN = "4e6270"
LEAD = "637582"
DECK = "696b6c"
SHELL = "f1dfba"
PETROL = "16565a"
GLAZE = "287076"
EDGE = "497b7d"
COPPER = "b96e46"
BURNISHED = "915132"
BRASS = "e9ab65"
HONEY = "ffd083"
CREAM = "ffe4a0"
MINT = "9bfdec"
SIDES = (-1, 1)


def bolt(p, normal=Y, r=.02, c=BRASS, n=6):
    """Low round-headed fastener on a face, culled on the reverse."""
    mesh = meshes[ALLOY]
    with place(p, basis(normal)):
        tip = mesh.vertex((0, r * .44, 0), Y, c, .5, .5)
        ring = []
        for i in range(n):
            a = tau * i / n
            x, z = cos(a), sin(a)
            ring.append(mesh.vertex((x * r, 0, z * r), (.8*x, .6, .8*z), shade(c, .76), x, z))
        for i in range(n):
            mesh.tri(tip, ring[i - 1], ring[i])


def face(p, w, h, depth, c, mat=ENAMEL, r=.07, b=.013, n=3):
    with place(p, pitch(-pi / 2)):
        rounded(O, (w, depth, h), c, mat, r, b, n)


def plan(a, b, n):
    """A rounded-rectangle perimeter, expressed as fillet centres and outward normals."""
    for j, (x, z) in enumerate(((a, b), (-a, b), (-a, -b), (a, -b))):
        for i in range(n + 1):
            angle = pi / 2 * (j + i / n)
            yield x, z, cos(angle), sin(angle)


def loft(a, b, profile, c, mat=ENAMEL, n=6, caps=False, depth=1.):
    """Sweep a radius vs. height profile around a fixed fillet-centre rectangle.

    Offsetting the corners and the straights by the same distance lets the
    bulbous windows, their mullions and the roof drip rail meet precisely.
    """
    mesh = meshes[mat]
    outline = tuple(plan(a, b, n))
    last = []
    for j, level in enumerate(profile):
        y, r = level[:2]
        col = shade(c, level[2]) if len(level) > 2 else c
        down, up = profile[max(0, j - 1)], profile[min(j + 1, len(profile) - 1)]
        before = norm((y - down[0], down[1] - r, 0))
        after = norm((up[0] - y, r - up[1], 0))
        nx, ny, _ = norm(add(before, after))
        row = []
        for x, z, dx, dz in outline:
            p = (x + r*dx, y, (z + r*dz)*depth)
            normal = nx * dx, ny, nx * dz
            if depth != 1.:
                normal = norm((normal[0], normal[1], normal[2]/depth))
            row.append(mesh.vertex(p, normal, col, p[0] + p[2], y))
        row.append(row[0])
        if last:
            mesh.connect(last, row)
        if caps and j in (0, len(profile) - 1):
            ny = 1 if j else -1
            centre = mesh.vertex((0, y, 0), (0, ny, 0), col, 0, 0)
            fan = [mesh.vertex((x + r*dx, y, (z + r*dz)*depth), (0, ny, 0), col, x+r*dx, (z+r*dz)*depth)
                   for x, z, dx, dz in outline]
            for i in range(len(fan)):
                mesh.tri(centre, fan[i - 1], fan[i])
        last = row


def arch(plan_x, spring, profile, c, mat=ENAMEL, n=10):
    """Open-bottom continuous reveal. Profile holds depth, fillet radius and tint.

    Concentric fillets around the shoulder keep the same width of trim
    through the change from the vertical jambs to the horizontal lintel.
    """
    mesh = meshes[mat]
    last = []
    for j, level in enumerate(profile):
        z, r = level[:2]
        col = shade(c, level[2]) if len(level) > 2 else c
        back, front = profile[max(0, j - 1)], profile[min(len(profile) - 1, j + 1)]
        nx, nz, _ = norm(add(norm((z - back[0], back[1] - r, 0)), norm((front[0] - z, r - front[1], 0))))
        row = []
        for side in SIDES:
            for i in range(n + 2):
                t = i if side == -1 else n+1-i
                a = max(0, t - 1) / n * pi / 2
                dx, dy = side*cos(a), sin(a)
                x = side * plan_x + r*dx
                y = spring + r*dy if t else 0
                row.append(mesh.vertex((x, y, z), (nx*dx, nx*dy, nz), col, y+x, z+r))
        if last:
            mesh.connect(last, row)
        last = row
