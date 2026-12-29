# SPDX-License-Identifier: GPL-3.0-or-later
"""Handmade enamel signs. No characters, lettering or invented services."""
from math import pi
from forge import O, box, place, roll, yaw
from casting import disk, rim, slab
from joinery import (BRASS, COPPER, CREAM, FIR, GOLD, HONEY, INK, IRON, METAL, OAK, PAINT, SEA,
                     SHADE, SIDES, SIGNAL, SOAP, SUN, WOOD, bay, edge, ellipse, petal, plaque,
                     tablet)


def badge(slot,r):
    # A scored oval loaf, a survey rose and the first two true leaves.
    signal = SIGNAL+slot
    if slot==0:
        edge(ellipse(0,-.224*r,.005,.79*r,.133*r,8,pi,2*pi),.102*r,GOLD)
        body = ellipse(0,-.166*r,0,.754*r,.652*r,14)
        tablet(body,SUN,signal)
        for i in (-1,0,1):
            petal((i*.34*r-.05*r,.412*r if not i else .328*r,.009),pi-.405,
                  .078*r,.364*r if not i else .298*r,COPPER,METAL,.008)
    elif slot==1:
        rim(O,.498*r,.063*r,BRASS,METAL,16,4)
        for i in range(8):
            petal((0,0,.014),i*pi/4,.175*r if i%2==0 else .103*r,
                  r*(.844 if i%2==0 else .663),SUN if i%2==0 else GOLD,
                  signal if i%2==0 else METAL,.023)
        disk((0,0,.033),r*.144,.014,COPPER,METAL,8)
    else:
        edge([(-.08*r,-.504*r,0),(0,.137*r,0)],.104*r,CREAM,signal)
        for s in SIDES:
            petal((0,-s*.114*r-.037*r,.009),-s*.875,r*.255,r*.822,SUN,signal,.018)
        edge(ellipse(0,-.647*r,.007,.498*r,.172*r,7),.094*r,GOLD)


def crest(slot):
    with bay(slot):
        with place((0,4.179,.288)):
            disk(O,.604,.136,FIR,WOOD,24)
            disk((0,0,.124),.555,.055,INK,PAINT,24)
            rim((0,0,.177),.539,.043,GOLD,METAL,24,5)
            for i in range(12):
                with place((0,0,.197),roll(i*pi/6)):
                    slab((0,.549,0),(.049,.067,.078),CREAM,SIGNAL+slot)
            with place((0,0,.192)):
                badge(slot,.517)
        for s in SIDES:
            # Three lozenges and connecting runner on each side of the roundel.
            slab((s*1.604,3.626,.433),(1.94,.11,.118),OAK,WOOD)
            slab((s*1.604,3.641,.499),(1.87,.028,.026),SUN,SIGNAL+slot)
            for i in range(3):
                with place((s*(.931+.632*i),3.644,.509),roll(pi*.25)):
                    slab(O,(.117,.117,.043),BRASS,METAL)
                    plaque((0,0,.025),.085,.085,SOAP,SIGNAL+slot)


def post(slot,s):
    north = slot==1
    socket = (s*3.05,0,-2.58) if north else (s*3.72,0,3.065)
    with place(socket,yaw(-s*(.249 if north else .781))):
        z = .231 if north else .191
        slab((0,1.985,z),(.283,1.382,.074),FIR,WOOD)
        for h in (1.291,2.661):
            box((0,h,z),(.36,.112,.158),HONEY,WOOD,.016)
        with place((0,1.782,z+.035)):
            disk(O,.301,.058,OAK,WOOD)
            disk((0,0,.058),.27,.039,INK,PAINT)
            rim((0,0,.101),.264,.02,BRASS,METAL,16,5)
            with place((0,0,.105)):
                badge(slot,.253)
        # On a vacancy or shortage only part of the glass is uncovered.
        # One short sliding hood, no free-running timer or cross-stall linkage.
        box((0,2.346,z+.038),(.217,.438,.107),IRON,METAL,.018)
        plaque((0,2.352,z+.095),.165,.374,SUN,SIGNAL+slot)
        for i in (-1,0,1):
            slab((0,2.352+i*.095,z+.10),(.172,.014,.015),COPPER,METAL)
        for k in SIDES:
            slab((k*.102,2.422,z+.121),(.022,.61,.061),BRASS,METAL)
        box((0,2.352,z+.119),(.173,.394,.033),SEA,SHADE+slot,.009)
        for dy in (-.159,.159):
            slab((0,2.352+dy,z+.147),(.185,.021,.023),GOLD,SHADE+slot)


def shops():
    for slot in range(3):
        crest(slot)
    for s in SIDES:
        post(1,s)
        post(0 if s<0 else 2,s)
