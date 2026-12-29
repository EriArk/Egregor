# SPDX-License-Identifier: GPL-3.0-or-later
"""A water-driven armillary on nested perpendicular trunnions."""
from bronze import *

MAJOR, MINOR = 3.59, 2.18


def supports():
    # Two uprights straddle the wet well. The old foundation and the newer
    # copper lines share a turned distributor mounted behind the hand wheel.
    with place((0,0,SUN_AT[2])):
        # Leave a swept annulus for the two paddle rims below low water.
        turn(O,[(-1.43,2.362),(-.206,2.362),(.29,2.252),(.46,2.18),
                (.553,2.12)],BLUE,ENAMEL,32)
        rib(2.206,.34,.128,.114,GOLD,ALLOY,32)
        rib(2.347,-.054,.105,.129,RIME,LIT,32)
        turn(O,[(.50,1.704),(.712,1.811),(1.344,1.255),(1.75,1.106),
                (1.954,1.281)],PATINA,ENAMEL,22)
        turn(O,[(1.901,1.427),(2.253,1.42),(2.571,1.18),(2.86,.71)],
             BRONZE,ALLOY,24)
        for y in (.76,1.86,2.247):
            rib(1.72 if y<1 else 1.436,y,.143,.124,GOLD,ALLOY,24)
        cyl((0,2.23,1.04),(0,2.23,3.71),.314,COPPER,ALLOY,12)
        for z in (1.456,2.98):
            disc((0,2.23,z),.462,GOLD,ALLOY,.193,16)
        for s in SIDES:
            x=s*4.557*cos(AXIS)
            y=SUN_AT[1]+s*4.557*sin(AXIS)
            p=(x,y,0)
            turn((x,0,0),[(-1.5,.621),(.28,.621),(.52,.47),(y-2.37,.251),
                          (y-1.65,.314),(y-1.34,.269),(y-.088,.41)],
                 MOSS,ENAMEL,9)
            for h in (.317,y-2.01,y-.68):
                cyl((x,h,0),(x,h+.135,0),.413,GOLD,ALLOY,9)
            # The inverted fork and diagonal tie visually carry the load.
            for v in SIDES:
                bar((x,y-.31,v*.164),(x,y-1.743,v*.899),.132,.198,COPPER)
                bar((x,y-1.743,v*.899),(x,y-4.82,v*.05),.127,.138,TEAL,ENAMEL)
                bar((x,y-1.743,v*.899),(x,y-1.743,0),.119,.154,GOLD)
            path=[(s*1.076,2.23,0),(s*2.981,2.23,0),(s*3.548,2.474,0),
                  (s*3.967,2.929,0),(x,3.885,0),(x,y-.413,0)]
            sweep(path,.224,COPPER,ALLOY,10)
            tube([madd(a,Z,.263) for a in path[:-1]]+[(x,y-.47,.263)],
                 .049,RIME,LINK,6)
            with place(p,roll(AXIS)):
                cyl((s*-.994,0,0),(s*.334,0,0),.108,GOLD,ALLOY,12)
                cyl((s*-.241,0,0),(s*.246,0,0),.442,BRONZE,ALLOY,12)
                disc((0,0,.416),.313,GOLD,ALLOY,.179,14)
                disc((0,0,.452),.244,TEAL,ENAMEL,.088,14)
                foil((0,-.194,.464),.114,.387,MILK,STAR,LIT)
            # Anchor a pipe back to the forward intake bed.
            sweep([(x,1.259,3.73),(x,1.259,2.031),(x,1.738,1.414),(x,2.996,.779),
                   (x,3.31,.364),(x,3.31,0)],.171)


def ring_frame(r,outer):
    # Head and tail bearings along X on the outer frame, along Y on the
    # inner. The signed axis through the drum remains exactly continuous.
    race(r,0,.181,.23,GOLD if outer else COPPER,ALLOY,52)
    race(r-.102,.076,.093,.22,PATINA if outer else PLUM,ENAMEL,52)
    race(r+.096,.06,.041,.115,RIME if outer else STAR,LIT,52)
    race(r,.187,.137,.093,BRONZE,ALLOY,52)
    for i in range(32 if outer else 24):
        step=tau/(32 if outer else 24)
        with place(O,roll(step*i)):
            if i%4==0:
                billet((0,r,.113),(.119,.423,.151),GOLD)
                foil((0,r+.37,.12),.127,.26,MILK,GOLD,LIT,pi)
            else:
                billet((0,r+.018,.123),(.066,.131,.042),MOSS,ENAMEL)
    for s in SIDES:
        if outer:
            cyl((0,MINOR*s,0),(0,MAJOR*s,0),.085,BRONZE,ALLOY,10)
            for a in (MINOR+.19,MAJOR-.264):
                cyl((0,a*s,0),(0,(a+.093)*s,0),.151,GOLD,ALLOY,10)
            disc((0,s*MAJOR,.161),.228,TEAL,ENAMEL,.33,12)
            disc((s*MAJOR,0,.179),.234,GOLD,ALLOY,.335,12)
        else:
            cyl((s*.88,0,0),(s*MINOR,0,0),.074,GOLD,ALLOY,10)
            cyl((s*1.356,0,0),(s*1.525,0,0),.126,BRONZE,ALLOY,10)
            disc((0,s*MINOR,.161),.204,GOLD,ALLOY,.34,12)
            disc((s*MINOR,0,.142),.173,TEAL,ENAMEL,.327,12)


def satellite(outer):
    # Sled on the raised race, offset far enough in front that the lamp
    # and its planet pass the trunnion caps without striking the shafts.
    r=MAJOR if outer else MINOR
    radius=.41 if outer else .294
    z=.878 if outer else .707
    race(r,.286,.161,.102,TEAL,ENAMEL,6,-.156,.156)
    for s in SIDES:
        bar((s*.277,r,.29),(s*.116,r,z),.071,.075,GOLD)
    disc((0,r,z),.109,BRONZE,ALLOY,z-.31,10)
    with place((0,r,z),roll(.428 if outer else -.53)):
        ell(O,(radius,radius*.973,radius),"579df0" if outer else "c65536",GLOBE,18,12)
        for a in (-.42,.22):
            rib(radius*cos(a),radius*sin(a),.024,.032,MILK,LIT,22)
        cyl((0,-radius-.092,0),(0,radius+.092,0),.035,GOLD,ALLOY,8)
        if outer:
            with place(O,pitch(.267)):
                rib(.585,0,.121,.038,GOLD,ALLOY,25)
                rib(.682,0,.033,.023,RIME,LIT,25)
        else:
            cyl((0,.014,0),(.449,.061,0),.023,GOLD,ALLOY,6)
            ell((.518,.071,0),(.116,.116,.116),MILK,LIT,10,6)
    # A balance shoe runs opposite the planet, not a second star.
    race(r,.292,.181,.11,COPPER,ALLOY,8,pi-.234,pi+.234)
    for n in range(3):
        with place(O,roll(pi+(n-1)*.128)):
            billet((0,r,.38),(.091,.151,.083),MIST,LIT)


def sun():
    ell(O,(1.04,1.04,1.04),SUN,CORE,26,16)
    # A spinning cage of meridians surrounds the luminous lens. The
    # non-rotating horizontal pin in the inner ring carries both poles.
    with place(O,roll(pi*.5)):
        for i in range(4):
            with place(O,yaw(i*pi*.25)):
                race(1.064,0,.042,.047,GOLD,ALLOY,26)
        for s in SIDES:
            cyl((0,s*.957,0),(0,s*1.149,0),.22,GOLD,ALLOY,12)
        rib(1.075,0,.064,.079,BRONZE,ALLOY,28)


def rose():
    # Sliding solar corona. The host changes the radial throw on repair.
    for i in range(16):
        with place(O,roll(i*pi/8)):
            foil((0,.92,0),.101,.632 if i%2 else .868,MILK,SUN,LIT)
    race(1.167,0,.052,.063,COPPER,ALLOY,32)


def flare():
    face((-1,-1,0),(1,-1,0),(1,1,0),(-1,1,0),Z,STAR,LIGHT)
