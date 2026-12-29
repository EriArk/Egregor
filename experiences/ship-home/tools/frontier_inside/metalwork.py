# SPDX-License-Identifier: GPL-3.0-or-later
"""Foundry drop hammer, merchant parts and the cold-store compressor."""
from joinery_mill import *
from craft import LEFT, RIGHT, display, shelves
from west import workshop
from hall.dispatch import packet
from exchange import balance


def wheel(radius, teeth, body, spokes=6):
    """Machined hub and visible keyway. The axle points into the bay."""
    with place(B=pitch(pi*.5)):
        band(radius*.789,0,.202*radius,.212*radius,body,ALLOY,max(20,teeth*2))
        hoop((0,.107*radius,0),radius*.81,.017*radius,GOLD,ALLOY,32,5)
    disc((0,0,.149*radius),radius*.247,BRASS,ALLOY,.288*radius,14)
    disc((0,0,.17*radius),radius*.138,body,ALLOY,.077*radius,10)
    for i in range(teeth):
        with place(B=roll(i*tau/teeth)):
            board((0,radius*.9,0),(radius*2.65/teeth,.207*radius,.18*radius),body,ALLOY,.012)
    for i in range(spokes):
        with place(B=roll(i*tau/spokes)):
            board((0,radius*.447,0),(radius*.118,radius*.572,.113*radius),body,ALLOY,.01)
            rivet((0,radius*.784,radius*.114),.034*radius,GOLD)
    board((0,.293*radius,.111*radius),(.076*radius,.339*radius,.058*radius),HONEY,LIT,.006)


def ingots(n):
    for j in range(n):
        for i in range(n-j):
            x=(i-(n-j-1)*.5)*.18
            board((x,.056+.116*j,0),(.173,.112,.327),
                  'a4c6d1' if j%2 else COPPER,ALLOY,.026)
            board((x,.056+.116*j,.163),(.062,.023,.006),GOLD,ALLOY)


def mine():
    with place(LEFT):
        # Firebox on the floor, iron throat, cap and a pair of smoky flues.
        board((0,.463,-.067),(1.938,.929,1.418),'602f34',POT,.069)
        for row in range(5):
            for i in range(9):
                if i in range(2,7) and row in range(1,4):
                    continue
                board(((i-4)*.211,.1+.18*row,.655),(.203,.167,.224),
                      choose(['75352e','b35032','9e4726']),POT,.017)
        rim((0,.467,.813),.94,.419,(.186,.186,.04,.04),.103,.197,IRON,ALLOY,.02,4)
        slab((0,.462,.684),(1.015,.444,.047),'f24714',LIGHT,(.21,.21,.036,.036))
        for j in range(8):
            ell(((j-3.5)*.109,.323,.731),(.116,.074,.094),HONEY if j%2 else CORAL,LIGHT,7,4)
            board(((j-3.5)*.118,.449,.775),(.026,.469,.042),DARK,ALLOY,.009)
        for i,(x,r) in enumerate(((-.397,.213),(.424,.144))):
            turn((x,.873,-.378),[(0,.42),(.124,.424),(.419,r),(.482,r),(1.862,r)],
                 INK if i else COPPER,ALLOY,16)
            for y in (1.391,1.883,2.371):
                cuff((x,y,-.378),r+.033,.072,BRASS,ALLOY)
        board((0,.943,-.031),(2.038,.086,1.527),IRON,ALLOY,.018)
        for x in (-.609,-.19,.226,.645):
            with place((x,.976,.287)):
                ingots(2)
        dial((-.399,1.745,-.161),.188,.61)
        pipe([(.704,.113,.828),(.834,.113,.83),(.918,.194,.83),(.918,1.157,.83),
              (.911,1.224,.739),(.911,1.224,-.244),(.862,1.224,-.363),(.579,1.224,-.363)],.051)
    with place(RIGHT):
        # Hammer slides between the brass guides. The heated bar rests on
        # the anvil without the hammer or handle crossing the customer path.
        for s in SIDES:
            board((s*.684,.904,-.118),(.24,1.856,.397),INK,ALLOY,.031)
            cyl((s*.521,.171,.128),(s*.521,1.829,.128),.053,GOLD,ALLOY,12)
            board((s*.679,.125,-.049),(.481,.252,.736),COPPER,ALLOY,.042)
        slab((0,1.785,-.046),(1.861,.373,.508),RED,ENAMEL,.119,.036)
        for s in SIDES:
            studs((s*.591,1.781,.209),.32,.172,.036)
        dial((0,1.79,.281),.142)
        turn((0,.002,.153),[(0,.409),(.176,.398),(.274,.207),(.441,.237),(.56,.418)],
             IRON,ALLOY,10,sc=(1.,.761))
        board((0,.609,.134),(1.012,.113,.528),'748590',ALLOY,.031)
        board((0,.702,.132),(.783,.08,.228),'ff7424',LIGHT,.014)
        board((0,.701,.252),(.643,.044,.008),HONEY,LIGHT)
        for j in range(2):
            with place(((j-.5)*.741,0,.69)):
                ingots(3)
        workshop.oil_can((.904,0,.451),.276)
    return add(RIGHT,(0,.745,.128))


def hammer():
    board((0,.148,0),(.59,.296,.417),'96a5b3',ALLOY,.026)
    for s in SIDES:
        cuff((s*.521,.201,0),.101,.22,COPPER,ALLOY,10)
        board((s*.349,.197,0),(.351,.144,.122),BRASS,ALLOY,.018)
    cuff((0,.636,0),.133,.736,IRON,ALLOY)
    cuff((0,.367,0),.187,.072,GOLD,ALLOY)


def billet():
    for i in range(2):
        board(((i-.5)*.147,.039,0),(.131,.077,.162),COPPER if i==0 else 'bdcfe2',ALLOY,.018)
        village.diamond(((i-.5)*.147,.038,.078),.03,GOLD)


def exchange():
    with place(LEFT):
        # A large bored gear on a spindle. Radial slots read from the door.
        board((0,.108,.026),(1.93,.217,1.107),TEAL,ENAMEL,.038)
        for s in SIDES:
            beam((s*.79,.166,-.124),(0,1.128,-.146),.204,.221,COPPER,ALLOY)
            board((s*.76,.473,-.325),(.186,.722,.293),INK,ALLOY,.019)
            stud = (s*.76,.851,-.318)
            cyl(stud,add(stud,(0,0,.353)),.128,GOLD,ALLOY,10)
        cyl((0,1.098,-.637),(0,1.098,.529),.112,IRON,ALLOY)
        with place((0,1.098,-.459),pitch(pi/2)):
            band(.934,0,.123,.149,TEAL,ENAMEL,32)
            hoop((0,.086,0),.924,.026,MINT,LIT,36,6)
        for s in SIDES:
            with place((s*.719,.222,.358),yaw(s*.259)):
                packet(O,.419,.277,.331,OCHRE)
        display("exchange",(0,.216,.687),.783)
    with place(RIGHT):
        shelves([.164,.684,1.183,1.693],TEAK)
        for j in range(4):
            for i in range(3):
                x=(i-1)*.558
                y=(.164,.684,1.183,1.693)[j]
                packet((x,y,-.542),.515,rr(.257,.373),.371,choose([TEAL,RED,CREAM,OCHRE]))
        with place((-.363,0,.318),village.uniform(1.574)):
            balance()
        with place((.699,0,.319),yaw(-.372)):
            packet(O,.476,.317,.412,'dfa346',True)
            packet((0,.326,0),.343,.218,.28,TEAL)
    return add(LEFT,(0,1.098,.154))


def part():
    with place((0,.019,0),pitch(-pi/2)):
        wheel(.108,10,BRASS,5)


def coolant():
    with place(LEFT):
        for s in SIDES:
            x=s*.436
            turn((x,.001,-.103),[(0,.279),(.071,.351),(.313,.351),(.398,.282),
                                   (1.594,.282),(1.661,.328),(1.881,.296),(1.996,.117)],
                 TEAL,ENAMEL,18)
            cuff((x,.974,-.103),.294,1.172,'48addc',LIT,18)
            for y in (.161,.417,1.566,1.811):
                cuff((x,y,-.103),.361,.074,BRASS,ALLOY,18)
            for j in (-1,1):
                cyl((x+.26*j,.391,.077),(x+.26*j,1.572,.077),.028,IRON,ALLOY,7)
            for i in range(11):
                board((x,.541+i*.085,.196),(.156 if i%3==0 else .079,.019,.017),CREAM,ENAMEL)
            dial((x,1.816,.236),.162,s*.69)
            pipe([(x,1.987,-.103),(x,2.124,-.103),(x*.771,2.202,-.103),
                  (0,2.202,-.103)],.061)
            pipe([(x,.211,.234),(x,.211,.453),(x*.78,.211,.526),(0,.211,.526)],.067)
        display('coolant',(0,0,.764),.909)
    with place(RIGHT):
        shelves([.114,.711],DARK)
        for y in (.114,.711):
            display('coolant',(0,y,-.478),1.13)
        slab((0,.773,.155),(1.932,1.53,.516),INDIGO,ENAMEL,.22,.042)
        disc((0,.779,.471),.658,COPPER,ALLOY,.179,32)
        disc((0,.779,.494),.594,INK,ENAMEL,.078,32)
        crescent((0,.779,.501),.589,.026,AQUA,LIT)
        for s in SIDES:
            dial((s*.738,1.224,.496),.137,.51*s)
            for i in range(6):
                slab((s*.739,.211+.096*i,.427),(.271,.054,.046),IRON,ALLOY,.022)
        pipe([(-.676,1.531,.127),(-.676,1.784,.127),(-.569,1.899,.127),
              (.569,1.899,.127),(.676,1.784,.127),(.676,1.531,.127)],.078)
    return add(RIGHT,(0,.779,.498))


def condenser():
    with place((0,0,-.192),pitch(pi*.5)), place(B=village.uniform(3.568)):
        workshop.compressor()
    disc((0,0,.318),.123,GOLD,ALLOY,.339,12)
    windrose((0,0,.326),.097)


def capsule():
    for s in SIDES:
        x=s*.069
        cuff((x,.082,0),.054,.167,AQUA,LIT,10)
        for y in (.022,.153):
            cuff((x,y,0),.062,.041,BRASS,ALLOY,10)


RECIPES = {
    "mine": (mine, hammer, billet),
    "exchange": (exchange, lambda: wheel(.863,20,BRASS), part),
    "coolant": (coolant, condenser, capsule),
}
