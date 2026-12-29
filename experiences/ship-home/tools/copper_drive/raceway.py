# SPDX-License-Identifier: GPL-3.0-or-later
"""Overflow scuppers, a lifting bypass gate and visible water below the walk."""
from bronze import *

LIP_Y=4.49
FEED=-14.48


def weir():
    # Water enters from the high outer course. The centre bypass has a
    # separate square gate and its own drop, independent of the two wheels.
    for i in (-1,0,1):
        with place((3.18*i,LIP_Y,FEED)):
            billet((0,-.186,-1.686),(1.898,.335,3.957),TEAL,ENAMEL)
            billet((0,-.343,-.213),(2.06,.127,1.1),COPPER)
            for s in SIDES:
                billet((s*.9,.296,-1.594),(.19,.914,3.785),PATINA,ENAMEL)
                billet((s*.9,.753,-1.586),(.24,.071,3.84),GOLD)
                bar((s*.747,-.252,-.071),(s*.747,-2.359,-2.737),.266,.20,BRONZE)
                if i==0:
                    billet((s*.943,1.128,.064),(.264,2.836,.61),IRON,ENAMEL)
                    billet((s*.942,1.362,.363),(.073,2.04,.032),GOLD)
            if i==0:
                billet((0,2.62,.076),(2.183,.277,.44),PATINA,ENAMEL)
                disc((0,2.572,.351),.273,GOLD,ALLOY,.34,16)
            else:
                # The two pillow blocks stand outside the moving rims.
                # Each shaft passes through both collars and drives a
                # right-angle take-off on the inside, clear of the buckets.
                with place((0,-3.766,2.16)):
                    for s in SIDES:
                        turn((s*1.004,0,0),[(-2.058,.258),(-.447,.142),
                             (-.39,.209),(-.298,.209),(-.104,.269)],TEAL,ENAMEL,8)
                        cyl((s*.838,0,0),(s*1.15,0,0),.364,PATINA,ENAMEL,12)
                        cyl((s*1.128,0,0),(s*1.203,0,0),.292,GOLD,ALLOY,12)
                        cyl((s*1.201,0,0),(s*1.336,0,0),.222,BRONZE,ALLOY,9)
                    cyl((-1.287,0,0),(1.287,0,0),.166,GOLD,ALLOY,9)
    for s in SIDES:
        sweep([(1.882*s,.724,-12.32),(1.882*s,.724,-11.546),
               (1.856*s,.947,-11.079),(1.605*s,1.153,-10.608),
               (1.061*s,1.153,-10.36)],.18)


def sluice():
    panel(O,(1.644,1.289,.138),TEAL,ENAMEL,.124,.043)
    for y in (-.541,.541):
        billet((0,y,.077),(1.668,.086,.097),GOLD)
    ripple((0,0,.111),.96,.88,RIME,STREAM)
    billet((0,.886,-.086),(.112,.66,.134),BRONZE)


def paddle():
    with place(O,roll(pi*.5)):
        for s in SIDES:
            rib(1.29,.594*s,.19,.151,BRONZE,ALLOY,28)
            rib(1.335,.678*s,.047,.074,GOLD,ALLOY,28)
            for k in range(6):
                with place((0,.571*s,0),yaw(k*tau/6)):
                    billet((0,0,.69),(.115,.122,1.257),MOSS,ENAMEL)
        for k in range(12):
            with place(O,yaw(k*tau/12)):
                billet((0,0,1.389),(.092,1.214,.501),COPPER)
                billet((.032,0,1.593),(.112,1.19,.08),PALE_WOOD,WOOD)
        cyl((0,-.748,0),(0,.748,0),.301,TEAL,ENAMEL,10)


PALE_WOOD="c99762"


def pool():
    g=meshes[RIVER]
    centre=g.vertex(O,Y,MIST,0,0)
    last=0
    for i in range(49):
        x,z=15.44*cos(tau*i/48),15.44*sin(tau*i/48)
        q=g.vertex((x,0,z),Y,MIST,x,z)
        if i:
            g.tri(centre,last,q)
        last=q


def fall():
    # Positive Z bends down, then goes vertical. Endpoints sit a little
    # below the low watermark so the sheet enters the pool at any height.
    g=meshes[RIVER]
    last=[]
    for run,(y,z) in enumerate(((.199,-3.47),(.198,.188),(.147,.399),(.023,.562),
                                (-.254,.759),(-.794,.97),(-1.54,1.12),(-2.56,1.218),
                                (-3.61,1.299),(-4.475,1.373),(-5.58,1.427))):
        row=[]
        for j in range(9):
            x=(j-4)*.196
            n=norm((0,1 if run<4 else .12,.03 if run<2 else 1))
            row.append(g.vertex((x*(1-.024*run),y-.067*x*x,z),n,MIST,j/8.,z-y))
        if last:
            g.connect(last,row)
        last=row
