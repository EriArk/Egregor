# SPDX-License-Identifier: GPL-3.0-or-later
"""A two-dog lifting head and a returnable rigid pallet. +Y from its sole."""
from mill import *


def head():
    # Spinning ferrule over a sliding crosshead. The slot faces the teeth.
    turn(O,[(.158,.121),(.211,.113),(.276,.057),(.323,.052),(.35,.036)],
         BRASS,ALLOY,12)
    cyl((0,.207,0),(0,.238,0),.11,GUN,ALLOY,14)
    cyl((0,.281,0),(0,.304,0),.061,NICKEL,ALLOY,12)
    with place(O, VIEW):
        plate_xy((0,.143,0),(.666,.115,.23),GUN,ALLOY,.042,.012)
        plate_xy((0,.188,0),(.617,.063,.247),SAFETY,ENAMEL,.023,.008)
        for s in SIDES:
            box((0,.116,.119*s),(.571,.04,.025),NICKEL,ALLOY,.005)
            with place((0,.184,.139*s),yaw(pi if s<0 else 0)):
                disc(O,.08,BRASS,ALLOY,.027,14)
                disc((0,0,.008),.053,SAFETY,WORK,.014,14)
                for i in range(3):
                    with place((.148+i*.055,0,-.009),roll(-.48)):
                        box(O,(.029,.058,.009),TAR,ENAMEL,0)
                    with place((-.148-i*.055,0,-.009),roll(.48)):
                        box(O,(.029,.058,.009),TAR,ENAMEL,0)
            stud((s*.298,.136,.123))


def jaw(s):
    # Local X is deck +/-Z. Slide apart 135 mm on *each* side before rising.
    with place(O, yaw(-s*pi/2)):
        box((.147,.026,0),(.071,.16,.144),PAINT,COAT,.013)
        box((.117,-.031,0),(.13,.062,.147),GOLD,ALLOY,.008)
        box((.147,.116,0),(.099,.049,.182),NICKEL,ALLOY,.006)
        for v in SIDES:
            with place((.146,.037,v*.082),yaw(pi if v<0 else 0)):
                disc(O,.033,GUN,ALLOY,.017,10)
                stud((0,0,.009),.019)


def bridle():
    table((0,.122,0),(1.226,.099,1.096),TAR,PLAIN,.074,.012,2)
    for s in SIDES:
        box((.45*s,.045,0),(.168,.09,1.083),OILED,WOOD,.014)
        for i in range(3):
            box((0,.183,.427*(i-1)),(1.211,.04,.138),OAK,WOOD,.007)
    for i in range(4):
        with place(O,yaw(i*pi/2)):
            z = .536 if i%2==0 else .596
            width = 1.203 if i%2==0 else 1.096
            box((0,.134,z),(width,.117,.052),PAINT,COAT,.011)
            for j in range(2):
                box((0,.244+j*.115,z-.009),(width-.096,.088,.044),
                    "d28d52" if j else OAK,WOOD,.008)
            box((0,.441,z),(width,.058,.051),PAINT,TRIM,.008)
            for s in SIDES:
                for h in (.244,.359):
                    stud(((width*.5-.152)*s,h,z+.022),.015)
            if i in (0,3):
                stamp((0,.318,z+.047),.108)

    # Converging lifting bars are pinned to the corner irons, so they stand
    # up under their own weight when the head has been withdrawn.
    for x in SIDES:
        for z in SIDES:
            p = (.547*x,.841,.507*z)
            q = (.082*x,1.375,.076*z)
            box((.547*x,.469,.507*z),(.085,.752,.084),PAINT,COAT,.013)
            box((.547*x,.217,.507*z),(.121,.176,.113),BRASS,ALLOY,.014)
            box((.547*x,.474,.507*z),(.11,.082,.107),GUN,ALLOY,.006)
            bar(p,q,.05,.056,SAFETY,ENAMEL)
            bar(madd(p,Y,.025),madd(q,Y,.017),.021,.025,IVORY)
            cyl(madd(p,X,-.071),madd(p,X,.071),.062,GUN,ALLOY,10)
            cyl(madd(p,X,.071*x),madd(p,X,.084*x),.035,GOLD,ALLOY,8)
            for a,b in ((p,q),(q,p)):
                cyl(mix(a,b,.068),mix(a,b,.132),.044,BRASS,ALLOY,8)
    # Shoulder at y=1.50 lands directly on the closed dogs. The 40 mm
    # neck clears the 52 mm inside half-gap. The lift cap radius is 96 mm.
    table((0,1.355,0),(.239,.071,.223),GUN,ALLOY,.038,.01,2)
    cyl((0,1.366,0),(0,1.505,0),.04,NICKEL,ALLOY,14)
    turn(O, [(1.50,.096),(1.542,.096),(1.563,.072)],GOLD,ALLOY,16)
