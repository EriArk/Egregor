# SPDX-License-Identifier: GPL-3.0-or-later
"""Real occupational displays. All props land on the same two shelf heights."""
from tackle import *


def case(p,w,h,d,c,lod):
    with place(p):
        box((0,h*.48,0),(w-.076,h*.96,d-.056),shade(c,.79),WOOD,0)
        for s in SIDES:
            box((s*(w-.044)*.5,h*.5,.0),(.044,h,d),c,WOOD,0)
            box((0,h*.593,s*d*.473),(w-.05,h*.78,.057),c,WOOD,.006 if not lod else 0)
            if not lod:
                box((s*(w-.081)*.5,h*.5,d*.51),(.06,h,.025),BRONZE,ALLOY,0)


def seedlings(lod):
    for j,u in enumerate([-1.486,-.711,.0,.687,1.453]):
        d=.229 if j%2 else .314
        z=.553+.19*(j%2)
        h=.254+.14*(1-j%2)
        jar((u,0.,z),d,h,[WINE,LAGOON,RUSK][j%3],lod)
        bouquet((u,h-.013,z),1.24 if j%2 else 1.67,lod)
    for i in range(7 if not lod else 4):
        x=(i-3)*.529 if not lod else (i-1.5)*.838
        with place((x,.398,-.533)):
            jar(O,.16,.188,LAGOON if i%2 else TEAK,lod)
            if lod<2:
                bouquet((0,.168,.0),.972,lod)


def seals(lod):
    box((.0,.049,.52),(1.631,.098,.625),STEEL,ALLOY,.021)
    for x in [-.61,.61]:
        for y in [.143,.395]:
            box((x,y,.483),(.236,.16,.437),COPPER,ALLOY,0)
        cyl((x,.0,.461),(x,.692,.461),.098,STEEL,ALLOY,7)
    cyl((-.754,.706,.46),(.734,.706,.46),.101,GOLD,ALLOY,8)
    with place((.0,.588,.711)):
        with place(O,pitch(pi*.5)):
            race(O,.442,.103,.164,GARNET,ENAMEL,16 if not lod else 10)
        cyl((.0,.0,-.367),(.0,.0,.146),.154,BRONZE,ALLOY,9)
        for i in range(6):
            with place(O,roll(i*pi/3)):
                box((.0,.248,.0),(.063,.35,.078),COPPER,ALLOY,0)
        disc((0,0,.149),.081,GOLD,ALLOY,.023,8)
    if lod<2:
        for u in [-1.66,-1.117,1.117,1.66]:
            for i in range(4):
                race((u,.059+.116*i,.661),.184,.111,.113,TEAK if i%2 else GOLD,ALLOY,9)
        for k in range(6):
            p=((k-2.5)*.614,.398,-.52)
            cyl(p,madd(p,Y,.267),.194,SILVER if k%2 else STEEL,ALLOY,7)
            stripe(madd(p,Y,.219),.211,.06,COPPER,ALLOY,7)


def paper(p, length, lod):
    with place(p):
        r=.102
        cyl(O,(0,length,0),r,CHALK,CANVAS,8)
        if not lod:
            stripe((0,length*.347,0),r+.007,.076,GARNET,CANVAS,8)
            race((0,length,0),.074,.029,.016,TEAK,WOOD,9)


def charts(lod):
    # Tilt the drawing board on its rear legs. Scrolls run over both lips.
    for s in SIDES:
        box((s*.697,.265,.214),(.083,.53,.083),TEAK,WOOD,0)
    with place((0,.323,.605),pitch(.472)):
        box((0,0,0),(1.83,.092,1.04),TEAK,WOOD,.017)
        box((0,.049,0),(1.77,.014,.949),CHALK,CANVAS,0)
        for s in SIDES:
            with place((s*.773,.15,-.485),pitch(pi*.5)):
                paper(O,.97,lod)
        if not lod:
            for j in range(3):
                p=[(-.57+.195*k,.069,.148*sin(k*2.17+j*.61)+(j-1)*.179) for k in range(7)]
                tube(p,.017,LAGOON if j!=1 else GARNET,ENAMEL,5)
            for s in SIDES:
                post((.27,.098,-.18),(.0,.092,s*.182),.028,GOLD,ALLOY)
    for s in SIDES:
        case((s*1.46,.0,.563),.83,.367,.669,RUSK,lod)
        for j in range(3):
            with place((1.46*s+.226*(j-1),.262,.573),roll(.108*(j-1))):
                paper(O,.414+.223*(j%2),lod)
        if lod<2:
            for i in range(2):
                with place((.342*s,.494+i*.2,-.531),roll(-s*pi*.5)):
                    paper(O,1.409,lod)


def bread(lod):
    for j,u in enumerate([-1.363,.0,1.363]):
        case((u,0.,.57),1.194,.253,.869,RUSK,lod)
        for k in range(4):
            a = -.177 if j==1 else -.398
            with place((u+(k-1.5)*.265,.369,.594),pitch(a)):
                if j!=1:
                    for n in range(2):
                        ell((0,.0,n*.365-.157),(.134,.137,.174),"ea903e",PLAIN,7,5,.54)
                else:
                    ell(O,(.12,.138,.433),"efa146",PLAIN,7,5,.45)
                    if not lod:
                        for i in range(3):
                            with place((0,.128,(i-1)*.155),yaw(.49)):
                                ell(O,(.068,.013,.024),CHALK,PLAIN,5,3)
    if lod<2:
        for j in range(5):
            with place(((j-2)*.71,.399,-.562)):
                turn(O,[(0,.214),(.226,.297),(.44,.19),(.511,.081),(.572,.162)],CHALK,CANVAS,8)
                stripe((0,.456,0),.19,.071,GARNET,CORD,8)


def parcel(p,w,h,d,c,lod):
    with place(p):
        box((0,h*.5,0),(w,h,d),c,CANVAS,.018 if not lod else 0)
        box((0,h*.5,0),(.047,h+.009,d+.01),CHALK,CORD,0)
        box((0,h*.5,0),(w+.012,h+.014,.051),WINE,CORD,0)
        if not lod:
            disc((.0,h*.6,d*.5+.021),.049,GARNET,PLAIN,.026,7)


def postbags(lod):
    for d in SIDES:
        for j in range(2):
            for k in range(2+j):
                with place((d*(.918+j*.688),.017+.207*k,.615),yaw(.098*sin(k*3.47+j))):
                    parcel(O,.574,.207,.687,[RUSK,"be845b",LAGOON][k],lod)
        if lod<2:
            for j in range(3):
                parcel((d*(.33+.646*j),.407,-.513),.61,.394,.551,TEAK,lod)
    case((0,0,.59),1.022,.286,.726,TEAK,lod)
    for i in range(4):
        with place((.0,.439,.32+.143*i),pitch(-.21)):
            box(O,(.826,.452,.089),[GARNET,SAFFRON,GOLD,CHALK][i],CANVAS,.01)
            if i==3:
                for s in SIDES:
                    post((s*.388,.196,.061),(.0,-.031,.061),.023,TEAK,CORD)
                disc((0,-.016,.083),.067,GARNET,PLAIN,.026,9)


def lenses(lod):
    # An inclined refractor, with separate tripod, drawtube and eyepiece.
    for j in range(3):
        with place((0,.0,.542),yaw(j*tau/3)):
            post((0,0,.513),(0,.628,.0),.046,TEAK)
    cyl((0,.514,.542),(0,.704,.542),.114,COPPER,ALLOY,8)
    with place((0,.704,.542),roll(-1.324)):
        turn(O,[(-.85,.051),(-.474,.078),(-.473,.119),(.62,.134),(.67,.19),(.81,.19)],
             COPPER,ALLOY,10)
        for y,r in [(-.84,.084),(-.39,.136),(.48,.157),(.81,.2)]:
            stripe((0,y,0),r,.078,GOLD,ALLOY,10)
        cyl((0,.8,0),(0,.848,0),.163,WATER,LIGHT,9)
    for s in SIDES:
        turn((s*1.412,.0,.548),[(0.,.34),(.08,.32),(.12,.138),(.264,.107)],GOLD,ALLOY,8)
        with place((s*1.412,.494,.548)):
            ell(O,(.276,.276,.276),LAGOON if s<0 else WINE,ENAMEL,10,6,.61)
            for i in range(2):
                with place(O,pitch(i*1.313+.42)):
                    race(O,.332+.048*i,.039,.046,GOLD,ALLOY,13)
    if lod<2:
        for i in range(8):
            p=((i-3.5)*.45,.398,-.541)
            cyl(p,madd(p,Y,.221),.133,BRONZE,ALLOY,8)
            ell(madd(p,Y,.214),(.104,.161,.104),ICE,LIGHT,7,4)


STOCK = dict(seedlings=seedlings,seals=seals,charts=charts,bread=bread,post=postbags,lenses=lenses)


def build(key,lod):
    with place((.0,TOP,.0)):
        box((0.,.012,.559),(4.043,.024,1.191),SALT,TAPE,0)
        if lod==2:
            for i in range(4):
                box(((i-1.5)*.94,.25,.433),(.826,.51-i*.063,.687),RUSK if i%2 else SALT,HULL,0)
            return
        for d in SIDES:
            box((d*1.941,.197,-.535),(.075,.394,.654),RUSK,WOOD,0)
        box((0,.364,-.514),(4.026,.068,.723),TEAK,WOOD,0)
        box((0,.366,-.146),(4.026,.082,.049),GOLD,ALLOY,0)
        STOCK[key](lod)
        bunting((-2.063,1.336,1.146),(2.063,1.336,1.146),.088,11,.153,lod)
        for s in SIDES:
            lantern((s*1.732,1.012,.959),.078,ICE,lod)
            post((s*1.732,1.061,.959),(s*1.732,1.413,.959),.032,COPPER,ALLOY)
