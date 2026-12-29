# SPDX-License-Identifier: GPL-3.0-or-later
"""Continuous low machinery bed with the receiver facing the island."""
from mill import *


def plinth():
    with place(PIVOT):
        table((0,.061,0), (2.13,.122,2.16), GUN, ALLOY,.23,.028,2)
        table((0,.139,0), (2.05,.066,2.09), OILED, WOOD,.195,.012,2)
        turn(O, [(.15,.965),(.213,.965),(.269,.887),(.31,.874),(.34,.78),
                 (1.31,.64),(1.39,.607),(1.57,.607)],GUN,ENAMEL,26)
        turn(O, [(.398,.712),(.481,.74),(1.172,.617),(1.25,.602)],PAINT,COAT,24)
        for h, r in ((.306,.833),(.398,.724),(1.325,.654),(1.547,.717)):
            cyl((0,h,0),(0,h+.042,0),r,BRASS,ALLOY,24)
        for i in range(8):
            with place(O,yaw(i*tau/8)):
                # Stiffening webs and wrench flats go through the base plate.
                fin([(.6,1.328),(.689,1.276),(.952,.308),(.727,.308)],
                    0,.125,PAINT,TRIM)
                bar((.952,.31,0),(.687,1.276,0),.039,.145,BRASS)
                if i%2:
                    cyl((1.105,.16,0),(1.105,.237,0),.088,NICKEL,ALLOY,6)
                    cyl((1.105,.23,0),(1.105,.264,0),.048,BRASS,ALLOY,8)
            with place(O,yaw((i+.5)*tau/8)):
                # Oilers on three faces and a local foundry mark above the run.
                if i in (2,4,6):
                    for j in range(4):
                        box((0,.74+.087*j,.70-.017*j),(.331,.044,.047),GUN,ALLOY,.009)
                else:
                    with place((0,.924,.687),pitch(-.166)):
                        stamp(O,.147)
        cyl((0,1.568,0),(0,1.806,0),.742,INK,ALLOY,30)
        for i in range(32):
            with place(O,yaw(i*tau/32)):
                box((0,1.716,.748),(.072,.113,.067),BRASS,ALLOY,0)
        for s in SIDES:
            with place((0,1.665,0),yaw(s*.72)):
                table((0,0,.755),(.49,.294,.203),PAINT,COAT,.05,.01,2)
                for x in (-.11,.11):
                    stud((x,0,.878),.048,NICKEL)
        turn(O, [(1.791,.735),(1.826,.798),(1.885,.798),(1.904,.735)],GOLD,ALLOY,28)


def manifold():
    # The chest joins the wheel, mast foot and roller pockets. Ribbed
    # accumulators sit between a level sight and a copper return line.
    with place((2.8,0,-2.58)):
        table((0,.127,0), (1.705,.254,1.37), GUN,ALLOY,.087,.016,2)
        table((0,.395,0), (1.626,.304,1.302), PAINT,COAT,.091,.02,2)
        for side in SIDES:
            box((0,.292,.661*side),(1.481,.061,.048),BRASS,ALLOY,.009)
        for i in range(4):
            x = -.552+i*.365
            with place((x,.566,0),PIN):
                turn(O,[(-.502,.087),(-.472,.149),(-.444,.162),(.432,.162),
                        (.477,.14),(.518,.072)],PAINT,TRIM,12)
                for h in (-.349,.321):
                    cyl((0,h,0),(0,h+.069,0),.178,BRASS,ALLOY,12)
                cyl((0,.504,0),(0,.59,0),.072,GUN,ALLOY,8)
        for s in SIDES:
            a = (s*.747,.53,-.534)
            b = (s*.747,.53,.534)
            tube([a,(s*.747,.769,-.534),(s*.747,.813,-.472),
                  (s*.747,.813,.472),(s*.747,.769,.534),b],.024,GOLD,ALLOY,8)

    with place((4.65,0,-2.938)):
        table((0,.11,0), (2.126,.22,.954),GUN,ALLOY,.111,.019,2)
        table((0,.52,0), (2.02,.623,.888),PAINT,TRIM,.102,.031,2)
        table((0,.834,0), (2.063,.089,.934),BRASS,ALLOY,.098,.018,2)
        for j in range(9):
            box((-.82+j*.204,.89,0),(.183,.049,.793),OAK,WOOD,.009)
        for j in range(6):
            with place((-.761+j*.299,.473,.465),roll(-.35)):
                box(O,(.092,.357,.037),TAR,PLAIN,0)
                box((.043,0,.019),(.031,.357,.024),GOLD,ALLOY,0)
        # Paired return tubes up to the kingpost bearing housing.
        for s in SIDES:
            x = .83*s
            tube([(x,.25,.451),(x,.25,.49),(x,.948,.49),(x,.992,.449),
                  (x,.992,-.403),(.606*s,1.39,-.771),(.401*s,1.469,-.87)],
                 .041,BRASS,ALLOY,8)
            for z in (-.325,.335):
                box((x,.951,z),(.118,.135,.082),GUN,ALLOY,.009)
        for i in range(3):
            z = -.16+i*.221
            cyl((-1.286,.45,z),(-.95,.45,z),.071,BRASS,ALLOY,9)


def skid():
    with place((2.8,0,-1.15)):
        table((0,.033,0), (1.69,.066,1.419), GUN,ALLOY,.086,.011,2)
        # Rollers make physical contact with both sills at Y=.160.
        for i in range(7):
            z = -.561+i*.187
            cyl((-.68,.108,z),(.68,.108,z),.052,NICKEL,ALLOY,12)
            for s in SIDES:
                cyl((.604*s,.108,z),(.697*s,.108,z),.068,BRASS,ALLOY,8)
        for s in SIDES:
            x = s*.753
            box((x,.128,0),(.176,.222,1.361),PAINT,COAT,.024)
            box((x,.239,0),(.135,.017,1.277),TAR,ENAMEL,.006)
            for i in range(8):
                with place((x,.249,-.544+.155*i),yaw(-.43)):
                    box(O,(.114,.009,.082),SAFETY,ENAMEL,0)
            for z in (-.566,.566):
                cyl((x,.21,z),(x,.461,z),.087,BRASS,ALLOY,10)
                cyl((x,.449,z),(x,.52,z),.068,IVORY,LIGHT,10)
                cyl((x,.514,z),(x,.547,z),.087,GUN,ALLOY,10)
            h = .813 if s == 1 else .594
            tube([(x,.53,-.566),(x,h-.06,-.566),(x,h,-.506),
                  (x,h,.506),(x,h-.06,.566),(x,.53,.566)],.034,GOLD,ALLOY,8)
            box((0,.143,s*.642),(1.347,.177,.079),PAINT,TRIM,.009)
        for x in (-.41,0,.41):
            chevron((x,.146,.689),.207,.042,.026)
