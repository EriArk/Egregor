# SPDX-License-Identifier: GPL-3.0-or-later
"""A captive, reversible works car on the other side of the pressure glass."""
from fittings import *


def district():
    # A complete diorama behind the glazing. The high and low returns cap
    # even a steep chase-camera view into the well beneath the guideway.
    m = meshes[LIT]
    for i, (y, ink) in enumerate(((-3,'112542'),(2,'ffb975'),(5,'ed9491'),
                                  (9,'40569c'),(14,'142c65'),(20,'0c123d'))):
        row = [m.vertex((s*23,y,-24.5),Z,ink,s,y) for s in SIDES]
        if i:
            m.connect(last,row)
        last = row
    for y in (-2.69,14.97):
        box((0,y,-16),(44,.44,18),TILE,ENAMEL,0)
    for side in SIDES:
        box((side*21.56,6,-16),(.6,18.,18.37),NAVY,ENAMEL,0)
        # Deep cheeks obscure both reversal points at all viewing angles.
        box((side*15.18,4.81,-8.05),(16.696,14.21,1.232),TILE,ENAMEL,0)
        with place((side*10.12,0,-11.85),yaw(-side*pi/2)):
            for u in SIDES:
                box((u*2.427,4.679,0),(1.72,14.6,1.76),BLACK,ENAMEL)
                box((u*1.734,1.419,1.013),(.113,2.443,.147),AQUA,LIT)
            box((0,7.732,0),(5.69,9.064,1.766),TILE,ENAMEL)
            box((0,-1.267,0),(5.69,2.053,1.766),TILE,ENAMEL)
    # The far skyline has more compact windows and a reduced contrast range.
    for k in range(-7,8):
        h = rr(4.46,10.1)
        x = 2.744*k
        tall = choose(('2e4774','39648b','4e5986','64577b'))
        box((x,h*.5-2.6,-21.717),(2.68,h,3.),tall,LIT,.09)
        for j in range(3):
            box((x+rr(-.633,.633),h-2.399,-21.492),(.373,rr(.6,2.),.632),tall,LIT,0)
        for j in range(3):
            box((x,h-3.288-j*.549,-20.205),(1.786,.219,.051),
                choose((ICE,'7398bd','ffc790')),LIT,0)
    for i in range(-4,5):
        x = i*4.258
        # The inhabited far bank around a central open slit of sky.
        h = (4.489 if i%3 else 6.222)+rr(-.43,.68)
        z = -16.833-rr(0,.69)
        box((x,.74,z),(3.875,6.54,2.462),NAVY,ENAMEL,.16)
        for s in SIDES:
            slab((x+s*1.735,h*.5-1,z+.971),(.507,h+3.,1.269),PEWTER,ALLOY,.192)
            box((x+s*1.735,h*.5-1,z+1.608),(.047,h+2.3,.036),ICE,LIT,0)
        for j in range(3):
            y = -.896+1.624*j
            slab((x,y,z+1.216),(3.638,1.451,.294),PEWTER,ENAMEL,.213)
            for k in range(6):
                glow = choose((MILK,ICE,'e69561','88dcde','5a7099','16203d'))
                box((x-1.147+.459*k,y+.109,z+1.388),(.381,.638,.069),glow,LIT,0)
            box((x,y-.453,z+1.467),(3.313,.147,.401),COPPER,ALLOY)
        slab((x,h-.36,z),(3.797,.718,2.583),TILE,ALLOY,.256)
        # A varied row of rooftop signal aerials above each transfer tower.
        mast = h+rr(.43,2.3)
        cyl((x,h-.24,z),(x,mast,z),.074,BRONZE,ALLOY,7)
        cuff((x,mast,z),.135,.269,MILK,LIGHT,8)
        for j in range(2):
            box((x,h+.166*j,z),(.973,.056,.17),BRASS,ALLOY,0)
    # One rail in the foreground with cantilever uprights, bus-bars, sleepers
    # and service lamps. An overhead transfer bridge creates a second horizon.
    truss((-17,4.966,-14.87),(17,4.966,-14.87),.684,.106,27,BLACK)
    for i in range(-10,11):
        x = i*1.96
        box((x,4.698,-14.629),(1.653,.051,.181),HONEY,LIT,0)
        box((x,.116,-11.851),(.184,.124,1.646),BRONZE,ALLOY)
        for s in SIDES:
            box((x+s*.264,.241,-11.116),(.17,.084,.074),ICE,LIT,0)
        if i%2:
            box((x,-1.256,-11.884),(.559,2.77,.722),TILE,ENAMEL,.055)
            for s in SIDES:
                beam((x,-1.06,-11.884),(x+s*.891,-.13,-11.884),.183,.206,COPPER,ALLOY)
    for s in SIDES:
        box((0,.194,-11.85+s*.533),(42,.123,.131),SILVER,ALLOY)
    box((0,-.099,-11.85),(42,.396,1.362),NAVY,ENAMEL,.044)
    box((0,-.072,-11.152),(42,.053,.12),AQUA,LIT,0)
    for x in (-6.853,-3.41,3.41,6.853):
        box((x,4.658,-9.138),(.484,15.,.574),STEEL,ALLOY)
        for h in (4.651,1.975,-.218):
            box((x,h,-9.122),(.709,.184,.724),BRASS,ALLOY)
        box((x,.863,-8.823),(.132,1.796,.166),AQUA,LIGHT)
        beam((x,3.539,-9.138),(x,5.219,-7.345),.283,.333,COPPER,ALLOY)
    # Service grating and paired circulation pipes at the bottom of the pit.
    for i in range(4):
        z = -8.57-i*.61
        cyl((-11,-1.629,z),(11,-1.629,z),.25,BRASS if i%2 else SILVER,ALLOY,10)
    for x in range(-9,10):
        box((x,-1.295,-9.472),(.189,.103,2.875),TILE,ENAMEL,0)


def car():
    # Rail heads are at y=.255. Flanged wheels, two bogies and the brass
    # outer casing sit over them, all in the same reversible carriage frame.
    for s in SIDES:
        for t in SIDES:
            x = s*2.547+t*.382
            with place((x,.48,0),pitch(pi/2)):
                turn(O,[(-.62,.221),(-.559,.225),(-.474,.222),(-.462,.262),(-.411,.262),
                        (-.4,.112),(.4,.112),(.411,.262),(.462,.262),(.474,.222),(.62,.221)],
                     PEWTER,ALLOY,12)
            disc((x,.481,.643),.137,BRASS,ALLOY,.058,14)
        slab((s*2.547,.561,0),(1.374,.259,1.003),INK,ENAMEL,.097)
    top((0,.774,0),(7.641,.455,1.621),WHITE,COAT,.684,.089)
    top((0,.986,0),(7.756,.123,1.667),EDGE,ALLOY,.704)
    top((0,1.458,0),(7.563,.817,1.532),BLACK,ENAMEL,.69,.019)
    top((0,1.921,0),(7.734,.279,1.661),PEARL,ENAMEL,.692,.109)
    top((0,2.064,0),(5.937,.205,1.294),WHITE,COAT,.406,.046)
    box((0,1.811,.79),(6.281,.046,.051),MILK,LIGHT)
    for s in SIDES:
        with place((s*3.42,1.402,.55),yaw(.757*s)):
            plate(O,(.659,.625,.075),OCEAN,ENAMEL,.164,.014,3)
            strip((0,0,.043),.641,.603,.154,.036,BRASS)
            lens((0,-.585,.093),.117,MILK)
        for j in range(3):
            x = s*(.884+.798*j)
            slab((x,1.415,.776),(.738,.633,.051),MILK,LIT,.072)
            # Passengers glimpsed through amber windows, below a luggage rail.
            for u in SIDES:
                seat = j*2 + (u>0)
                if seat == (1 if s<0 else 4):
                    # One holdall per compartment on an unoccupied bench.
                    slab((x+.157*u,1.163,.822),(.24,.149,.04),BRONZE,ENAMEL,.024)
                    slab((x+.157*u,1.252,.816),(.119,.046,.027),NAVY,ALLOY,.012)
                    continue
                at = (x+.154*u,rr(1.273,1.388),.812)
                ink = NAVY if seat%3 else WINE
                ell(at,(.094,.114,.035),TILE,ENAMEL,8,5)
                ell((at[0],at[1]-.188,.814),(.131,.146,.034),ink,ENAMEL,7,4)
                if (seat+s)%3==0:
                    cuff(add(at,(0,.079,0)),.133,.023,ink,ENAMEL,9)
                    cuff(add(at,(0,.114,0)),.094,.057,ink,ENAMEL,9)
                elif (seat+s)%3==2:
                    ell(add(at,(.069*u,.086,0)),(.061,.064,.033),TILE,ENAMEL,7,4)
            box((x,1.612,.822),(.721,.025,.028),BRASS,ALLOY,0)
        slab((s*.211,1.263,.81),(.397,1.07,.103),WHITE,COAT,.044)
        slab((s*.211,1.414,.87),(.292,.536,.032),HONEY,LIT,.044)
        box((s*1.746,.812,.813),(2.476,.051,.027),AQUA,LIGHT,0)
        for x in (1.4,1.692,1.984):
            box((s*x,2.175,0),(.184,.119,.797),PEWTER,ALLOY)
    box((0,1.073,.819),(5.91,.122,.072),NAVY,ENAMEL)
    box((0,.644,.826),(2.286,.092,.095),BRASS,ALLOY)
