# SPDX-License-Identifier: GPL-3.0-or-later
"""Slow, balanced assemblies carried by the main ridge bearing."""
from frame import *


def prism():
    # A spherical brass astrolabe. A fixed equator and two oblique belts
    # revolve as a single piece around a luminous sun.
    for i in range(3):
        with place(B=yaw(i*tau/3)),place(B=pitch(pi/2)):
            ribbon(O,1.416,.056,.071,GOLD,ALLOY,48)
    with place(B=roll(.389)):
        ribbon(O,1.731,.063,.134,GLAZE,COAT,56)
        ribbon((0,.055,0),1.801,.035,.046,CREAM,LIGHT,56)
        for i in range(16):
            with place(B=yaw(i*pi/8)):
                tie((0,0,1.411),(0,0,1.717),.047,.061,GOLD)
                if i%4:
                    jewel((0,-.094,1.734),.092,.523,"c19bfd")
                else:
                    ell((0,0,1.733),(.247,.247,.247),OPAL if i==0 else "ac89ed",LIT,12,7)
    jewel(O,.686,2.194,"ffe3b1",8,LIGHT)
    for s in SIDES:
        turn(O,[(s*1.397,.116),(s*.882,.268)],GOLD,ALLOY,12)
        ribbon((0,s*1.162,0),.224,.048,.068,"cfaaff",LIT,16)


def cinder():
    # Eight scoop-shaped copper impellers. The enamel and original hot
    # glazing are separate courses on each fin, lit from the inside.
    turn(O,[(-1.336,.126),(-1.069,.481),(-.501,.363),(.034,.543),(.613,.191)],GLAZE,COAT,18)
    for k in range(4):
        ribbon((0,-.98+.216*k,0),.443,.064,.109,CREAM if k%2 else BRASS,LIGHT if k%2 else ALLOY,24)
    for i in range(8):
        with place(B=yaw(i*pi*.25)):
            blades=[(-.193,-.144,.426),(-.109,-.191,.764),(.142,-.361,1.346),(.346,-.433,1.886)]
            strip(blades,.081,GOLD)
            prior=[]
            for k,p in enumerate(blades):
                left=add(p,(-.185-.116*k,.226+.115*k,.012))
                right=add(p,(.186,-.162,0))
                if prior:
                    face(prior[0],prior[1],right,left,(.346,1,.18),
                         "98452e" if k%2 else "c46333",ALLOY)
                tie(left,p,.039,.036,BRASS)
                prior=(left,right)
            box((.349,-.429,1.878),(.302,.207,.263),GLAZE,COAT,.037)
            box((.349,-.494,1.998),(.153,.063,.061),HOT,LIGHT,0)
    ribbon((0,-.491,0),1.826,.071,.166,COPPER,ALLOY,48)
    ribbon((0,-.568,0),1.835,.046,.038,HOT,LIT,48)
    ribbon((0,.0,0),.746,.064,.066,GOLD,ALLOY,32)


def sounding():
    # Polished wave pendants rise and fall around an open silver bell.
    turn(O,[(-.367,.974),(-.168,.947),(.026,.557),(.512,.206)],GLAZE,COAT,24,False)
    for j in range(2):
        ribbon((0,-.374+j*.086,0),.966,.065,.049,GOLD,ALLOY,32)
    ell((0,-.386,0),(.632,.756,.632),COOL,LIGHT,16,8)
    for i in range(12):
        with place(B=yaw(i*tau/12)):
            v=-.441+.441*sin(i*pi/3)
            pts=[(0,.377,.216),(.231,.387,.862),(.493,.143,1.347),(.527,v,1.749)]
            strip(pts,.047,GOLD)
            x,y,z=pts[-1]
            blade(pts[1],(.272,-.116,1.076),scale(X,-1),(.05,.391,.04),.298,BLUE_INK,"9dffea",ENAMEL)
            cyl((x,y,z),(x,y-.391,z),.031,GOLD,ALLOY,7)
            jewel((x,y-.604,z),.147,.583,"90f4eb" if i%2 else ICE)
    ribbon((0,.098,0),1.217,.077,.092,PEARL,ENAMEL,32)


BLUE_INK="2b9ca8"
