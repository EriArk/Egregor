# SPDX-License-Identifier: GPL-3.0-or-later
"""Floor, inlaid route, observation bench and the two brass binocular stands."""
from frame import *


def floor(b,house):
    b.barrier((0,-.155,0),(30.,.31,20.34))
    # No physical lips between slabs. The structural floor continues below
    # the coloured inlays, so its physics top stays at Y = 0 throughout.
    for i,(u,v) in enumerate(zip(BAYS,BAYS[1:])):
        w=house.stations[i][0]
        d=house.stations[i+1][0]
        for side in SIDES:
            a,g=(u,0,w*side),(v,0,d*side)
            face((u,0,0),a,g,(v,0,0),Y,"d2c1a6",FLOOR)
            face(a,g,add(g,(0,-.338,0)),add(a,(0,-.338,0)),scale(Z,side),BRONZE,ALLOY)
            for inset,ink,wide in [(1.14,house.frame,.211),(.924,GOLD,.043),(.87,INK,.047)]:
                p=(u,.004,side*(w-inset))
                q=(v,.004,side*(d-inset))
                face(p,q,add(q,(0,0,wide)),add(p,(0,0,wide)),Y,ink,ALLOY)
    # The concourse uses slate, fired tile or coloured glass for its runner.
    face((-14.8,.003,-1.566),(7.23,.003,-1.566),(7.23,.003,1.566),
         (-14.8,.003,1.566),Y,house.rug,FLOOR)
    for s in SIDES:
        for off,width,c,m in ((1.503,.024,GOLD,ALLOY),(1.393,.062,BRASS,ALLOY),(1.36,.019,IVORY,LIT)):
            z=off*s
            face((-14.8,.005,z),(-14.8,.005,z+width*s),(7.18,.005,z+width*s),(7.18,.005,z),Y,c,m)
        for i in range(20):
            x=-13.7+i*.988
            if abs(x)<2.1:continue
            h=1.221*s
            with place((x,.006,h)):
                face((-.132,0,0),(0,0,.062),(.132,0,0),(0,0,-.062),Y,
                     house.tint if i%3==0 else GOLD,LIT if i%3==0 else ALLOY)
        for i in range(5):
            x=-10.81+i*1.72
            tie((x,.008,.326*s),(x+.194,.008,.034*s),.024,.004,IVORY,LIT)
    # Flush compass and matching wind marks outside the desk.
    compass(house,0.,2.069)
    compass(house,10.43,1.271)


def compass(house,x,r):
    with place((x,.007,0)):
        turn(O,[(-.002,r),(0,r)],house.frame,ENAMEL,56)
        for off,thick,ink in ((.973,.024,GOLD),(.848,.019,house.tint),(.341,.017,GOLD)):
            ribbon((0,.001,0),r*off,thick,.002,ink,ALLOY,48)
        if house.name=="prism":
            for i in range(12):
                with place((0,.003,0),yaw(tau*i/12)):
                    v=.76 if i%2==0 else .57
                    for s in SIDES:
                        slice_face((0,0,v*r),(.133*r*s,0,.236*r),(0,0,.086*r),Y,
                                   CREAM if s>0 else GOLD,ALLOY)
        elif house.name=="cinder":
            for i in range(10):
                with place((0,.003,0),yaw(tau*i/10)):
                    face((-.173*r,0,.694*r),(-.043*r,0,.766*r),(.135*r,0,.246*r),
                         (.024*r,0,.212*r),Y,COPPER if i%2 else GOLD,ALLOY)
        else:
            for k in range(3):
                v=.376-k*.253
                pts=[(r*.71*cos(a),.003,r*(v+.086*sin(a*4))) for a in (i*pi/19 for i in range(20))]
                strip(pts,.012,GOLD if k else IVORY,ALLOY,5)
        for j in range(32):
            with place(B=yaw(j*pi/16)):
                z=r*.869
                d=.059 if j%4 else .126
                face((-.021,.004,z),(.021,.004,z),(.021,.004,z+d),(-.021,.004,z+d),
                     Y,GOLD if j%4 else IVORY,ALLOY)


def settle(b,house,side):
    # A real return seat and a small attached tea table beside the lift.
    p=(-12.824,0,4.676*side)
    b.barrier(add(p,(0,.23,0)),(.829,.46,3.641))
    b.barrier(add(p,(-.276,.722,0)),(.22,.654,3.407))
    with place(p,yaw(pi*.5)):
        table((0,.156,0),(3.467,.312,.807),GLAZE,COAT,.164,.022)
        table((0,.299,0),(3.614,.056,.842),GOLD,ALLOY,.173,.017)
        table((0,.114,.011),(3.411,.037,.823),house.tint,LIT,.147,.006)
        for i in (-1,0,1):
            x=i*1.068
            rounded((x,.408,0),(1.039,.191,.762),GLAZE,CORD,.11,.057,3)
            panel((x,.747,-.298),(1.062,.676,.205),GLAZE,CORD,.145,.046)
            for s in SIDES:
                heart((x+.248*s,.793,-.189),.041,GOLD)
        for s in SIDES:
            u=1.685*s
            panel((u,.45,0),(.103,.391,.786),COPPER,ALLOY,.049,.012)
            table((u,.631,.0),(.139,.084,.804),TEA,WOOD,.063,.017)
            b.barrier(add(p,(0,.478,-u)),(.803,.349,.119))
        # Reading lamp curls out from the frame behind the seat.
        u=side*1.28
        pts=[(u,-.013,-.463),(u,1.237,-.463),(u,1.976,-.426),
             (u,2.253,-.293),(u,2.361,.031),(u,2.261,.291)]
        strip(pts,.041,BRASS,ALLOY,9)
        with place(pts[-1]):
            turn(O,[(-.19,.321),(-.079,.229),(0,.099)],GLAZE,COAT,16)
            ell((0,-.165,0),(.274,.123,.274),CREAM,LIGHT,12,6)
            ribbon((0,-.181,0),.309,.051,.047,GOLD,ALLOY,16)
        b.drum(add(p,(-.449,1.18,-u)),.061,2.36)
        b.glow(add(p,(.291,2.023,-u)),.96,.182)


def binocular(b,house,side):
    # The sight actually points toward the hub. Both telescopes are off
    # the centreline, so the visitor can still reach the glass itself.
    p=(12.91,0,side*3.92)
    b.drum(add(p,(0,.598,0)),.49,1.196)
    b.barrier(add(p,(0,1.216,0)),(1.272,.47,.936),.38)
    with place(p):
        turn(O,[(0,.536),(.077,.521),(.139,.367),(.27,.221),(.852,.152),(1.,.29)],
             GLAZE,COAT,16)
        for h,r,d,c in ((.094,.442,.079,BRASS),(.36,.213,.063,COPPER),(.881,.204,.083,GOLD)):
            ribbon((0,h,0),r,.053,d,c,ALLOY,16)
        with place((0,1.202,0),yaw(pi*.5+.38)):
            for s in SIDES:
                u=.372*s
                panel((u,-.112,0),(.105,.521,.358),COPPER,ALLOY,.04)
                cyl((0,0,0),(u*1.19,0,0),.114,GOLD,ALLOY,12)
            with place(B=pitch(-.113)):
                for s in SIDES:
                    x=s*.157
                    with place((x,0,0)):
                        for z,r,d,c,m in ((-.347,.108,.181,INK,ENAMEL),(-.206,.149,.131,GOLD,ALLOY),
                              (.174,.153,.416,GLAZE,COAT),(.318,.189,.17,COPPER,ALLOY),
                              (.403,.164,.122,INK,ENAMEL),(.426,.124,.04,house.tint,LIT)):
                            disc((0,0,z),r,c,m,d,12)
                        with place((0,0,-.54),yaw(pi)):
                            disc((0,0,.02),.082,house.tint,LIT,.065,12)
                            dial_ring((0,0,.029),.107,.063,.082,SLATE,ALLOY,12)


def build(b,house):
    floor(b,house)
    for side in SIDES:
        settle(b,house,side)
        binocular(b,house,side)
