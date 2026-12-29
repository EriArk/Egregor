# SPDX-License-Identifier: GPL-3.0-or-later
"""Slipway fittings. All bearing axes and pin centres are in metres."""
from joinery import *

# Keep these in Drive.Joint order. Deck and the separate cargo share zero.
(DECK, TOWER, JIB, DRUM, CROWN, SHEAVE, SLEEVE, ROD, FALL, HEAD, PORT,
 STARBOARD, WHEEL, POINTER, PINION, SLING) = range(16)
# The first nine finishes are the pier's. COAT and TRIM take the island livery.
TRIM, UP, SLEW, DOWN, WORK, PUNCH, LENS = range(9, 16)
BONE, PAINT, MOSS, CREAM = "ffebbe", "fcfffa", "205054", "fff2cb"
GUN, BLUE, OXIDE, BRASS = "233047", "167886", "af4a29", "d99851"
SAFETY, VERMILION, NICKEL = "ffb837", "f05530", "dce8f0"
OAK, OILED, TAR, ROPE = "bf7240", "854531", "1a212e", "ffe4a8"
HELM = (1.35, 1., -2.8)
DIAL = (1.485, 1.294, -2.455)
PIVOT = (4.65, 0, -4.35)
VIEW = yaw(-pi/2)
PIN = pitch(pi/2)
ACROSS = roll(-pi/2)
SPAN, PITCH = 4.35, .185


def bar(a, b, w, d, c, m=ALLOY):
    beam(a, b, w, d, c, m, 0)


def plate_xy(p, size, colour, mat, r=.047, b=.009):
    plate(p, size, colour, mat, r, b, 2)


def stud(p, r=.022, c=GOLD):
    disc(p, r, c, ALLOY, r*.77, 6)


def race(p, r, w, d, c, mat=ALLOY, n=24, start=0., end=tau):
    """A short turned hoop, axle +Z. Ends specified as angles from +Y."""
    a, b = w*.5, d*.5
    with place(p, pitch(-pi*.5)):
        ring(r, [(-a,-b),(a,-b),(a,b),(-a,b)], c, mat, n, start, end)


def fin(points, z, thickness, c, mat=ENAMEL):
    """Extrude a convex sheet through Z. Independent face and return normals."""
    m = meshes[mat]
    pts = [(x, y, z) for x, y in points]
    if sum(cross(pts[i-1], p)[2] for i, p in enumerate(pts)) < 0:
        pts.reverse()
    for s in SIDES:
        row = [m.vertex(madd(p, Z, s*.5*thickness), scale(Z, s), c,
                        p[0]*.56, p[1]*.56) for p in pts]
        for j in range(2, len(row)):
            m.tri(row[0], row[j-1], row[j])
    for i, p in enumerate(pts):
        q = pts[i-1]
        n = norm(cross(sub(p, q), Z))
        m.quad(*(m.vertex(madd(a, Z, s*.5*thickness), n, shade(c, .83), a[0], a[1])
                 for s, a in ((1, p), (1, q), (-1, q), (-1, p))))


def chevron(p, w, h, thick, c=IVORY, mat=LIGHT):
    with place(p):
        for side in SIDES:
            fin([(0,0), (w*side*.5,-h), (w*side*.5,-h+thick), (0,thick)], 0, .006, c, mat)


def stamp(p, r, c=GUN, n=18):
    """The same raised brass punch as on the destination's landing dial."""
    disc(p, r*1.135, GOLD, ALLOY, r*.24, n)
    m = meshes[PUNCH]
    centre = m.vertex(add(p, (0,0,.003)), Z, c, .5, .5)
    last = None
    for j in range(n+1):
        x, y = cos(tau*j/n), sin(tau*j/n)
        point = m.vertex(add(p,(r*x,r*y,.003)), Z, c, .5+.5*x,.5-.5*y)
        if last is not None:
            m.tri(centre, last, point)
        last = point


def cog(teeth, radius, depth, start, c=BRASS, mat=ALLOY):
    """Constant circular pitch, with a narrow land at each tooth tip."""
    root = radius - .0115
    race(O, root-.016, .032, depth, c, mat, teeth*2)
    for i in range(teeth):
        with place(O, roll(start + i*tau/teeth)):
            fin([(-.013, root-.003),(.013, root-.003),(.008, radius+.009),
                 (-.008, radius+.009)], 0, depth, c, mat)


def grease(points, r=.015, c=TAR):
    tube(points, r, c, PLAIN, 6)
    for a, b in ((points[0], points[1]), (points[-1], points[-2])):
        cyl(a, madd(a, norm(sub(b, a)), r*2.8), r*1.56, BRASS, ALLOY, 8)


def arc_xy(p, r, start, end, steps=8):
    return [add(p, (r*cos(t), r*sin(t), 0))
            for t in (start+i*(end-start)/steps for i in range(steps+1))]
