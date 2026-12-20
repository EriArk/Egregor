# SPDX-License-Identifier: GPL-3.0-or-later
"""Metalwork, shades and greenery shared by the western rooms."""
from math import cos, pi, sin, tau
from random import Random

from forge import (ALLOY, ENAMEL, LEAF, LIGHT, O, POT, WOOD, Y, Z, add, basis,
                   cyl, ell, hoop, madd, meshes, norm, pitch, place, roll,
                   scale, shade, tube, turn, yaw)

BRASS, COPPER = 'd29a59', 'b96e46'
NAVY, TEAL, IVORY, HONEY = '172e36', '16565a', 'f1dfba', 'ffd68b'


def rivet(p, r=.014, c=BRASS, axis=Z, sides=7):
    m = meshes[ALLOY]
    with place(p, basis(axis)):
        top = m.vertex((0, r * .48, 0), Y, c, .5, .5)
        edge = []
        for j in range(sides):
            u, v = cos(tau * j / sides), sin(tau * j / sides)
            edge.append(m.vertex((r*u, 0, r*v), (u*.8, .6, v*.8), shade(c, .77), u, v))
        for j in range(sides):
            m.tri(top, edge[j-1], edge[j])


def star(p, r, light=True):
    """Inlaid compass rose. Four broad shoulders sweep into needle tips."""
    with place(p, pitch(pi/2)):
        turn(O, [(-.008, r), (.006, r), (.011, .93*r)], BRASS, ALLOY, 24)
        turn(O, [(.011, r*.91), (.014, r*.91)], '4f2d23', ALLOY, 24)
        m = meshes[LIGHT if light else ALLOY]
        ink = HONEY if light else 'efb972'
        mid = m.vertex((0, .026, 0), Y, ink, .5, .5)
        edge = []
        for j in range(24):
            a = j*tau/24
            w = (1., .42, .29, .26, .29, .42)[j%6] * r * .855
            edge.append(m.vertex((w*cos(a), .015, w*sin(a)), Y, ink, cos(a), sin(a)))
        for j in range(len(edge)):
            m.tri(mid, edge[j-1], edge[j])


def sconce(p):
    """A pear-shaped caged station lantern, attached to a wall behind -Z."""
    with place(p):
        cyl((0, 0, -.036), (0, 0, .082), .076, NAVY, ENAMEL)
        cyl((0, 0, .044), (0, 0, .087), .081, BRASS, ALLOY)
        glass = [(-.122, .05), (-.079, .088), (-.039, .103),
                 (0, .109), (.055, .096), (.094, .074)]
        with place((0, 0, .126)):
            turn(O, glass, HONEY, LIGHT, 14)
            turn(O, [(.087, .092), (.099, .091), (.115, .061),
                     (.12, .038), (.128, .026), (.155, .017)], COPPER, ALLOY, 14)
            turn(O, [(-.16, .016), (-.146, .03), (-.136, .038),
                     (-.124, .063), (-.114, .066)], BRASS, ALLOY, 12)
            for j in range(4):
                with place(O, yaw(tau*j/4 + pi*.25)):
                    tube([(r+.001, y, 0) for y, r in glass], .005, BRASS, ALLOY, 5)


def foliage(p, height, spread, seed, flowers=False, cascade=False):
    """Broad folded leaves on branching stems, with short drooping runners on shelves."""
    rng = Random(seed)
    m = meshes[LEAF]

    def leaf(at, direction, fall, size, color):
        with place(at, yaw(direction)), place(O, pitch(fall)):
            last = []
            for i in range(5):
                t = i * .25
                w = (.007, .31, .34, .21, .006)[i] * size
                row = []
                for j in (-1, 0, 1):
                    point = (w*j, size * (.215*sin(pi*t)-.095*abs(j)*sin(pi*t)), size*t)
                    normal = norm((j*.36, 1, -.52*cos(t*pi)))
                    tint = shade(color, (.84 + .16*t) * (1.19 if not j else 1))
                    row.append(m.vertex(point, normal, tint, j*.5+.5, t))
                if last:
                    m.connect(last, row)
                last = row

    def bloom(at, a):
        with place(at, yaw(a)), place(O, pitch(.74)):
            for i in range(7):
                with place(O, yaw(i*tau/7)):
                    ell((0, 0, .02), (.009, .005, .017), 'fff1d8', ENAMEL, 5, 3)
            ell((0, .005, 0), (.012, .008, .012), 'ef9b33', ENAMEL, 7, 3)

    def point(t, v, s):
        if cascade:
            return (sin(s)*t*.041, .055*sin(t*pi)-height*max(t-.25, 0)**1.27, spread*min(1, t*3.6))
        return (.055*t*sin(2*t+s), height*(t-.14*t*t), spread*t*min(1., .18+v))

    with place(p):
        for j in range(5 if cascade else 13):
            a = (j*.51 - 1.1) if cascade else j*2.4
            v = rng.uniform(.42, 1.02)
            length = rng.uniform(.69, 1.07)
            with place(O, yaw(a)):
                nodes = [point(i*length/6, v, j) for i in range(7)]
                tube(nodes, [.007, .006, .005, .004, .003, .003, .002], '62592c', WOOD, 4)
                for i in range(1, 7):
                    angle = (-1 if i%2 else 1) * rng.uniform(.25, 1.54)
                    fall = (1.1 if cascade else .03) + rng.uniform(-.52, .38)
                    size = (.107 if cascade else min(.216, .118+height*.084))*rng.uniform(.69, 1.14)
                    leaf(nodes[i], angle, fall, size, rng.choice(('74933c','426526','51752d','94ad43','418044')))
                if flowers and j % 2:
                    upper = add(nodes[-1], (0, .09, 0))
                    cyl(nodes[-1], upper, .0034, '748931', LEAF, 4)
                    bloom(upper, 0)


def planter(p, seed, tall=False):
    """A copper sleeve, flared lip and dark filled planting pot."""
    with place(p):
        turn(O, [(.01, .203), (.041, .228), (.415, .228), (.456, .238)], '87472d', WOOD, 20)
        turn(O, [(.005, .225), (.011, .236), (.054, .236), (.061, .228)], BRASS, ALLOY, 20)
        turn(O, [(.407, .232), (.412, .24), (.466, .24), (.47, .226)], BRASS, ALLOY, 20)
        turn(O, [(.471, .205), (.475, .205)], '3b2c24', POT, 18)
        star((0, .248, .231), .082)
        if tall:
            tube([(0, .467, 0), (.038, .71, -.01), (0, .96, 0)], [.038, .025, .019], '74402b', WOOD)
            foliage((0, .91, 0), .68, .258, seed, True)
        foliage((0, .459, 0), .282, .18, seed+1, not tall)
