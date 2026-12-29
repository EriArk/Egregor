# SPDX-License-Identifier: GPL-3.0-or-later
"""The family resemblance. Eyes live in a soft hood over the muscular foot."""
from math import sin, cos, pi, sqrt
from pathlib import Path
import sys

from sculpt import (Sculpt, Y, Z, SKIN, NACRE, LIGHT, INK, SPARK, BIB,
                    SILK, GLASS, JEWEL, wash, bend)
import shells

# Flank shadow, mantle, crown, cheek, fin base, fin, tip, iris, young shell.
COATS = {
    'orchard': ('be5745','ffae52','ffe990','ff6b60','127977','54d99e','ffdd48','148f86','eb4742'),
    'autumn':  ('367284','56c4a9','c8f6bc','fe8e7e','c2532a','ff982e','ffe17c','2d9392','f89127'),
    'prism':   ('3f467f','8277d6','e8bcfc','ff819e','1165a0','58e1ed','fff5b2','1793b5','72ddeb'),
    'fen':     ('155463','36ac98','bcf0bb','ff9f80','664090','c682dc','fff37e','1e87a0','8e6ccd'),
    'reed':    ('b85d38','f69c44','ffed9b','f87657','1f8473','a5df54','fff583','128281','72ca83'),
    'steppe':  ('a74540','f27763','ffc08c','ed4954','274986','4cbcf2','ffdf89','2874af','df9940'),
    'ember':   ('7d3047','e75440','ff9e57','b23543','a32639','ff6f27','ffe258','d6752e','5b4567')
}
IVORY, DEEP = 'fff5cb', '241836'


def mantle(m, coat):
    shadow, skin, crest, blush, base, fin, tip, iris, _ = coat

    # Scalloped sole with a thin coloured piping. Low lobes stay on the film.
    def foot(t, a):
        angle = pi*(t-.5)*.999
        lobe = cos(8*a+.25*cos(4*a))
        r = cos(angle)*(1.+.054*lobe)
        return (r*168*cos(a), 19+43*sin(angle)+5*lobe*r, 8-r*201*sin(a))

    m.grid(8, 40, foot, wash(base, base, tip, skin, shadow), SKIN, 0, keep=(5, 20))

    def waist(x, y, z):
        return (x*(1.-y*.0015), y, z+y*.20)

    m.egg((0, 94, 24), (142, 92, 155), wash(shadow, shadow, skin, crest), SKIN,
          bend(0, 1, .17, .53), (10, 20), deform=waist, keep=(4, 10))
    m.egg((0, 69, 139), (107, 58, 58), wash(shadow, 'ffe1ac', IVORY), BIB,
          bend(1, 3), (8, 14), keep=(4, 8))

    # Tuck the chin slightly in and bulge the cheeks.
    def bean(x, y, z):
        return (x*(1.-.0012*y), y-.00045*x*x, z+.066*y)
    def face(x, y, depth=0.):
        # Invert the two small cheek deformations so the paint cannot
        # detach at the sides of the hood or while the character turns.
        h = y-153.
        for _ in range(3):
            u = x/(1.-.0012*h)
            h = y-153.+.00045*u*u
        z = 124.+.066*h+92.*sqrt(max(.0, 1.-(u/135.)**2-(h/97.)**2))
        return (x, y, z+depth)

    m.egg((0, 153, 124), (135, 97, 92), wash(shadow, skin, skin, crest, crest),
          SKIN, 3, (14, 24), deform=bean, keep=(7, 12))
    for i, s in enumerate((-1, 1)):
        # Soft cheek patches slope back against the curve of the face.
        m.egg((0, 0, 0), (23, 10, 4), wash(skin, blush, blush), BIB, 3,
              (4, 10), deform=lambda x, y, z: face(s*93+x, 136+y, z), keep=(3, 6))
        for x, y, size in ((101, 139, 3.2), (92, 142, 2.1), (106, 131, 1.8)):
            m.pearl(face(s*x, y, 4.), size, IVORY, BIB, 3, 0)
        # Eyes are articulated cups with glacier-green lower rims and two
        # stationary catchlights each. Keep the pupil legible in the low LOD.
        eye, pupil = 4+i, 6+i
        m.egg((60*s, 177, 191), (43, 46, 32), wash(shadow, IVORY, IVORY, skin),
              BIB, eye, (8, 14), keep=(5, 8))
        m.egg((60*s, 179, 201), (36, 40, 29), wash(iris, DEEP, DEEP), INK, eye,
              (10, 16), keep=(6, 9))
        m.egg((58*s, 179, 213), (30, 34, 21), wash(tip, iris, DEEP, DEEP, DEEP),
              INK, pupil, (8, 14), keep=(4, 8))
        m.egg((58*s, 182, 221), (25, 27, 15), wash('342346', '15142a', '2b2141'),
              INK, pupil, (7, 12), lod=1)
        m.egg((58*s-10, 195, 234), (9, 10, 4), 'ffffed', SPARK, pupil, (5, 8),
              keep=(3, 5))
        m.pearl((58*s+12, 177, 235), 4.7, 'b8faff', LIGHT, pupil, 1)
        m.pearl((58*s-7, 158, 229), 3.2, IVORY, SPARK, pupil, 0)
        # A short eyebrow and a line of small nacreous spots.
        m.sweep([face(42*s, 221), face(56*s, 225), face(72*s, 223)],
                lambda t: .35+2.4*sin(pi*t)**.6, shadow, BIB, 3, (6, 5), axis=Y, lod=1)
        for x, y, size in ((14, 229, 4), (27, 234, 3)):
            m.pearl(face(s*x, y), size, IVORY, BIB, 3, 1)

        # The front pair of pads paddle in opposite phases. Both root into
        # the foot even when the hood reaches up to the pilot.
        palm = [(s*57, 30, 121), (s*99, 41, 183), (s*90, 46, 232), (s*67, 51, 246)]
        m.sweep(palm, lambda t: (3+34*sin(pi*t)**.39, 2+22*sin(pi*t)**.38),
                wash(shadow, skin, crest, tip), SKIN, bend(0, 16+i, .05, .58), (12, 9),
                axis=Y, keep=(6, 5))
        for x, y, z, size in ((97, 78, 216, 5), (87, 80, 224, 3.5), (78, 76, 234, 3)):
            m.pearl((s*x, y, z), size, IVORY, BIB, 16+i)
    m.sweep([face(-23, 141), face(-15, 134), face(0, 131),
             face(15, 134), face(23, 141)],
            lambda t: .65+2.9*sin(pi*t)**.43, '723244', INK, 3, (12, 6), axis=Y, keep=(5, 4))
    m.egg((0, 227, 188), (7, 11, 4), IVORY, JEWEL, 3, (6, 8), lod=1,
          deform=lambda x, y, z: (x, y, z-1.16*y))


def limbs(m, kind, coat):
    shadow, skin, crest, blush, base, fin, tip, iris, _ = coat
    for i, s in enumerate((-1, 1)):
        joint = bend(8+i, 10+i, .34, .79)
        # Bilateral rhinophores have a dark rooted stalk, fine webbing
        # half way up and an exposed contracting beacon.
        reach = dict(autumn=148, prism=118, fen=160, steppe=126, ember=133).get(kind, 144)
        high = dict(orchard=302, autumn=275, prism=310, fen=265, reed=312,
                    steppe=273, ember=287)[kind]
        tip_pos = (s*reach, high, 159)
        path = [(72*s, 191, 107), (s*106, 242, 112),
                (s*(reach-5), high-12, 132), tip_pos]
        m.sweep(path, lambda t: 20.-t*13.+3.*cos(6.*t), wash(shadow, skin, fin, base),
                SKIN, joint, (12, 9), axis=Z, keep=(6, 5))
        if kind in ('orchard', 'reed', 'prism'):
            m.leaf([(s*105, 241, 113), (s*(reach+5), high-30, 115),
                    (s*(reach+29), high-4, 118)], 13., [base, fin, tip],
                   joint, axis=Y, shape=(8, 6))
        m.egg((s*reach, high-5, 151), (19, 19, 19), wash(base, fin, tip), SILK,
              10+i, (6, 10), keep=(3, 5))
        m.egg(tip_pos, (16, 20, 16), wash(blush, tip, IVORY), LIGHT, 10+i,
              (8, 10), keep=(4, 6))
        m.pearl((s*reach-5, high+10, 170), 4.4, IVORY, SPARK, 10+i)
        wing = bend(12+i, 14+i, .20, .82)
        length = dict(autumn=264, prism=271, reed=245, steppe=224).get(kind, 236)
        crest_y = dict(autumn=180, prism=138, fen=160, reed=164, ember=133).get(kind, 120)
        # Distinct fan rhythms. The inner feathers tuck behind the whiskers.
        count = dict(autumn=4, prism=2, reed=4, steppe=2).get(kind, 3)
        for k in range(count):
            f = k/(count-1)
            path = [(s*100, 80, 23-50*f), (s*152, 95, 23-76*f),
                    (s*(length-47-17*f), 93+(crest_y-108)*.58-15*f, 26-112*f),
                    (s*(length-52*f), crest_y-63*f, 11-151*f)]
            width = (24 if kind == 'reed' else 38)*(1.-.28*f)
            m.leaf(path, width, [base, fin, fin, tip], wing, axis=(0, .53, .84),
                   thick=.29, vein=IVORY if k == 0 else None, shape=(10, 8))
        for k in range(3):
            m.egg((s*(138+k*12), 108+4*k, 12-k*16), (9-1.5*k, 6, 6),
                  tip, JEWEL, 12+i, (4, 6), lod=1)


def nursery(m, coat):
    shadow, skin, crest, blush, base, fin, tip, iris, shell = coat
    # The scale lies free on the film. It is not part of the adult's shell.
    cx, cy, cz = m.pivots[22]
    m.egg((cx, cy, cz), (33, 10, 23), wash(base, fin, IVORY), GLASS, 22, (6, 10),
          deform=lambda x, y, z: (x, y+.43*x, z-.22*x))
    m.egg((cx, cy+7, cz), (21, 8, 16), wash(tip, IVORY), LIGHT, 22, (5, 8),
          deform=lambda x, y, z: (x, y+.43*x, z-.22*x))
    for i, s in enumerate((-1, 1)):
        joint = 23+i
        x, y, z = m.pivots[joint]
        m.egg((x, y-5, z), (42, 19, 46), wash(shadow, skin, crest), SKIN, joint, (5, 9))
        m.egg((x, y+28, z-14), (36, 37, 36), wash(base, shell, tip), NACRE, joint,
              (6, 10), keep=(4, 6))
        m.egg((x, y+14, z+21), (36, 25, 24), wash(skin, crest), BIB, joint, (6, 10))
        for direction in (-1, 1):
            m.egg((x+direction*15, y+19, z+42), (9, 11, 7), DEEP, INK, joint, (5, 8))
            m.pearl((x+direction*15-2, y+23, z+48), 3, IVORY, SPARK, joint, 1)
            m.leaf([(x+direction*15, y+25, z+11), (x+direction*29, y+45, z+18),
                    (x+direction*33, y+57, z+25)], 8., [fin, tip], joint,
                   shape=(5, 5), lod=1)
        m.pearl((x-14*s, y+59, z-11), 6., IVORY, JEWEL, joint, 1)


def main(out, species):
    for kind in species or COATS:
        m = Sculpt()
        coat = COATS[kind]
        mantle(m, coat)
        limbs(m, kind, coat)
        nursery(m, coat)
        getattr(shells, kind)(m)
        m.dump(out/(kind+'.bin'))


if __name__ == '__main__':
    main(Path(sys.argv[1]), sys.argv[2:])
