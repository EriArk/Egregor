# SPDX-License-Identifier: GPL-3.0-or-later
"""Metre-scale fittings for the survey ports, using the original Frontier tools."""
from math import atan2, cos, sin, tau, pi, sqrt
import kit as k

O, X, Y, Z, SIDES = k.O, k.X, k.Y, k.Z, k.SIDES
move, roll, yaw, pitch = k.place, k.roll, k.yaw, k.pitch
paint, tube, hoop, turn, cone = k.box, k.tube, k.hoop, k.turn, k.cyl
wood, metal, enamel, canopy, glow, petal, rope, plain = range(8)
hull, trim, stream, foil, glass, status, window, deck, reveal, lamp, union, display = range(9, 21)
NAVY, EDGE, IRON, BLACK = "21324b", "466183", "607989", "101e35"
SEA, FOAM, TEAL, WAVE = "168786", "50c6b0", "24505d", "61ffed"
BUCKLE, COPPER, GILT, IVORY = "ab5738", "e08348", "ffbf62", "ffe5b8"
PEARL, OIL, RED, LIME, BLUE = "fff4d9", "ffd775", "c94d38", "d6fa79", "66c1ff"
CEDAR, TEAK, WHITE = "904b38", "bf7240", "ffffff"


def bar(p, d, dye=NAVY, tag=enamel):
    paint(p, d, dye, tag, 0.)


def beam(a, b, width, dye=SEA, tag=enamel, depth=None):
    k.beam(a, b, width, depth or width, dye, tag, 0.)


def cap(p, radius, depth, dye, tag=metal, edges=12):
    cone(p, k.madd(p, Z, depth), radius, dye, tag, edges)


def rim(p, radius, gauge, dye=GILT, tag=metal, edges=24, sides=4):
    with move(p, pitch(pi/2)):
        hoop(O, radius, gauge, dye, tag, edges, sides)


def dial(p, radius, color, face, ticks=8):
    """A circular enamel well with inset socket and radial batons."""
    with move(p):
        cap((0, 0, -.067), radius, .058, color, enamel, 24)
        cap((0, 0, -.009), radius*.925, .014, face, plain, 24)
        rim(O, radius*.948, radius*.053, GILT, metal)
        for j in range(ticks):
            with move(O, roll(j*tau/ticks)):
                bar((0, radius*.783, .013),
                    (radius*(.104 if j % 2 == 0 else .057), radius*.16, .021), IVORY, glow)


def pipe(a, b, r, col=COPPER, edges=8):
    """Collared pipe, with the spigot flush at both ends."""
    h = k.length(k.sub(b, a))
    with move(a, k.basis(k.sub(b, a))):
        turn(O, [(0, r), (h, r)], col, metal, edges, False)
        for y in (.065*h, .935*h):
            l = min(h*.055, r*.26)
            turn(O, [(y-l, r), (y-l*.8, r*1.19), (y+l, r*1.19), (y+l, r)], GILT, metal, edges, False)


def torch(p, scale=1., color=OIL, tag=glow):
    with move(p, tuple(k.scale(a, scale) for a in (X, Y, Z))):
        turn(O, [(-.29, .092), (-.23, .172), (.175, .155), (.231, .112)], color, tag, 8)
        turn(O, [(-.344, .113), (-.263, .195), (-.22, .18)], COPPER, metal, 8)
        turn(O, [(.17, .171), (.22, .205), (.29, .087), (.37, .035)], SEA, enamel, 8)
        for x in SIDES:
            bar((x*.13, -.01, .082), (.018, .43, .017), BUCKLE, metal)


def wave(p, r, c=WAVE, tag=glow):
    """The same vertical double bend on lintel, valves and lighter."""
    tube([(p[0]+.32*r*sin(i*pi/4), p[1]+r*(1.-i*.25), p[2]) for i in range(9)], .102*r, c, tag, 5)


def blade(base, aim, w, color, tip, lift=.0, tag=petal):
    m = k.meshes[tag]
    along = k.sub(aim, base)
    side = k.norm(k.cross(along, Z if abs(along[2]) < .2 else Y))
    last = []
    for j in range(4):
        t = j/3
        p = k.madd(k.mix(base, aim, t), Y, lift*sin(t*pi))
        tone = tuple(int((1-t)*c+t*v) for c, v in zip(k.rgb(color), k.rgb(tip)))
        r = max(.012, sin(t*pi))*w
        row = []
        for s in (-1., .0, 1.):
            point = k.madd(k.madd(p, side, s*r), Y, (.24 if s == 0 else 0)*r)
            n = k.norm(k.add(k.scale(side, s*.43), (.0, .77, .65)))
            row.append(m.vertex(point, n, k.shade(tone, 1 if s==0 else .84), s, t))
        if last:
            m.connect(last, row)
        last = row


def bloom(p, w=1.):
    """A little orbital nursery in a hammered vessel."""
    with move(p, tuple(k.scale(a, w) for a in (X, Y, Z))):
        turn(O, [(0, .25), (.12, .29), (.48, .364), (.554, .414), (.6, .385)], SEA, enamel, 10)
        turn(O, [(.481, .373), (.526, .411)], GILT, metal, 10, False)
        turn(O, [(.596, .345), (.606, .326)], BLACK, plain, 10)
        for i in range(18):
            a = i*2.4
            size = .32+.23*sin(3.6*a)+.04*i/18
            blade((.15*sin(a), .596, .15*cos(a)), (size*sin(a), 1.41-size, size*cos(a)),
                  .081, "125364", ["99d962","48d7a4","d7eb74"][i%3], .17)
        for j in range(3):
            base = (.174*sin(2.1*j), 1.06+.134*j, .167*cos(2.1*j))
            beam((0, .6, 0), base, .018, FOAM, petal)
            for i in range(5):
                end = k.add(base, (.122*sin(i*tau/5), .084, .115*cos(i*tau/5)))
                blade(base, end, .037, "e85739", "ffe075", .034)
            k.ell(base, (.062, .09, .062), OIL, glow, 6, 3)
