# SPDX-License-Identifier: GPL-3.0-or-later
"""Window-side writing seat. Y up, metres from the deck, +Z towards the pilot.

The case rack, footboard, task lamp and reading tray belong to the passenger.
There is no dependence on the editable cabin furniture.
"""
from math import pi, tau

import kit as k

GOLD, BRASS, COPPER = "ffca6a", "d5944d", "b76039"
IVORY, LINEN, AQUA = "fff0c7", "ebd8ad", "8affeb"
NAVY, INK, TEAL, CHERRY = "173745", "24243a", "1b7778", "d54133"
WALNUT, OAK, HIDE = "633231", "bf7240", "923f2f"
SILVER = "c2e1ee"
DYE = k.HULL
SEAT = k.STRIPE
CHECK = k.PENNANT


def pin(p, r=.004, c=GOLD, normal=k.Z):
    k.face(p, normal, r, c, k.ALLOY, 7, .003)


def ring(p, r, t, c=GOLD, count=16, mat=k.ALLOY):
    with k.place(p, k.pitch(pi/2)):
        k.hoop(k.O, r, t, c, mat, count, 5)


def enamel(p, size, color, mat=k.ENAMEL, radius=.009):
    k.rounded(p, size, color, mat, radius, .005, 2)


def task_lamp():
    # Clamped shade on a bent tube. The diffuser sits above the actual
    # shadowless spot in cabin.gd, angled down towards the passenger's hands.
    enamel((.306, .58, .333), (.061, .081, .076), NAVY)
    k.tube([(.306, .593, .333), (.316, .656, .361), (.316, 1.158, .361),
            (.313, 1.207, .367), (.299, 1.236, .382), (.274, 1.255, .405)],
           .010, BRASS, k.ALLOY, 8)
    for h in (.691, .957, 1.112):
        k.cyl((.316, h, .361), (.316, h+.023, .361), .015, NAVY, k.ENAMEL, 9)
        k.hoop((.316, h+.016, .361), .015, .0024, GOLD, k.ALLOY, 9, 4)
    with k.place((.263, 1.226, .399), k.basis((.32, .72, .44))):
        k.turn(k.O, [(-.032,.077), (-.016,.079), (.013,.065), (.032,.042), (.043,.020)],
               "f9f9f9", DYE, 16)
        k.turn(k.O, [(-.043,.050), (-.040,.067), (-.03,.069)], IVORY, k.LIGHT, 14)
        k.hoop((0, -.023, 0), .079, .005, GOLD, k.ALLOY, 16, 6)
        k.cyl((0, .037, 0), (0, .075, 0), .018, COPPER, k.ALLOY, 9)
        k.hoop((0, .016, 0), .064, .003, GOLD, k.ALLOY, 16, 4)
        for j in range(7):
            with k.place(k.O, k.yaw(tau * j / 7)):
                k.beam((0,.019,.06), (0,.032,.043), .004, .003, GOLD, k.ALLOY, 0)


def perch():
    # The narrow folding frame bolts to its own two rubber feet. Rear
    # corners follow the curved sill. Nothing is fastened to a fare seat.
    for s in k.SIDES:
        x = .225*s
        enamel((x, .022, .011), (.081,.044,.41), INK, k.CORD)
        k.tube([(x,.043,-.159),(x,.084,-.15),(x,.256,.046),(x,.29,.034),
                (x,.315,.011)], .024, "e0e8ff", DYE, 8)
        k.tube([(x,.036,.171),(x,.089,.16),(x,.274,-.139),(x,.339,-.151),
                (x,.717,-.186)], .025, "fcfdff", DYE, 8)
        k.cyl((x-.036,.177,.002),(x+.036,.177,.002),.037, BRASS, k.ALLOY, 10)
        k.cyl((x-.039,.177,.002),(x+.039,.177,.002),.021, NAVY, k.ENAMEL, 9)
        # Hinge and stay, spool for the paper roll.
        k.tube([(x,.32,-.015),(.298*s,.347,.082),(.302*s,.43,.139),
                (.302*s,.55,.295)], .015, BRASS, k.ALLOY, 7)
        k.beam((x,.32,.019),(.302*s,.557,.396),.026,.021,NAVY,k.ENAMEL,.005)
        pin((.298*s,.375,.111),.019)
        k.beam((.205*s,.162,.031),(.204*s,.153,.287),.04,.035,BRASS,k.ALLOY,.005)
    # The seated Chubrik's shoe soles land at 184 mm on both hulls.
    enamel((0,.164,.216),(.438,.033,.289),NAVY)
    for j in range(7):
        k.box((0,.181,.094+.04*j),(.403,.006,.026),OAK,k.WOOD,.0025)
    k.cyl((-.226,.136,.344),(.226,.136,.344),.013,GOLD,k.ALLOY,9)
    enamel((0,.314,-.098),(.554,.048,.26),WALNUT,k.WOOD,.044)
    enamel((0,.323,-.098),(.565,.013,.263),BRASS,k.ALLOY,.039)
    enamel((0,.363,-.082),(.539,.065,.256),"ffffff",SEAT,.046)
    # Tilted quilted backrest. A short back leaves the brim and curls free.
    with k.place((0,.527,-.188),k.pitch(-.122)):
        with k.place(k.O,k.pitch(pi/2)):
            enamel((0,-.018,0),(.525,.041,.326),WALNUT,k.WOOD,.053)
            enamel((0,.004,0),(.50,.014,.308),BRASS,k.ALLOY,.047)
            for i in range(5):
                enamel(((i-2)*.092,.018,0),(.099,.043,.281),"f2eeee",SEAT,.027)
    # Luggage shelf below the work surface. The existing parcel rests on
    # this bed. The cut-away corner leaves the pilot's stock plant clear.
    for x in (.02,.307):
        k.beam((x,.216,.393),(x,.542,.393),.019,.02,BRASS,k.ALLOY,.004)
        k.beam((x,.218,.397),(x,.211,.596),.023,.026,NAVY,k.ENAMEL,.004)
        k.beam((x,.245,.569),(x,.391,.394),.015,.017,BRASS,k.ALLOY,.004)
    enamel((.165,.234,.511),(.391,.029,.228),WALNUT,k.WOOD,.019)
    enamel((.165,.251,.511),(.377,.01,.213),"cba27c",k.CANVAS,.013)
    for x in (.042,.29):
        pin((x,.233,.624),.008)
    # Copper edges, leather blotter, map pockets and clasp.
    enamel((0,.552,.340),(.664,.041,.261),WALNUT,k.WOOD,.033)
    enamel((0,.571,.340),(.666,.014,.262),BRASS,k.ALLOY,.031)
    enamel((0,.580,.340),(.654,.011,.250),OAK,k.WOOD,.028)
    enamel((0,.584,.340),(.598,.008,.233),TEAL,k.CANVAS,.021)
    for x in (-.255, .255):
        k.box((x,.553,.472),(.063,.056,.017),HIDE,k.CANVAS,.005)
        pin((x,.554,.48),.013)
        pin((x,.554,.483),.006,INK)
    k.box((-.187,.452,.405),(.199,.154,.025),HIDE,k.CANVAS,.011)
    k.box((-.187,.463,.424),(.184,.137,.024),IVORY,k.CANVAS,.006)
    k.box((-.187,.429,.442),(.21,.10,.041),"fafafa",DYE,.009)
    for s in k.SIDES:
        k.beam((-.187+.101*s,.475,.464),(-.187,.409,.464),.006,.004,GOLD,k.ALLOY,0)
    pin((-.187,.411,.464),.014)
    task_lamp()
