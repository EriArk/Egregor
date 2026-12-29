# SPDX-License-Identifier: GPL-3.0-or-later
"""Thin real inlay over the original unobstructed floor, all tops < 15 mm."""
from framing import *

PLANS = ("slipway","quarry","track","drain","hearth","meridian","warp","rosette","pine")


def tile(points,y,tone,finish):
    leaf_face([(x,y,z) for x,z in points],Y,tone,finish)


def inset(cx,z,r,n,tone,mat=CANVAS,y=.006,a=0.):
    tile([(cx+r*sin(a+j*tau/n),z+r*cos(a+j*tau/n)) for j in range(n)],y,tone,mat)


def ribbon(a,b,w,y,col,mat=ALLOY):
    length = hypot(b[0]-a[0],b[1]-a[1])
    x,z = (b[1]-a[1])*w/(2*length), (a[0]-b[0])*w/(2*length)
    tile([(a[0]-x,a[1]-z),(a[0]+x,a[1]+z),(b[0]+x,b[1]+z),(b[0]-x,b[1]-z)],y,col,mat)


def circle(cx,z,r,w,y,c,n=48,mat=ALLOY):
    with place((cx,y,z),pitch(-pi/2)):
        crescent(O,r,w,c,mat,n=n)


def plank(points,tone):
    # Clip the two diagonal ends to the existing sill and back plate.
    for sign in SIDES:
        edges=points
        points=[]
        for (x,z),(u,v) in zip(edges,edges[1:]+edges[:1]):
            if sign*z<=4.23:
                points.append((x,z))
            if (sign*z<4.23)!=(sign*v<4.23):
                points.append((x+(4.23*sign-z)*(u-x)/(v-z),4.23*sign))
    if len(points)>=3:
        tile(points,0.,tone,WOOD)


def boards(pattern):
    wood = {
        "slipway":['995937','b17444','c28655','af693d'],
        "meridian":['71402b','7d4736','6a3f37','8d503b'],
        "pine":['99563e','b97744','cc915b','c18350'],
        "warp":['ab6041','b96942','c8804b','9d6641']
    }
    if pattern=="pine":
        # Mirror the joint at the centre of the room to make a chevron.
        for s in SIDES:
            for i in range(27):
                z = i*.36-5.50
                if z>4.2:
                    continue
                for j in range(3):
                    x = j*1.26
                    q = z+x*.32
                    plank([(s*x,q),(s*(x+1.251),q+.401),
                           (s*(x+1.251),q+.753),(s*x,q+.352)],choose(wood[pattern]))
        return
    if pattern in wood:
        for i in range(33):
            x = (i-16)*.229
            b = -.72+.83*(i%4)
            for a,t in [(-4.228,b),(b,4.228)]:
                inlay((x,0.,(a+t)*.5),.225,t-a-.006,choose(wood[pattern]),WOOD,.004)
                for end in (a+.047,t-.047):
                    inlay((x,.001,end),.018,.017,COCOA,ALLOY)
        return
    if pattern=="rosette":
        for i in range(24):
            for j in range(22):
                x,z = (j-10.5)*.35,(i-11.5)*.353
                mat = ['c5c7a4','e4d7bb','b2c7b0','dbc7a6'][(i*7+j*11)%4]
                inlay((x,0.,z),.346,.348,mat,POT,.004)
                if i%2 and j%2:
                    inset(x-.175,z+.176,.069,4,WHITE,TRADE,.001)
        return
    if pattern=="drain":
        for i in range(18):
            for j in range(20):
                x,z=(i-8.5)*.431,(j-9.5)*.424
                col = ['7da49e','6b9796','86a4a2','6e9092'][(13*i+5*j)%4]
                inlay((x,0.,z),.423,.416,col,POT,.006)
        return
    clay = pattern=="hearth"
    n,m = (20,14) if clay else (10,8)
    for i in range(n):
        z=(i+.5-n*.5)*8.48/n
        for j in range(m+1):
            x=(j-m*.5+(i%2)*.5)*7.56/m
            left,right=max(-3.79,x-3.78/m+.004),min(3.79,x+3.78/m-.004)
            if right-left<.02:
                continue
            if clay:
                tone=choose(['c46a4c','c8815a','e89162','c37349','c68761'])
            else:
                tone=choose(['695c56','755e53','594f4b','74615d'] if pattern=="quarry" else
                            ['7d695b','9e8165','928067','86705e'])
            inlay(((left+right)*.5,0.,z),right-left,8.48/n-.008,tone,POT,.006)


def slipway():
    # Floor cradles straddle the timber walk. Manila binding along both edges.
    for s in SIDES:
        x = -.93+s*.96
        inlay((x,.003,.98),.317,4.86,SEA,ENAMEL)
        for d in SIDES:
            inlay((x+.132*d,.004,.98),.023,4.82,GOLD,ALLOY)
        for i in range(32):
            z = -.1+(.148*i-.983)
            ribbon((x-.094,z-.049),(x+.094,z+.045),.044,.006,FOAM,CANVAS)
    for side in SIDES:
        x=side*2.44
        for i in range(2):
            for t in SIDES:
                z = -.97+i*3.81
                inlay((x+.343*t,.006,z),.084,.866,BRASS,ALLOY)
                for dz in SIDES:
                    inset(x+.343*t,z+.366*dz,.024,6,INK,ALLOY,.008)
    with place((-.92,.006,-.28),pitch(-pi/2)):
        crescent(O,.58,.029,CREAM,CANVAS,n=36)
        windrose((0,0,.002),.452,CANVAS)


def rails(kind):
    # The rail slots are painted rebates. No collision lip on a walkable line.
    for s in SIDES:
        axis=(.976 if kind=="track" else 1.639)*s
        inlay((axis,.002,.914),.218,4.665,INK,ALLOY)
        for edge in SIDES:
            inlay((axis+edge*.089,.004,.914),.038,4.665,BRASS,ALLOY)
        if kind=="drain":
            for j in range(37):
                inlay((axis,.005,-1.31+j*.123),.153,.038,NICKEL,ALLOY)
        else:
            inlay((axis,.003,.914),.056,4.665,STEEL,ALLOY)
            for j in range(11):
                z=-1.13+.399*j
                inlay((axis,.005,z),.244,.068,STEEL,ALLOY)
                inset(axis,z,.026,6,GOLD,ALLOY,.007)
        if kind=="track":
            for i in range(8):
                z=-.844+.517*i
                ribbon((axis+s*.17,z-.056),(axis+s*.528,z+.093),.116,.004,
                       OCHRE if i%2 else CREAM,ENAMEL)
        if kind=="quarry":
            for j in range(9):
                inlay((s*2.334,.002,-1.13+j*.194),1.017,.133,INK,ALLOY)
                inlay((s*2.334,.004,-1.13+j*.194),.911,.052,COPPER,ALLOY)
    if kind=="quarry":
        for r,h,col in [(1.06,.003,BRASS),(1.01,.005,COCOA),(.94,.007,SLATE)]:
            inset(-.336,.009,r,8,col,ALLOY,h,pi/8)
        for i in range(8):
            a=i*pi*.25
            inset(-.336+.931*sin(a),.009+.931*cos(a),.039,6,GOLD,ALLOY,.011)
    elif kind=="drain":
        for i in range(3):
            for s in SIDES:
                ribbon((-.46,.074+i*.376),(-.46+.436*s,.239+i*.376),.052,.004,CREAM,ENAMEL)


def rose(kind):
    cx=-.468
    z=.182
    count=12 if kind=="meridian" else 8
    base={"meridian":BALTIC,"rosette":NEEDLE,"hearth":WINE}[kind]
    inset(cx,z,1.426,48,base,CANVAS,.003)
    for r,w,c in [(1.407,.043,GOLD),(1.326,.019,BONE),(1.097,.021,GOLD),(.62,.016,BONE)]:
        circle(cx,z,r,w,.005,c)
    for i in range(count):
        with place((cx,0,z),yaw(i*tau/count)):
            if kind=="meridian":
                tile([(-.163,.393),(0.,.08),(0,1.283)],.006,GOLD,ALLOY)
                tile([(.163,.393),(0.,.08),(0,1.283)],.006,COPPER,ALLOY)
            else:
                tile([(0,.087),(-.212,.69),(0,1.211),(.212,.69)],.006,
                     [CREAM,SAFFRON][i%2] if kind=="hearth" else [FOAM,MINT][i%2],CANVAS)
                tile([(0,.426),(-.084,.696),(0,1.063),(.084,.696)],.007,WHITE,TRADE)
            with place(O,yaw(pi/count)):
                inset(0,1.207,.059,4,CREAM,ENAMEL,.006)
    inset(cx,z,.227,16,GOLD,ALLOY,.009)
    inset(cx,z,.159,16,WHITE,TRADE,.011)


def rug(kind):
    long = kind=="warp"
    center = -.932 if long else -.554
    w = 2.365 if long else 2.981
    d = 4.326 if long else 2.33
    z = 1.037 if long else .124
    inlay((center,.005,z),w,d,WHITE,TRADE,.004)
    for s in SIDES:
        for i,c in enumerate([CREAM,OCHRE,CREAM]):
            inlay((center+s*(w*.5-.045-i*.046),.007,z),.023,d-.053,c,CANVAS)
        for j in range(46):
            x=center+((j+.5)/46-.5)*w
            inlay((x,.005,z+s*(d*.5+.028)),.018,.093,CREAM,CANVAS)
    for j in range(8 if long else 4):
        t=z+(j-3.5 if long else j-1.5)*.493
        for i in range(-2,3):
            x=center+i*(.394 if long else .504)
            inset(x,t,.164,4,CREAM if (i+j)%2 else HONEY,CANVAS,.008)
            inset(x,t,.113,4,COCOA if long else TEAL,CANVAS,.01)
            inset(x,t,.055,4,CREAM,CANVAS,.012)


def build(plan):
    board((0,-.066,0),(7.54,.112,8.48),COCOA)
    boards(plan)
    if plan=="slipway":
        slipway()
    elif plan in ("track","quarry","drain"):
        rails(plan)
    elif plan in ("meridian","rosette","hearth"):
        rose(plan)
    else:
        rug(plan)
