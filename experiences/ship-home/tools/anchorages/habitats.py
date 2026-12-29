# SPDX-License-Identifier: GPL-3.0-or-later
"""Settled survey contacts. Keep the skyline inside the cruise avoidance radius."""
from joinery import *


def hub(bottom, top, r):
    turn(O,[(bottom,r*.74),(bottom+6,r),(top-6,r),(top,r*.76)],STEEL,ALLOY,16)
    # Observation floors, lift trunks and louvres on the side seen from
    # the passenger apron. Recesses at this scale make the height legible.
    for i in range(8):
        with place(O,yaw(i*tau/8)):
            box((0,(bottom+top)*.5,r-.24),(1.6,top-bottom-2,1.27),COPPER,ALLOY,.17)
    for level in (bottom*.74,bottom*.48,top*.38,top*.71):
        turn(O,[(level-4,r-.5),(level-2,r+2.3),(level+3,r+2.3),(level+4,r-.5)],NAVY,ALLOY,16,False)
        turn(O,[(level-2.,r+2.4),(level-1.4,r+2.4)],GOLD,ALLOY,16,False)
        for i in range(16):
            with place(O,yaw((i+.5)*tau/16)):
                box((0,level+.91,r+1.893),(r*.257,1.83,.937),LAMP if i%3 else ICE,LIT,0)
    for h in (bottom,top):
        turn(O,[(h-7,r*.77),(h-6,r*1.24),(h+3,r*1.31),(h+6,r*.85)],PEARL,ENAMEL,16)
        band(r*1.33,h,r*.08,2.3,ICE,LIT,20)
        sign=-1 if h<0 else 1
        cyl((0,h,0),(0,h+sign*21,0),1.36,COPPER,ALLOY,8)
        jewel((0,h+sign*21,0),2.77,9.71,LAMP,5)


def deck(r, y, sectors, slope=0.):
    with place((0,y,0),roll(slope)):
        band(r,0,10,10,NAVY,ALLOY,sectors*4)
        band(r+4.87,3.1,1.38,1.31,GOLD,ALLOY,sectors*4)
        for i in range(sectors):
            with place(O,yaw(i*tau/sectors)):
                if i%3==0:
                    beam((0,0,7),(0,0,r),5.6,6.1,STEEL,ALLOY,.78)
                    beam((0,-15,10),(0,-4,r-5),1.64,2.19,COPPER,ALLOY,0)
                panel((0,0,r),(r*4.68/sectors,14.8,14.9),PEARL,ENAMEL,2.91,.806)
                box((0,-1,r+7.3),(r*4.58/sectors,7.71,2.41),NAVY,ALLOY,0)
                width=r*4.58/sectors
                for row in range(2):
                    for j in range(6):
                        lit=(j*3+row*8+i*4)%11 not in (2,4)
                        hue=LAMP if (i+j//3+row)%3 else ICE
                        box(((j-2.5)*width*.146,.89-2.70*row,r+8.627),(width*.101,1.457,.76),
                            hue if lit else STEEL,LIT if lit else ALLOY,0)
                box((0,-4.803,r+8.274),(width+.14,.578,1.69),GOLD,ALLOY,0)
                box((0,3.27,r+7.32),(width*.919,.75,.986),GLAZE,COAT,0)
                for side in SIDES:
                    box((side*width*.473,-.809,r+8.437),(.76,8.253,.928),COPPER,ALLOY,0)
                if i%3:
                    box((0,7.749,r),(r*3.73/sectors,1.932,12.),GLAZE,COAT,.491)


def relay():
    hub(-74,82,14)
    deck(69,0,15)
    deck(44,-33,9)
    # Turn the rim away from the centre of the apron sight line.
    with place((0,24,0),yaw(.94)), place(O,pitch(pi*.5)):
        band(85,0,4.94,6.78,GOLD,ALLOY,60)
        for s in SIDES:band(85,3.6*s,1.86,1.181,PRISM,LIT,60)
        for i in range(16):
            with place(O,yaw(i*tau/16)):
                box((0,0,85),(8.481,9.73,12.481),GLAZE,COAT,.624)
                for s in SIDES:box((0,5.02*s,85),(4.118,1.171,9.266),ICE,LIT,0)
    jewel((0,43,0),21,63,PRISM,8)
    for s in SIDES:
        with place((0,43,0),roll(s*.551)):
            band(25.85,0,1.233,1.82,GOLD,ALLOY,28)
            for j in range(8):
                with place(O,yaw(j*tau/8)):
                    box((0,0,25.85),(2.473,3.146,2.18),ICE,LIT,0)


def foundry():
    hub(-51,49,18)
    deck(46,0,9)
    for i in range(4):
        with place(O,yaw(i*pi*.5+pi*.25)):
            for y in (-14,12):
                truss((0,y,10),(0,y,93),8.,1.71,6)
            with place((0,0,81)):
                turn(O,[(-39,9),(-36,13),(-32,14),(37,14),(43,10)],GLAZE,COAT,12)
                for y in (-32,-17,17,35):
                    band(14,y,2.37,6.267,GOLD,ALLOY,16)
                    band(15.37,y,.911,2.317,LAMP,LIT,16)
                for s in SIDES:
                    for j in range(6):
                        box((s*19,(j-2.5)*7,0),(16.19,2,21),STEEL,ALLOY,.494)
                    beam((s*24,-23,0),(s*24,23,0),2.3,4,COPPER,ALLOY,0)
                turn(O,[(40,10),(48,7),(61,7)],PEARL,ENAMEL,12)
                turn(O,[(54,7.1),(57,7.1)],ICE,LIT,12,False)
                for j in range(12):
                    with place(O,yaw((j+.5)*tau/12)):
                        box((0,0,13.572),(3.4,27.88,1.579),NAVY,ALLOY,0)
                        for k in range(3):
                            box((0,(k-1)*7.77,14.39),(1.384,6.75,.655),
                                LAMP if k==1 else CINDER,LIT,0)
                        box((0,45,8.35),(1.696,13.81,1.971),COPPER,ALLOY,0)


def hydrophones():
    hub(-83,46,16)
    deck(54,-8,12)
    for i in range(3):
        with place(O,yaw(i*tau/3)):
            truss((0,19,13),(0,22,77),10.,1.8,7)
            beam((0,-14,55),(0,24,77),3,5,COPPER,ALLOY,.7)
            with place((0,34,77),pitch(.538)):
                turn(O,[(-15,3),(-4,9),(0,10),(1.64,17),(6.427,29),(7.22,28.94),
                        (2.251,16),(.47,9),(-3.33,4)],SILVER,ALLOY,18,False)
                band(16.94,1.23,1.4,1.32,GOLD,ALLOY,18)
                for j in range(18):
                    with place(O,yaw(j*tau/18)):
                        beam((0,-.64,9.89),(0,6.42,29),1.03,1.983,COPPER,ALLOY,0)
                        beam((0,-1.52,9.86),(0,-10.,5.93),1.038,1.142,GLAZE,COAT,0)
                band(29,6.47,2.504,1.831,ICE,LIT,24)
                cyl((0,0,0),(0,25,0),1.343,BRONZE)
                jewel((0,22,0),2.63,9.7,LAMP)
                for j in range(6):
                    with place(O,yaw(j*tau/6)):
                        beam((0,6.427,29),(0,21,0),1.214,1.61,STEEL,ALLOY,0)
    for i in range(6):
        with place(O,yaw(i*tau/6)):
            cyl((0,-62,37),(0,-10,37),3.64,COPPER,ALLOY,10)
            jewel((0,-64,37),4.171,17.46,SOUNDING)
