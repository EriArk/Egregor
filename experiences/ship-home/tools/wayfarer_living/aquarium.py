# SPDX-License-Identifier: GPL-3.0-or-later
"""Fitted tank surround. Water, swimmers, garden and collection stay live."""
from sewing import *


def cabinet():
    # Leave clear rectangles at x=±.66, y=.35, z=.404 for the real species
    # plates. The brass hardware is above them on the oven-painted doors.
    rounded((0,.047,0),(2.715,.134,.725),NAVY,ENAMEL,.068,.017)
    rounded((0,.361,-.016),(2.753,.627,.715),WALNUT,WOOD,.059,.021)
    facing((0,.357,.345),(2.707,.621,.057),NAVY,ENAMEL,.054,.012)
    for side in (-1,1):
        x=side*.661
        drawer((x,.379,.372),(1.292,.487,.041),"26595a",ENAMEL,.049,.01)
        frame((x,.371,.392),(1.224,.415),.038,.005,"356161",ENAMEL,4)
        # Turned knob outside both possible signs.
        with place((side*1.209,.551,.394),pitch(pi/2)):
            turn(O,[(0,.042),(.018,.037),(.021,.025),(.036,.021),(.042,.034),
                    (.055,.031),(.061,.026),(.065,.012)],NICKEL,ALLOY,16)
            hoop((0,.015,0),.039,.003,BRASS,ALLOY,16,5)
        for dx in (-.394,.394):
            x=side*.695+dx
            facing((x,.090,.377),(.549,.067,.017),PETROL,ENAMEL,.03,.004,4)
            for i in (-1,1):
                box((x,.09+i*.014,.393),(.48,.011,.013),NICKEL,ALLOY,.002)
    rounded((0,.641,.023),(2.778,.074,.791),OAK,WOOD,.055,.017)
    cyl((-1.316,.639,.418),(1.316,.639,.418),.007,GOLD,ALLOY,7)


def port():
    box((0,1.241,-.323),(2.743,1.086,.089),NAVY,ENAMEL,.013)
    for side in (-1,1):
        facing((side*1.338,1.242,-.015),(.09,1.103,.714),WALNUT,WOOD,.04,.021)
        box((side*1.286,1.217,-.026),(.018,1.057,.635),"16444d",ENAMEL,.004)
    # Real glass is at +.359. The brass seal rolls inward to meet it.
    casting((0,1.228,.327),(2.799,1.200,.158),(2.567,.997,.153),.229,.014,WALNUT,WOOD)
    frame((0,1.228,.401),(2.604,1.035),.169,.011,NICKEL)
    frame((0,1.228,.411),(2.649,1.077),.191,.004,GOLD)
    frame((0,1.228,.40),(2.786,1.189),.223,.008,BRASS)
    for side in (-1,1):
        for sign in (-1,1):
            for j in (0,1,2):
                a=pi/4*j
                x,y=side*(1.111+.224*cos(a)),1.228+sign*(.322+.224*sin(a))
                cyl((x,y,.405),(x,y,.411),.0085,NICKEL,ALLOY,8)
    rounded((0,1.784,0),(2.751,.111,.764),WALNUT,WOOD,.034,.015)
    rounded((0,1.723,.006),(2.507,.025,.509),"55d7ee",LIT,.037,.007,4)
    rounded((0,.784,0),(2.616,.083,.662),"90886b",PLAIN,.047,.016)
    # A submerged, tinted plane behind the original moving plants. It ends
    # just in front of the opaque water panel, far behind the swimming lanes.
    quilt(2,2,lambda u,v:((u-.5)*2.624,.72+v*1.004,-.253),"d6f8e3",GLASS)
    # The surface can be seen through the front pane at low viewing angles.
    quilt(16,5,lambda u,v:((u-.5)*2.56,1.672+.003*sin(u*24+v*9),v*.572-.251),
          "65e7ea",GLASS,True,lambda u,v:(2+u,v))


def armillary():
    turn(O,[(0,.084),(.011,.085),(.018,.074),(.024,.044),(.038,.029),
            (.068,.014),(.076,.025)],BRASS,ALLOY,17)
    with place((0,.178,0),roll(-.31)):
        for a in [0,.67,1.29]:
            with place(O,yaw(a)),place(O,pitch(pi*.5)):
                hoop(O,.109,.004,GOLD,ALLOY,24,5)
        cyl((0,-.122,0),(0,.122,0),.003,BRASS,ALLOY,7)
        for a in [0,pi/2,pi,1.5*pi]:
            cyl((.102*cos(a),0,.102*sin(a)),(.127*cos(a),0,.127*sin(a)),.004,BRASS,ALLOY,6)
        hoop((0,.001,0),.126,.006,BRASS,ALLOY,28,6)
        with place(O,roll(.6)):
            hoop((0,.001,0),.112,.0037,GOLD,ALLOY,25,5)
        ell(O,(.026,.026,.026),GOLD,ALLOY,12,6)
        ell((.106,0,0),(.01,.01,.01),NICKEL,ALLOY,8,5)


def locker():
    # The filter returns and illuminated nine-slot status panel remain in
    # their original positions. Both cupboards sit forward of the equipment.
    facing((0,2.013,-.325),(2.744,.486,.076),NAVY,ENAMEL,.047,.016)
    rounded((0,1.831,.021),(2.811,.054,.815),WALNUT,WOOD,.08,.016,5)
    for side in (-1,1):
        x=side*1.345
        box((x,2.019,.026),(.052,.337,.738),WALNUT,WOOD,.014)
    x=.863
    facing((x,2.014,.146),(.931,.348,.232),EARTH,WOOD,.035,.014)
    for s in (-1,1):
        a=x+.226*s
        drawer((a,2.014,.287),(.446,.307,.077),IVORY,ENAMEL,.042,.012)
        frame((a,2.014,.32),(.439,.306),.045,.004,BRASS)
        slot(a-.104*s,1.952,.326,.085,.041,NICKEL)
    rounded((0,2.189,.244),(2.762,.062,.33),WALNUT,WOOD,.033,.014)
    ivy((-1.031,1.856,.236),.931,1,.941,False)
    books((-.797,1.856,.221),.923,5)
    with place((-.401,1.857,.237)):
        armillary()
    for x in (-1.259,-.859,-.275):
        cyl((x,1.845,.393),(x,1.972,.393),.009,BRASS,ALLOY,8)
    cyl((-1.27,1.947,.391),(-.255,1.947,.391),.0095,NICKEL,ALLOY,8)


def eelgrass(x,z,h,n):
    palette=("327b56","8a9e2e","60af56","209a6d","7fc871","4a9955")
    for j in range(n):
        u=j/max(1,n-1)-.5
        p=(x+u*.186,.817,z+.031*sin(j*5))
        tall=h*(.51+rr(-.11,.08)+.46*cos(u*3))
        phase=rr(0,6.28)
        width=rr(.012,.028)
        c=choose(palette)
        def blade(a,b):
            wave=.063*sin(5.4*b+phase)
            half=width*max(.019,sin(pi*b))**.57
            twist=b*3+phase
            lateral=(a*2-1)*half
            return add(p,(b*tall*(wave+u*.32)+lateral*cos(twist),
                         tall*b+.004*sin(b*9),
                         .024*b*cos(b*5+phase)+lateral*sin(twist)+.006*sin(a*pi)*sin(b*pi)))
        quilt(2,12,blade,lambda a,b:shade(c,.52+.56*b+.14*sin(pi*a)),LEAF,lining=True)


def frond(p,h,s):
    pts=[]
    for j in range(13):
        t=j/12
        a=h*(s*t*.136+.041*sin(8*t))
        q=add(p,(a,h*t,.012*sin(6*t)))
        pts.append(q)
        if not j:continue
        for direction in (-1.,1.):
            size=.037+.057*sin(pi*t)
            tip=add(q,(size*direction*rr(.78,1.13),size*rr(.49,1.11),rr(.002,.04)))
            c=choose(("88ac41","459456","ab7b42","a44835"))
            leaf(q,tip,.013,c,.44*sin(4*j),False)
    tube(pts,[.008-.004*i/12 for i in range(13)],"659946",LEAF,5)


def riverbed():
    # The middle is open in front of the original garden. Tall foliage rises
    # in the back corners; pebbles stay below the lowest occupied lane.
    for s in (-1,1):
        eelgrass(1.115*s,-.111,.757,10)
        eelgrass(1.017*s,.227,.356,9)
        eelgrass(.828*s,-.187,.417,6)
        frond((.953*s,.817,-.163),.58,s)
        frond((1.091*s,.821,.103),.612,s)
    for j in range(62):
        x=rr(-1.21,1.21)
        r=rr(.016,.048)
        if j<12:
            x=(1 if j<6 else -1)*rr(.98,1.167)
            r=rr(.034,.097)
        p=(x,.817+r*.089,rr(.072,.262))
        ell(p,(r*1.32,r*.85,r),choose(("38727c","6a715c","7a9976","708d83","969877")),PLAIN,8,4)
    for i in range(11):
        x=-1.139+.227*i
        h=rr(.066,.098)+.773*max(0.,abs(x)-.87)
        z=.199+.048*sin(i*2)
        eelgrass(x,z,h,6)
    for s in [-1,1]:
        frond((.642*s,.808,-.208),.344,-s)
        eelgrass(.498*s,-.188,.302,7)
        eelgrass(1.131*s,.003,.804,11)


@fixed_seed(31305)
def build():
    cabinet()
    port()
    locker()
    riverbed()
