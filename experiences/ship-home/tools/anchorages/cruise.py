# SPDX-License-Identifier: GPL-3.0-or-later
"""Long-range station models. Keep complete arcs, bearings, masts and links."""
from joinery import *
from outpost import distant_pad


def stripe(r,y,h,color,mat=LIT,n=16):
    turn(O,[(y-h*.5,r),(y+h*.5,r)],color,mat,n,False)


def rim(r,h,w,n,color,mat=ALLOY):
    ring(r,[(-w,-h),(w,-h),(w,h),(-w,h)],color,mat,n)


def support(low,high,r):
    # This truss and pad are part of the same draw as the skyline.
    beam((-94.,-1.69,0),(-11.,-5.5,0),7.8,2.13,STEEL,ALLOY,0)
    distant_pad()
    turn(O,[(low,r*.86),(low+5,r),(high-5,r),(high,r*.83)],STEEL,ALLOY,12)
    for y in (low,high):
        tip=y+(21 if y>0 else -21)
        turn(O,[(y-6,r*1.24),(y+5,r*1.28)],PEARL,ENAMEL,12)
        stripe(r*1.33,y,2.9,ICE,LIT,12)
        cyl((0,y,0),(0,tip,0),1.52,COPPER,ALLOY,6)
        jewel((0,tip,0),2.86,9.67,LAMP,4)


def deck(r,y,count):
    with place((0,y,0)):
        rim(r,5,5,count*2,NAVY)
        for i in range(count):
            with place(O,yaw(i*tau/count)):
                if i%3==0:beam((0,0,7),(0,0,r),5.6,6.1,STEEL,ALLOY,0)
                box((0,0,r),(r*4.68/count,14.8,14.9),PEARL,ENAMEL,0)
                box((0,-1,r+7.55),(r*4.42/count,4.8,1.9),LAMP if i%2 else ICE,LIT,0)


def relay():
    support(-74,82,14)
    deck(69,0,15)
    deck(44,-33,9)
    with place((0,24,0),yaw(.94)):
        with place(O,pitch(pi*.5)):
            rim(85,3.39,2.47,40,GOLD)
            stripe(87.6,0,2.267,PRISM,LIT,40)
            for j in range(16):
                with place(O,yaw(j*tau/16)):
                    box((0,0,85),(8.481,9.73,12.481),ICE if j%4==0 else GLAZE,LIT if j%4==0 else COAT,0)
    jewel((0,43,0),21,63,PRISM,8)


def foundry():
    support(-51,49,18)
    deck(46,0,9)
    for i in range(4):
        with place(O,yaw(i*pi*.5+pi*.25)):
            for y in (-14,12):
                beam((0,y,10),(0,y,93),5.,11.,STEEL,ALLOY,0)
            with place((0,0,81)):
                turn(O,[(-39,10),(-32,14),(37,14),(43,10),(47,7),(61,7)],GLAZE,COAT,10)
                for y in (-32,-17,17,35):
                    stripe(14.6,y,4.56,LAMP if abs(y)<20 else GOLD,LIT if abs(y)<20 else ALLOY,10)
                for s in SIDES:
                    box((s*19,0,0),(16.19,36,20),STEEL,ALLOY,0)
                    box((s*24,0,0),(2.832,44,2.2),COPPER,ALLOY,0)


def hydrophones():
    support(-83,46,16)
    deck(54,-8,12)
    for i in range(3):
        with place(O,yaw(i*tau/3)):
            beam((0,19,13),(0,22,77),6.,12.,STEEL,ALLOY,0)
            beam((0,-14,55),(0,24,77),3.,5.,COPPER,ALLOY,0)
            with place((0,34,77),pitch(.538)):
                turn(O,[(-15,3),(-1,10),(6.42,29)],SILVER,ALLOY,14,False)
                stripe(29.17,6.47,2.64,ICE,LIT,14)
                cyl((0,0,0),(0,25,0),1.38,BRONZE,ALLOY,6)
                jewel((0,22,0),2.7,9.7,LAMP,4)
    for i in range(6):
        with place(O,yaw(i*tau/6)):
            cyl((0,-62,37),(0,-10,37),3.64,COPPER,ALLOY,7)
