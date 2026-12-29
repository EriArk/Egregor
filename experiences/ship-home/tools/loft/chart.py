# SPDX-License-Identifier: GPL-3.0-or-later
"""A tilting coast survey with a geared, miniature harbour above its axis.
North on the dial is -Z on the original coast. The real quay gets a pin.
"""
from casting import *

CENTRE = (3.755,1.211,3.20)
FRAME = (Z,(-sin(.94),cos(.94),0),(-cos(.94),-sin(.94),0))
RADIUS = .565


def relief():
    # A regular lattice in local survey UVs. Only the topographic sheet
    # uses vertex texture reads. No mesh rebuild or height queries on visits.
    mesh = meshes[RELIEF]
    n = 54
    last = []
    with place(CENTRE,FRAME):
        for j in range(n+1):
            row = []
            for i in range(n+1):
                a,b = 2*i/n-1,2*j/n-1
                x,z = a*sqrt(1.-.5*b*b), b*sqrt(1.-.5*a*a)
                p = (x*RADIUS,.019,z*RADIUS)
                row.append(mesh.vertex(p,Y,WHITE,(x+1)*.5,(z+1)*.5))
            if last:
                mesh.connect(last,row)
            last = row


def gimbal():
    with place((3.86,0,3.2)):
        rounded((.031,.083,0),(1.058,.166,1.666),INK,METAL,.22,.017,3)
        rounded((.031,.184,0),(.976,.083,1.552),BRASS,METAL,.22,.013,3)
        box((.126,.451,0),(.587,.46,1.259),"efd9c8",HOUSE,.058)
        box((.126,.666,0),(.628,.153,1.328),OAK,WOOD,.035)
        for j in range(9):
            slab((-.171,.428,(j-4)*.123),(.025,.277,.068),GUN,METAL)
        for s in SIDES:
            z = .728*s
            line = [(.152,.184,z),(.15,.572,z),(-.08,1.087,z),(-.08,1.243,z)]
            band(line,.189,.142,BRASS)
            tube([add(p,(0,0,.074*s)) for p in line],.029,MOSS,PAINT,6)
            # Side brackets wrap both bearings. Leave room for the upper
            # armature to be read against the recessed black workshop.
            band([(-.109,1.212,z),(.235,1.593,z),(.235,2.093,z),(.44,2.42,z)],
                 .101,.097,COPPER)
            with place((-.105,1.211,.654*s),yaw(pi if s<0 else 0)):
                disk((0,0,-.03),.117,.177,HONEY,WOOD)
                disk((0,0,.131),.102,.056,BRASS)
                disk((0,0,.19),.065,.019,INK,METAL,8)
                rim((0,0,.204),.052,.008,MINT,OPAL,14)
    with place(CENTRE,FRAME):
        turn(O,[(-.244,.131),(-.19,.303),(-.133,.487),(-.105,.649),
                (-.061,.694),(-.016,.70),(-.004,.677)],OAK,WOOD,40)
        turn(O,[(-.051,.697),(-.013,.703),(.006,.693)],BRASS,METAL,48)
        turn(O,[(.004,.664),(.013,.654),(.013,.563),(-.012,.561)],
             INK,PAINT,64,False)
        for r,h,c in ((.682,.013,GOLD),(.653,.017,PEARL),(.567,.017,GOLD)):
            hoop((0,.014,0),r,h,c,METAL,64,5)
        for i in range(72):
            with place(O,yaw(tau*i/72)):
                slab((0,.016,.619),(.009,.011,.044 if i%3==0 else .023),SUN,METAL)
                if i%9==0:
                    with place((0,.025,.61),pitch(-pi/2)):
                        ray(O,.071 if i%18==0 else .049,RED if i==36 else SUN,
                            OPAL if i==36 else METAL)
    # An illuminated kite on a travelling rail rides from the correct side
    # of the station to the lower centre as this very ferry comes in.
    with place((3.657,1.835,3.2),yaw(-pi/2)):
        pts = arc((0,.005,0),.68,.06,pi-.06,28)
        tube(pts,.026,BRASS,METAL,7)
        tube([add(p,(0,0,.024)) for p in pts],.008,SUN,OPAL,6)
        for i in range(0,29,2):
            globe(pts[i],.029,MINT,OPAL)
        for s in SIDES:
            tube([(s*.626,.245,0),(s*.728,.144,-.218),
                  (s*.728,-.072,-.447)],.035,COPPER,METAL,6)
        # Authored at the top, rotated in the vertex shader to follow arc.
        with place((0,.685,.047)):
            ell(O,(.064,.053,.052),GOLD,RUNNER,8,4)
            ray((0,0,.039),.117,"fff4ac",RUNNER)
    # Central lamp and a service tray seat the miniature.
    with place((3.978,1.882,3.20)):
        rod((.128,0,-.758),(.128,0,.758),.06,GUN)
        spun(O,.223,.071,INK,n=20)
        spun((0,.06,0),.193,.033,BRASS,n=20)
        spun((0,.084,0),.147,.03,MINT,OPAL,n=20)


def model(family):
    with place((3.978,1.995,3.20)):
        turn(O,[(0,.045),(.044,.045),(.112,.159),(.182,.193),(.214,.224),
                (.233,.188),(.268,.064),(.32,.039)],GOLD,METAL,16)
        hoop((0,.172,0),.217,.013,SUN,HOT,24)
        if family=="prism":
            for i in range(3):
                with place((0,.204,0),roll((i-1)*.412)):
                    hoop(O,.287,.018,BRASS,METAL,24)
            turn(O,[(.251,.103),(.281,.115),(.462,.012)],"aecaff",OPAL,6)
            for i in range(6):
                with place(O,yaw(pi*i/3)):
                    bar((.11,.184,0),(.273,.334,0),.021,.026)
                    globe((.273,.334,0),.043,"d9f4ff",OPAL)
        elif family=="cinder":
            for i in range(4):
                with place(O,yaw(pi*(.25+.5*i))):
                    box((.214,.194,0),(.219,.093,.139),RED,PAINT,.012)
                    turn((.248,0,0),[(.06,.032),(.178,.07),(.32,.037),
                                    (.377,.052),(.392,.046)],COPPER,METAL,8)
                    spun((.248,.389,0),.039,.022,GOLD,HOT,8)
            hoop((0,.211,0),.334,.021,INK,METAL,20)
        else:
            turn(O,[(.195,.189),(.239,.173),(.327,.097),(.353,.048)],JADE,PAINT,16)
            for j in range(2):
                hoop((0,.124+j*.114,0),.289,.018,MINT,OPAL,24)
            for i in range(8):
                with place(O,yaw(pi*i/4)):
                    rod((.159,.201,0),(.284,.201,0),.013)
                    ell((.284,.197,0),(.052,.101,.046),BRASS,METAL,6,4)
                    globe((.284,.299,0),.024,MINT,OPAL)
        globe((0,.37,0),.048,GOLD,HOT)
        rod((0,.28,0),(0,.491,0),.012)
