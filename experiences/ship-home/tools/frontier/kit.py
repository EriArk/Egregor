# SPDX-License-Identifier: GPL-3.0-or-later
"""Frontier landing kit. Reuse Pier 03's metre-scale Y-up bevel and tube tools."""
from forge import *  # noqa: F401, F403

# Vertex alpha is a finish ID, never transparency. A white value in the last
# four dyed finishes means the unmodified pigment from the island livery.
HULL, STRIPE, FLY, TRIM, PENNANT, GLOW, WINDOW, DECK, LENS, RADAR, FLAG, TRACE = range(9, 21)
INK = "203949"
IRON = "456477"
SHADOW = "152632"
BRASS = "efb265"
COPPER = "bd7143"
IVORY = "ffedcb"
MILK = "ffe7ad"
MINT = "64ffe1"
RED = "eb5346"
CEDAR = "98563e"
TEAK = "c78652"
ROPE = "f7c884"
WHITE = "ffffff"
SIDES = (-1, 1)
BIOMES = ("fen", "reed", "orchard", "autumn", "prism", "ember", "steppe")


def panel(a, b, c, d, color, finish, up=Y):
    """One planar fabric or panel patch. Allow folds and rolled edges."""
    m = meshes[finish]
    n = norm(cross(sub(c, a), sub(d, b)))
    if dot(n, up) < 0:
        n = scale(n, -1)
    w, h = length(sub(a, b)), length(sub(a, d))
    m.quad(m.vertex(a, n, color, 0, 0), m.vertex(b, n, color, w, 0),
           m.vertex(c, n, color, w, h), m.vertex(d, n, color, 0, h))


def face(p, normal, r, c, mat=ALLOY, sides=8, thickness=.012):
    cyl(p, madd(p, normal, thickness), r, c, mat, sides)


def socket(p, radius, height, c=INK, mat=ENAMEL):
    turn(p, [(0, .92*radius), (.1*height, radius), (.89*height, radius),
             (height, .93*radius)], c, mat, 10)


def lantern(p, size=1.0, color=MILK):
    """Hanging tonneau lantern with copper ribs, opal diffuser and tassel."""
    with place(p, tuple(scale(a, size) for a in (X, Y, Z))):
        turn(O, [(-.176, .078), (-.13, .139), (.02, .161), (.136, .129),
                 (.174, .075)], color, LIGHT, 12)
        for s in SIDES:
            socket((0, .158*s-.028, 0), .116, .056, BRASS, ALLOY)
        cyl((0, -.23, 0), (0, -.187, 0), .041, COPPER, ALLOY, 8)
        for i in range(4):
            with place(O, yaw(i*pi/2)):
                tube([(.088, -.167, 0), (.158, -.067, 0), (.165, .02, 0),
                      (.141, .123, 0), (.102, .158, 0)], .008, COPPER, ALLOY, 4)


def festoon(a, b, depth, count, lights=True):
    """Double-sided sewn burgees. Stitches and cord share the same catenary."""
    def point(t):
        return madd(mix(a, b, t), Y, -depth*4*t*(1-t))

    steps = max(count*2, 12)
    tube([point(i/steps) for i in range(steps+1)], .014, INK, CORD, 5)
    for i in range(count):
        t = (i + .5)/count
        p = point(t)
        if lights and i % 3 == 1:
            cyl(p, madd(p, Y, -.13), .012, BRASS, ALLOY, 6)
            lantern(madd(p, Y, -.196), .52)
        else:
            edge = min(.191/length(sub(b, a)), .39/count)
            left, right = point(t-edge), point(t+edge)
            tip = add(p, (.027, -.31 if i % 2 else -.395, .052))
            n = norm(cross(sub(left, tip), sub(right, tip)))
            m = meshes[PENNANT]
            c = ["ff7b54", MILK, "f4b34f", IVORY, "5bd4c2"][i % 5]
            m.tri(m.vertex(left, n, c, 0, 0), m.vertex(right, n, c, 0, 0),
                  m.vertex(tip, n, c, 1, 1))


def pennon(p, width=.94, height=.47):
    """Two forked tails, stitched to the pole. UV.x is distance from the luff."""
    with place(p):
        for s in SIDES:
            end = []
            for i in range(9):
                t = i/8
                y = .086*t*sin(6*t)
                z = .152*t*sin(t*9)
                end.append((width*t, y+s*height*.5, z))
            for i in range(8):
                a, b = end[i:i+2]
                l, h = i/8, (i+1)/8
                c = WHITE if i not in (1, 2) else IVORY
                m = meshes[FLAG if c == WHITE else PENNANT]
                ab = [(p[0]*(1-.24*t**3), p[1]-s*height*.5, p[2])
                      for p, t in ((a, l), (b, h))]
                m.quad(m.vertex(a, Z, c, l, 0), m.vertex(b, Z, c, h, 0),
                       m.vertex(ab[1], Z, c, h, 0), m.vertex(ab[0], Z, c, l, 0))


def trunk(at, w=.73, h=.49, d=.56, dye="f3953d", cargo=False):
    """Rounded enamel sample case. Recessed lid, webbing, latches on both ends."""
    with place(at):
        k = HULL if dye == WHITE else ENAMEL
        box((0, h*.44, 0), (w, h*.84, d), dye, k, .037)
        box((0, h*.85, 0), (w+.012, h*.07, d+.012), INK, ENAMEL, .01)
        box((0, h*.935, 0), (w+.014, h*.13, d+.014), dye, k, .017)
        for side in SIDES:
            x = w*.302*side
            box((x, h*.5+.0025, 0), (.066, h+.005, d+.023), INK, ENAMEL, .009)
            for z in SIDES:
                box((x, h*.74, z*(d*.5+.016)), (.09, .109, .023), BRASS, ALLOY, .007)
            box((side*(w*.5+.006), h*.58, 0), (.018, h*.232, d*.395), INK, ENAMEL, .005)
            box((side*(w*.5+.022), h*.64, 0), (.036, h*.077, d*.32), IVORY, ALLOY, .008)
            box((0, h*.44, side*(d*.5+.003)), (w*.34, h*.26, .014), IVORY, ENAMEL, .003)
            if cargo:
                # Directionless freight stamp, always upright when a tray turns.
                for j in range(3):
                    box((-.083+j*.083, h*.44, side*(d*.5+.013)),
                        (.048, h*(.09+.038*j), .01), INK, ENAMEL, 0)
        if cargo:
            for s in SIDES:
                box((0, .034, d*s*.37), (w+.036, .068, .123), IRON, ENAMEL, .01)


def bottle(p, height=.67, dye=IVORY):
    with place(p):
        turn(O, [(0, .126), (.034, .159), (height*.76, .159),
                 (height*.86, .135), (height*.91, .062)], dye, ENAMEL, 10)
        for t in [.12, .71]:
            cyl((0, height*t, 0), (0, height*t+.032, 0), .164, BRASS, ALLOY, 10)
        cyl((0, height*.91, 0), (0, height, 0), .055, INK, ALLOY, 8)


def seat(p, height, r=.07, dye=INK):
    """Built-up column with hooped shoes, collars and an enamel shaft."""
    with place(p):
        cyl(O, (0, height, 0), r, dye, ENAMEL, 9)
        socket(O, r*1.74, .18, IRON)
        socket((0, .175, 0), r*1.42, .055, BRASS, ALLOY)
        for y in [height-.13, height*.65]:
            socket((0, y, 0), r*1.21, .068, BRASS, ALLOY)
