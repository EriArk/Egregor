# SPDX-License-Identifier: GPL-3.0-or-later
"""Skyharbour castings in dock metres. Shared with the original Pier and Lantern."""
from contextlib import contextmanager
from math import cos, pi, sin, tau

from kit import (ALLOY, CORE, ENAMEL, LIGHT, MIDDLE, NEAR, O, SIDES, X, Y, Z, add,
                 beam, box, cyl, ell, f, level, mix, pitch, place, roll, tube, turn, yaw)
from joinery import jewel, ring
from mill import blade

RUBBER, STRIPE, GLASS, IRON, HULL = 3, 5, 6, 7, 8
EGG, PAINT, GILT, COPPER, BRONZE = "fff1ca", "fff6ef", "edb462", "c57443", "98552f"
DARK, SOOT, INK, METAL, STEEL = "29344a", "201f2a", "13192b", "95a4b5", "50617c"
LIGHTS = ("ff6847", "ffd46c", "52f6c1")
FAMILY = {
    "cinder": ("ffab43", "902f1b", "ffc86a"),
    "prism": ("d9c6ff", "4a487e", "a8ddff"),
    "sounding": ("57e5cc", "12576a", "9fffee"),
}
# The colour alpha lane of a light is never opacity. Match marine.gdshader.
CHASE, PORT, UPPER, STARBOARD, BOOT, LATCH = range(10, 16)
PRESSURE = 16  # + port, upper or starboard index


@contextmanager
def signal(tag):
    mesh = f.meshes[LIGHT]
    start = len(mesh.col)
    yield
    for i in range(start + 3, len(mesh.col), 4):
        mesh.col[i] = tag / 255.


def bar(p, size, c=DARK, mat=IRON):
    box(p, size, c, mat, 0.)


def stay(a, b, width, c=BRONZE, mat=ALLOY, depth=None):
    beam(a, b, width, depth or width, c, mat, 0.)


def trim(p, r, h, c, mat=ALLOY, n=12, caps=False):
    turn(p, [(-h*.5, r), (h*.5, r)], c, mat, n, caps)


def hoop_band(y, radius, t, h, c=GILT, mat=ALLOY, n=16):
    ring(radius, [(-t, y-h), (0, y-h), (0, y+h), (-t, y+h)], c, mat, n)


def lens(p, r, thickness, tint, mat=LIGHT, n=10):
    # A rolled disc along +Z. Use a real bezel, visible even when unpowered.
    with place(p, pitch(pi*.5)):
        turn(O, [(-.38*thickness, r*1.13), (thickness*.28, r*1.21),
                 (thickness*.51, r*1.09)], BRONZE, ALLOY, n)
        turn(O, [(thickness*.48, r), (thickness*.85, r*.94),
                 (thickness, r*.72)], tint, mat, n)


def screw(p, n, size=.035):
    cyl(p, add(p, f.scale(n, size*.56)), size, GILT, ALLOY, 6)


def lugs(y, rx, rz, count, size, n=Y, offset=0.):
    for i in range(count):
        a = tau*i/count + offset
        screw((rx*cos(a), y, rz*sin(a)), n, size)


def gear(p, r, t, teeth, ink=COPPER):
    # A bored wheel, viewed along +Z, with a web between the rim and hub.
    with place(p, pitch(pi*.5)):
        hoop_band(0., r*.90, r*.11, t*.47, ink, ALLOY, teeth*2)
        trim(O, r*.273, t*1.42, GILT, ALLOY, 10, True)
        for i in range(teeth):
            with place(B=yaw(i*tau/teeth)):
                bar((0, 0, r*.924), (2.44*r/teeth, t*.92, r*.151), ink, ALLOY)
                if i%2 == 0:
                    bar((0, 0, r*.492), (r*.107, t*.62, r*.636), BRONZE, ALLOY)
        trim((0, t*.746, 0), r*.13, t*.18, SOOT, IRON, 6, True)
