#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Personal props, freight containers and hardware for the moving cast."""
from foundry import (
    ALLOY, CANVAS, ENAMEL, LIT, PLAIN, WOOD, O, X, Z, box, cyl, hoop, part,
    pi, pitch, place, rounded, sys, turn, yaw,
)

GILT = "d4944e"
PAPER = "ffebbd"
INK = "24444b"


def suitcase():
    rounded(O, (.425,.341,.46), "975132", CANVAS, .031,.024,4)
    rounded((0,.151,0), (.441,.051,.477), "c1824d", WOOD, .024,.007,3)
    for z in (-.148,.148):
        rounded((0,0,z), (.439,.347,.033), "512f22", CANVAS,.013,.007,2)
        box((-.224,.063,z),(.014,.064,.051),GILT,ALLOY,.004)
        box((-.233,.058,z),(.007,.038,.023),INK,ALLOY,.002)
    box((-.217,.046,0),(.016,.106,.172),PAPER,PLAIN,.006)
    for y,w in [(.068,.12),(.05,.074),(.027,.104)]:
        box((-.227,y,.06-w*.5),(.004,.009,w),INK,PLAIN,0)


def ticket():
    box(O,(.15,.19,.004),PAPER,PLAIN,.001)
    for side in (-1,1):
        z=.0024*side
        box((0,.078,z),(.144,.025,.001),"af572c",PLAIN,.0002)
        for i in range(5):
            w=[.108,.08,.11,.07,.121][i]
            box(((-.061+w*.5)*side,.039-.016*i,z),(w,.006,.001),INK,PLAIN,0)
        box((0,-.062,z),(.12,.017,.001),"b88e57",PLAIN,0)


def parcel():
    rounded(O,(.201,.151,.162),"be7d43",CANVAS,.01,.006,2)
    box((0,0,.0),(.021,.155,.166),PAPER,CANVAS,.003)
    box((0,0,.0),(.205,.155,.021),PAPER,CANVAS,.003)
    box((.045,.077,.038),(.056,.003,.036),PAPER,PLAIN,0)
    for i in range(3):
        box((.045,.08,.031+i*.007),(.038,.002,.004),INK,PLAIN,0)


def driver():
    # Tool points along +Z, grip at the origin. Location of the tip is fixed
    # to the same hub as the rotor in west/workshop.py.
    with place(O,pitch(pi*.5)):
        turn(O,[(-.069,.017),(-.064,.023),(-.056,.026),(.018,.021),
                (.032,.017),(.049,.022)],"603622",WOOD,12)
        for h in (-.058,.036):
            cyl((0,h,0),(0,h+.012,0),.025,GILT,ALLOY,12)
        turn((0,.047,0),[(0,.018),(.015,.012),(.026,.008),(.146,.006)],"a4bbc4",ALLOY,12)
        box((0,.196,0),(.017,.014,.005),"5e6e7a",ALLOY,.001)


def bake(out):
    from detail import lift
    lift.build(out)
    for name,build in (("stock",suitcase),("ticket",ticket),("parcel",parcel),("driver",driver)):
        with part(out,"detail/_"+name):
            build()
    with part(out,"detail/_seal"):
        box((0,0,0),(.02,.082,.103),GILT,ALLOY,.005)
        box((-.011,0,0),(.008,.048,.073),"f9ac36",LIT,.003)


if __name__ == "__main__":
    bake(sys.argv[1])
