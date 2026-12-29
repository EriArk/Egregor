# SPDX-License-Identifier: GPL-3.0-or-later
"""Working storage at the high end of a boatshed, pasture and dye house."""
from framing import *


def rail(lo,hi,y,z,c):
    for j in range(6):
        x=lo+(hi-lo)*j/5
        board((x,y+.219,z),(.063,.568,.075),c,WOOD,.008)
        cuff((x,y+.392,z),.056,.063,GOLD,ALLOY,7)
    board(((lo+hi)*.5,y+.463,z),(hi-lo+.13,.093,.115),c,WOOD,.014)
    board(((lo+hi)*.5,y+.217,z),(hi-lo+.058,.044,.061),BRASS,ALLOY,0)


def loft(s,height,end,dark):
    # The gantry rests on the two jambs behind the stock. A pair of hangers
    # transfers the cantilever load into the rib directly above the fascia.
    mid=s*2.394
    back=-4.21
    board((mid,height+.011,(end+back)*.5),(2.411,.139,end-back),dark,WOOD,.021)
    for j in range(8):
        x=mid+(j-3.5)*.294
        board((x,height-.057,(end+back)*.5),(.278,.039,end-back),OAK,WOOD,.005)
    board((mid,height-.015,end),(2.437,.194,.192),TEAK,WOOD,.018)
    board((mid,height+.029,end+.098),(2.391,.026,.032),GOLD,ALLOY,0)
    for t in SIDES:
        x=mid+1.112*t
        strip((x,.183,-4.071),(x,height,-4.071),.134,.131,dark)
        strip((x,height-.581,-4.068),(x,height-.035,-3.405),.107,.104,TEAK)
        board((x,height-.027,end+.101),(.081,.201,.056),BRASS,ALLOY,.007)


def buoy(p,r,c):
    with place(p):
        turn(O,[(-1.3*r,.32*r),(-.744*r,.926*r),(.636*r,r),(1.28*r,.4*r)],c,ENAMEL,8)
        cuff((0,.124*r,0),1.038*r,.587*r,CREAM,ENAMEL,8)
        cuff((0,1.241*r,0),.374*r,.546*r,DARK,WOOD,7)


def net(left,right,high,z,dip):
    def knot(u,v):
        return (left+(right-left)*u,high-v*.69-sin(pi*u)*dip*(.644+.412*v),
                z+.129*sin(pi*v)+.093*sin(pi*u))
    # Two families of diagonals meet on the same surface. Actual empty
    # diamonds in the seine keep the upper windows visible between knots.
    for direction in SIDES:
        for q in range(-6,22):
            pts=[]
            for j in range(7):
                i=q+direction*j
                if 0<=i<=15:
                    pts.append(knot(i/15,j/6))
            if len(pts)>1:
                pipework(pts,.0115,BONE,CORD if q%4==0 else CANVAS,4)
    for row in (0,1):
        line=[knot(j/15,row) for j in range(16)]
        pipework(line,.028,TEAK,WOOD,6)
        if not row:
            for j in range(1,15,2):
                buoy(line[j],.073,CORAL if j%4==1 else TEAL)
    for x in (0.,1.):
        strip(knot(x,0.),knot(x,1.),.043,.047,TEAK)


def boatshed(room):
    loft(-1,2.865,-2.694,BALTIC)
    for x in (-3.487,-1.295):
        strip((x,2.811,-2.738),(x,room.height(x),-2.738),.087,.103,TEAK)
    net(-3.492,-1.297,3.684,-2.615,.308)
    # Stowed lines on the outer wall, then the ship's knees framing an open
    # oculus. The straight through view to the crew remains clear.
    for j in range(3):
        x=-2.794+.588*j
        for i in range(4):
            hoop((x,2.983+i*.072,-3.152),.211-.017*i,.038,
                 HONEY if j%2 else PINE,CANVAS,14,5)
    for s in SIDES:
        for z in (-1.106,2.197):
            path=[(s*(3.544-1.402*(1.-cos(a))),2.776+1.603*sin(a),z)
                  for a in (j*pi/18 for j in range(10))]
            bow(path,.178,.286,PINE)
            pipework([(x,y,z+.146) for x,y,z in path],.026,TEAL,ENAMEL)
            for j in (2,5,8):
                peg(add(path[j],(0,0,.157)),.049,BRASS)
        strip((s*1.262,2.819,-4.066),(s*1.449,4.532,-4.066),.166,.121,TEAK)
        strip((s*1.377,4.022,-4.012),(0,4.722,-4.012),.105,.166,PINE)
    # A davit above the scale carries the float rack, rope and life ring.
    strip((3.58,2.822,-2.734),(2.914,3.588,-2.734),.114,.097,PINE)
    board((2.39,3.542,-2.734),(2.491,.137,.156),TEAK,WOOD,.02)
    for x in [1.33,2.917]:
        strip((x,3.519,-2.734),(x,room.height(x)-.064,-2.734),.074,.092,BRASS,ALLOY)
    for j in range(4):
        x=1.515+.226*j
        end = 3.162-.113*(j%2)
        strip((x,3.537,-2.713),(x,end,-2.713),.016,.019,BONE,CANVAS)
        buoy((x,end,-2.713),.119,SAFFRON if j%2 else LAGOON)
    with place((2.847,2.931,-2.644)):
        with place(B=pitch(pi/2)):
            hoop(O,.463,.105,CORAL,ENAMEL,32,8)
            hoop(O,.579,.019,PINE,CANVAS,32,5)
        for j in range(4):
            with place(O,roll((j+.5)*pi*.5)):
                cyl((-.108,.455,0),(.108,.455,0),.114,CREAM,CANVAS,9)
        pipework([(-.468,.003,0),(0,.631,-.08),(.468,.003,0)],.021,HONEY)


def sack(p,w,h,col):
    with place(p):
        turn(O,[(0,w*.78),(.16*h,w),(.53*h,w*.96),(.86*h,w*.52),(.9*h,w*.15),
                (h,w*.368)],col,CANVAS,9)
        cuff((0,.391*h,0),w*1.014,.106*h,RED,CANVAS,9)
        cuff((0,.874*h,0),w*.255,.067*h,OCHRE,WOOD,8)


def hayloft(room):
    for s in SIDES:
        loft(s,2.739,-2.739,LACQUER)
        x=2.393*s
        rail(x-1.117,x+1.117,2.798,-2.778,TEAK)
        for t in SIDES:
            u=x+1.103*t
            strip((u,2.633,-2.734),(u,room.height(u),-2.734),.127,.137,OAK)
        if s<0:
            for i in range(6):
                sack((x+(i-2.5)*.362,2.819,-3.263),.185,.664+rr(-.112,.21),PINE if i%2 else CREAM)
        else:
            for j in range(3):
                with place((x+.646*(j-1),3.109,-3.369),pitch(pi*.5)):
                    cyl((0,-.493,0),(0,.414,0),.294,CREAM if j%2 else OCHRE,CANVAS,14)
                    for t in SIDES:
                        cuff((0,t*.291,0),.303,.049,TEAK,WOOD,14)
                    for radius in (.12,.212):
                        hoop((0,.419,0),radius,.018,DARK,WOOD,12,4)
    # Mortise and tenon roof ties and a wool hoist at the crossing.
    for z in (-1.106,2.197):
        board((0,3.904,z),(5.901,.178,.187),DARK,WOOD,.013)
        for s in SIDES:
            strip((s*3.54,2.799,z),(s*1.624,3.937,z),.181,.169,TEAK)
            strip((s*1.33,3.868,z),(0,4.986,z),.094,.109,PINE)
            strip((s*2.455,3.719,z),(s*2.455,4.529,z),.162,.221,OAK)
            peg((s*2.455,3.904,z+.151),.093,GOLD)
        with place((0,3.906,z)):
            cyl((-.591,0,0),(.591,0,0),.144,TEAK,WOOD,14)
            for s in SIDES:
                cyl((s*.581,0,0),(s*.642,0,0),.241,BRASS,ALLOY,12)
            for i in range(11):
                with place(((i-5)*.084,0,0),roll(pi/2)):
                    hoop(O,.159,.041,BONE,CANVAS,12,5)


def bunting(p,q,sag,tone):
    line=garland(p,q,sag,16)
    pipework(line,.019,PINE,WOOD,5)
    for j in range(1,16,2):
        x,y,z=line[j]
        leaf_face([(x-.133,y+.025,z),(x+.133,y+.025,z),(x,y-.311,z+.07)],
                  Z,tone[j%len(tone)],CANVAS)


def dyeworks(room):
    # Paired silk valances form the entrance into the weaving bay.
    hues=[WINE,ROSE,SAFFRON,LILAC,LAGOON]
    for s in SIDES:
        for z in (-1.106,2.197):
            line=garland((s*.101,4.511,z),(s*3.544,3.227,z),.254,24)
            for j,(a,b) in enumerate(zip(line,line[1:])):
                c,d=add(a,(0,-.337,.041)),add(b,(0,-.337,.041))
                leaf_face([a,b,d,c],Z,hues[(j//4)%5],CANVAS)
            pipework(line,.026,GOLD)
            pipework([add(p,(0,-.334,.041)) for p in line],.037,BONE,CANVAS)
            for p in (line[0],line[-1]):
                strip(p,(p[0],room.height(p[0]),p[2]),.067,.068,OAK)
            for x,y,_ in line[3:-2:3]:
                strip((x,room.height(x)-.024,z),(x,y,z),.018,.021,TEAK)
        holder=(s*2.388,3.479,-2.812)
        cyl(add(holder,(-1.181,0,0)),add(holder,(1.181,0,0)),.078,GOLD,ALLOY,8)
        for j in (-1,1):
            x=holder[0]+1.074*j
            strip((x,3.479,-2.812),(x,room.height(x)-.019,-2.741),.064,.071,BRASS,ALLOY)
        for j in range(7):
            x=holder[0]+(j-3)*.319
            with place((x,3.494,-2.793)):
                tone=hues[(j+int(s))%5]
                reach=.583+.339*sin(.468*j)
                for a in range(5):
                    x0=(a-2.5)*.064
                    c=shade(tone,.749+.231*sin(a*2.1))
                    leaf_face([(x0,0,0),(x0+.067,0,.016),
                               (x0+.071,-reach,.043),(x0,-reach,.035)],Z,c,CANVAS)
                board((0,-reach+.117,.066),(.311,.054,.027),CREAM,CANVAS,0)
                for i in range(6):
                    board(((i-2.5)*.057,-reach,.044),(.023,.095,.031),HONEY,CANVAS,0)
    bunting((-1.716,4.419,-3.448),(1.716,4.419,-3.448),.327,hues)
    for s in SIDES:
        strip((s*1.716,4.419,-3.448),(s*1.716,room.height(s*1.716),-3.448),.064,.064,GOLD,ALLOY)
