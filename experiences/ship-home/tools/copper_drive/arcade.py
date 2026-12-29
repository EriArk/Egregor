# SPDX-License-Identifier: GPL-3.0-or-later
"""Twelve radial frames close a full drum, leaving the heavens open above."""
from bronze import *

HALF=pi/12


def course(r,h,w,d,c,m,n=6):
    rib(r,h,w,d,c,m,n,-HALF,HALF)


def fascia(r,h,w,c,m=ALLOY):
    # Inlaid inner face. The six arc segments follow the solid course.
    for j in range(6):
        with place(O,yaw((j-2.5)*HALF/3)):
            x,z=r*sin(HALF/6),r*cos(HALF/6)
            face((-x,h-w*.5,z),(x,h-w*.5,z),(x,h+w*.5,z),(-x,h+w*.5,z),
                 (0,0,-1),c,m)


def pier():
    # Origin on the centre line of the rotunda. One voussoir per 30 degrees.
    course(15.48,.61,.78,3.86,BLUE,ENAMEL)
    fascia(15.074,.621,.628,PATINA,ENAMEL)
    fascia(15.062,.923,.09,GOLD)
    fascia(15.06,.28,.093,MIST,LIT)
    course(15.1,2.64,1.16,.47,TEAL,ENAMEL)
    fascia(14.478,2.52,.136,COPPER)
    course(15.,6.26,1.36,.565,IRON,ENAMEL)
    fascia(14.294,6.18,.321,PATINA,ENAMEL)
    fascia(14.272,6.46,.087,GOLD)
    fascia(14.277,6.06,.072,STAR,LIT)
    course(14.65,7.48,.08,.087,COPPER,ALLOY)
    # Repeated bays share a pier on the left radial datum.
    with place(O,yaw(-HALF)):
        turn((0,2.72,15.02),[(0,.639),(.46,.565),(.8,.372),(2.42,.387),
                             (3.04,.647),(3.56,.67)],MOSS,ENAMEL,7)
        billet((0,4.18,14.61),(.124,1.57,.16),STAR,LIT)
        turn((0,6.47,15.08),[(0,.564),(.6,.43),(3.95,.264),(4.85,.5),
                             (5.04,.718)],PATINA,ENAMEL,8)
        for y in (7.03,10.92):
            cyl((0,y,15.08),(0,y+.17,15.08),.49,BRONZE,ALLOY,8)
        billet((0,8.91,14.77),(.134,2.87,.096),MIST,LIT)
    # The lower aisle carries the inlet pipes. Each of these real openings
    # frames the sky between the two continuous circular galleries.
    for i in range(-2,3):
        with place(O,yaw(i*.097)):
            billet((0,6.98,14.65),(.104,1.02,.104),GOLD)
            if i%2==0:
                billet((0,7.54,14.65),(.144,.164,.144),MILK,LIT)
    with place((0,8.14,14.24),yaw(pi)):
        race(3.51,0,.49,.57,TEAL,ENAMEL,13,-1.44,1.44)
        # The inner edge is cut into a narrow pair of gilded mouldings.
        for r,w,c,m in ((3.3,.072,GOLD,ALLOY),(3.58,.038,MIST,LIT)):
            for j in range(13):
                a,b=-1.44+2.88*j/13,-1.44+2.88*(j+1)/13
                face(point(r-w,a,.296),point(r+w,a,.296),
                     point(r+w,b,.296),point(r-w,b,.296),Z,c,m)
        foil((0,3.52,.337),.268,.649,STAR,GOLD,LIT,pi)
        for s in SIDES:
            billet((3.46*s,-.371,0),(.372,2.37,.474),TEAL,ENAMEL)
            bar((3.47*s,1.33,-.039),(2.56*s,3.36,-.081),.186,.258,COPPER)
            billet((3.42*s,-.424,.241),(.087,1.992,.067),STAR,LIT)
            foil((3.03*s,1.29,.336),.344,1.91,"ffebca","edcfb5",DYE,.323*s)
    course(14.68,11.86,1.23,.552,TEAL,ENAMEL)
    fascia(14.039,11.81,.114,GOLD)


def palm(points,radius=.118):
    tube(points,radius,PATINA,ENAMEL,7)
    # Join the rib with a keel of illuminated brass. Both the nearer
    # vertical and the higher horizontal runs have an inside face.
    offset=(0,-.76*radius,-.76*radius)
    tube([add(p,offset) for p in points],radius*.296,STAR,LIT,4)


def crown(style):
    # Full-height pointed orchid, stepped surveyor's vane, or asymmetrical
    # wave. The last station meets a continuous oculus at the same radius.
    if style==0:
        stem=[(0,11.68,14.85),(0,13.46,14.73),(0,15.08,14.06),
              (0,16.30,12.20),(0,16.99,9.39),(0,17.29,5.94)]
    elif style==1:
        stem=[(0,11.75,14.75),(0,12.54,13.16),(0,14.19,12.81),
              (0,14.49,10.32),(0,15.77,9.94),(0,16.002,5.94)]
    else:
        stem=[(0,11.8,14.75),(.59,12.98,14.16),(1.24,13.95,12.73),
              (1.32,14.48,11.11),(.83,14.51,8.48),(0,14.47,5.94)]
    palm(stem,.207)
    y=stem[-1][1]
    course(5.98,y,.34,.442,TEAL,ENAMEL)
    fascia(5.789,y-.034,.118,STAR,LIT)
    course(6.06,y-.28,.434,.09,COPPER,ALLOY)
    # A linked cusped clerestory far enough apart to silhouette the stars.
    for s in SIDES:
        p=(s*3.73,11.726,13.96)
        a=stem[1]
        pts=[p,(s*2.79+a[0]*.6,a[1]-.183,a[2]-.383),
             (s*1.44+stem[2][0],stem[2][1]-.031,stem[2][2]-.284),stem[3]]
        palm(pts,.113)
        # Stained infill and brass leading run up each side of the cusp.
        for i in range(2):
            right=pts[i+1]
            left=pts[i]
            mid=mix(stem[i+1],right,.282)
            end=mix(stem[i],left,.282)
            face(mid,end,left,right,norm(cross(sub(end,mid),sub(right,mid))),"ebe6dd",DYE)
            bar(mid,end,.085,.076,GOLD)
        if style==1:
            bar(pts[1],(s*2.67,16.63,12.3),.121,.213,BRONZE)
            foil((s*2.67,15.1,12.3),.434,2.16,MILK,COPPER)
        else:
            bar(stem[3],(s*1.16,y-.02,5.97),.068,.072,COPPER)
    if style==0:
        foil((0,11.8,14.06),.714,2.98,MILK,GOLD)
        foil((0,11.8,13.97),.395,2.13,PATINA,MIST,ENAMEL)
    elif style==2:
        cable=[stem[2],(.77,12.94,11.9),(-.924,12.33,11.43),(-2.,11.76,12.63)]
        tube(cable,.05,GOLD,ALLOY,6)


def pendant():
    # A clock weight, suspended in the arch at the interior faces.
    turn((0,9.05,14.),[(0,.056),(.262,.278),(.668,.23),(.864,.041)],
         STAR,LIGHT,7)
    turn((0,9.69,14.),[(0,.335),(.135,.299),(.321,.081)],GOLD,ALLOY,7)
    billet((0,10.811,14.),(.045,1.73,.045),BRONZE)
    for s in SIDES:
        bar((0,9.06,14.),(.474*s,9.52,14.),.047,.051,COPPER)
        bar((.474*s,9.52,14.),(0,10.194,14.),.043,.047,GOLD)
    with place((0,9.146,13.94),yaw(pi)):
        foil(O,.122,.542,RIME,GOLD,LIT,pi)
        race(.568,.01,.052,.058,COPPER,ALLOY,12,-1.34,1.34)
