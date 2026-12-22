# SPDX-License-Identifier: GPL-3.0-or-later
"""Four tickets, an aisle, the driver's desk and a heated window sill."""
from foundry import (
    ALLOY, CANVAS, ENAMEL, FLOOR, LIGHT, LIT, O, WOOD, Y, Z, box, cyl, hoop,
    pi, pitch, place, rounded, shade, tube, turn, yaw,
)
from outer.sections import (
    BRASS, BURNISHED, COPPER, CREAM, DARK, EDGE, GLAZE, GUN, HONEY, IRON, LEAD,
    MINT, PETROL, RUBBER, SHELL, SIDES, bolt, face, loft,
)
from west.fittings import star
from west.lounge import cup, lamp
from west.profiles import plate, table

OAK = "935330"
PAD = "407478"
MAT = "723938"


def upholstery():
    # Welted bench with two separate seats on a common pedestal. The hip
    # and label anchors are those used by the berth ticket and passenger AI.
    table((0,.142,-.014),(1.777,.275,.503),OAK,WOOD,.061,.016)
    table((0,.282,-.006),(1.799,.036,.549),BRASS,ALLOY,.071,.009)
    plate((0,.621,-.281),(1.793,1.031,.086),OAK,WOOD,.117,.023)
    plate((0,.607,-.331),(1.662,.918,.019),BRONZE,ALLOY,.089,.008)
    plate((0,.614,-.352),(1.592,.867,.027),PETROL,ENAMEL,.074,.009)
    for s in SIDES:
        x=s*.425
        table((x,.334,0),(.836,.112,.555),PAD,CANVAS,.078,.044,4)
        table((x,.328,0),(.838,.014,.557),BRASS,CANVAS,.078,.006,3)
        with place((x,.713,-.186),pitch(-.094)):
            plate(O,(.824,.802,.146),PETROL,CANVAS,.111,.044)
            for j in range(-2,3):
                plate((j*.152,-.021,.062),(.159,.726,.092),
                      shade(PAD,1.029 if j%2 else .995),CANVAS,.054,.032)
            plate((0,.245,.105),(.548,.213,.106),SHELL,CANVAS,.062,.043)
            plate((0,.265,.153),(.531,.016,.012),COPPER,CANVAS,.006,.003)
        x=s*.855
        for h in (.119,.488):
            cyl((x,h-.091,.166),(x,h+.043,.166),.023,BRASS,ALLOY,8)
        rounded((x,.489,-.014),(.092,.097,.46),OAK,WOOD,.045,.021)
        rounded((x,.536,.006),(.097,.037,.452),BRASS,ALLOY,.046,.013)
        for z in (-.148,.154):
            cyl((x,.237,z),(x,.493,z),.018,BRASS,ALLOY,10)
    for j in range(7):
        plate((j*.185-.555,.149,.244),(.133,.035,.028),GUN,ALLOY,.013,.006)
    plate((0,.099,.246),(1.276,.021,.013),HONEY,LIGHT,.009,.003)


BRONZE = "7d4127"


def suite():
    for s in SIDES:
        with place((.50,0.,.04+s*1.02),yaw(pi if s>0 else 0.)):
            upholstery()
        for x in (.12,1.019):
            turn((x,0,.04),[(.018,.147),(.053,.145),(.078,.073),(.121,.051),
                         (.467,.041),(.519,.063),(.578,.152)],BRASS,ALLOY,12)
        # A bar for resting boots at each seat.
        cyl((-.243,.167,.04+s*.539),(1.256,.167,.04+s*.539),.022,BRASS,ALLOY,10)
        for x in (-.206,1.226):
            cyl((x,.033,.04+s*.539),(x,.172,.04+s*.539),.019,COPPER,ALLOY,10)
    table((.528,.585,.04),(1.304,.071,.701),BRASS,ALLOY,.112,.014)
    table((.528,.621,.04),(1.288,.046,.68),OAK,WOOD,.104,.017)
    table((.519,.644,.04),(.914,.011,.598),BRONZE,CANVAS,.064,.004)
    for s in SIDES:
        with place((.319,.65,.04+.132*s),yaw(.426*s)):
            cup(O,SHELL)
    with place((.706,.659,.029),yaw(-.32)):
        table(O,(.244,.023,.279),PETROL,CANVAS,.013,.007)
        table((0,.013,0),(.187,.007,.219),SHELL,ENAMEL,.011,.002)
        for i in range(5):
            box((-.012,.018,-.053+.022*i),(.116,.002,.009),BRONZE,ENAMEL,0)
    lamp((1.041,.646,.04))


def lining():
    # Underside and floor seal; the softened edges transition into the hull.
    rounded((0,-.043,0),(3.912,.096,6.241),DARK,FLOOR,1.146,.034,8)
    rounded((0,.009,0),(3.731,.014,6.07),"6b3925",WOOD,1.023,.005,8)
    for i in range(-10,11):
        w=3.598-.167*max(0,abs(i)-7)
        rounded((0,.019,i*.271),(w,.011,.268),
                shade(OAK,.80+(i%3)*.07),WOOD,.013,.004,1)
    rounded((-.972,.029,.032),(1.019,.009,4.588),MAT,CANVAS,.265,.004)
    for s in SIDES:
        for dx in (.391,.443):
            box((-.972+dx*s,.034,.032),(.01,.004,4.053),HONEY,CANVAS,0)
        with place((s*1.852,0,0),yaw(-s*pi*.5)):
            for j in range(-5,6 if s>0 else 3):
                face((j*.359,.298,.017),.344,.458,.05,BRONZE,WOOD,.026)
                face((j*.359,.306,.041),.31,.412,.017,OAK,WOOD,.019)
            box((0,.562,.047),(4.06,.062,.149),COPPER,ALLOY,.018)
            cyl((-2.012,.632,.084),(2.012,.632,.084),.017,BRASS,ALLOY,10)
            face((0,1.763,.053),3.993,.06,.061,DARK,ENAMEL,.026)
            face((0,1.733,.079),3.831,.027,.043,CREAM,LIGHT,.012,.005)
    rounded((0,2.126,0),(3.538,.112,5.891),SHELL,ENAMEL,.96,.032,8)
    loft(.82,2.02,[(1.768,.972),(1.909,.925),(2.096,.81)],OAK,WOOD,7)
    for z in (-1.807,0.,1.807):
        rounded((0,2.024,z),(1.606,.092,.392),PETROL,ENAMEL,.172,.022)
        rounded((0,1.975,z),(1.401,.038,.31),BRASS,ALLOY,.147,.014)
        rounded((0,1.954,z),(1.255,.023,.254),CREAM,LIGHT,.114,.008)
        for s in SIDES:
            for x in (.35,.434):
                box((x*s,1.941,z),(.021,.017,.296),COPPER,ALLOY,.006)
    for x in (-.611,1.523):
        tube([(x,1.96,-2.19),(x,1.817,-2.056),(x,1.806,-1.961),
              (x,1.806,1.955),(x,1.817,2.05),(x,1.96,2.19)],.017,BRASS,ALLOY)
        for z in (-1.31,-.458,.406,1.236):
            cyl((x,1.806,z),(x,2.055,z),.017,COPPER,ALLOY,8)
            with place((x,1.675,z),pitch(pi*.5)):
                hoop(O,.076,.011,OAK,WOOD,14,5)
            cyl((x,1.741,z),(x,1.811,z),.016,RUBBER,CANVAS,8)


def pilothouse():
    # The operating console is low enough for the driver to see over the bow.
    for x in (.363,.458):
        cyl((x,.031,-2.183),(x,.407,-2.183),.031,BRASS,ALLOY,10)
    table((.406,.317,-2.02),(.519,.115,.488),PETROL,CANVAS,.109,.046)
    plate((.406,.509,-1.801),(.512,.445,.12),PAD,CANVAS,.088,.039)
    table((.355,.36,-2.628),(1.996,.693,.568),DARK,ENAMEL,.204,.042)
    table((.355,.661,-2.558),(2.137,.065,.571),BRASS,ALLOY,.147,.023)
    table((.355,.702,-2.558),(2.115,.066,.557),OAK,WOOD,.141,.02)
    for x in (-.191,.838):
        with place((x,.816,-2.552),pitch(-.415)):
            plate(O,(.403,.237,.084),BRASS,ALLOY,.064)
            plate((0,0,.047),(.375,.214,.031),DARK,ENAMEL,.054)
            for i in range(4):
                plate((-.025,.059-.039*i,.069),(.23-.045*i,.017,.018),
                      HONEY if not i else MINT,LIT,.006,.003)
        for j in range(-2,3):
            box((x+j*.059,.741,-2.372),(.037,.024,.059),MINT if j==2 else COPPER,ALLOY,.006)
    with place((.397,.789,-2.391),pitch(pi*.5)):
        hoop(O,.156,.017,OAK,WOOD,22)
        cyl((0,0,0),(0,.039,0),.058,BRASS,ALLOY,12)
        cyl((-.15,0,0),(.15,0,0),.014,COPPER,ALLOY,8)
    # Period sign hanging from the forward header. Keep the LED face free
    # for the existing translated "Next" / "Arrived" route label.
    for s in SIDES:
        for z in (-2.517,2.517):
            cyl((s*.785,1.803,z),(s*.785,2.122,z),.017,BRASS,ALLOY,8)
        with place((0,1.672,s*2.51),yaw(pi if s>0 else 0.)):
            face(O,2.175,.349,.143,BRASS,ALLOY,.147,.024)
            face((0,0,.061),2.125,.304,.093,PETROL,ENAMEL,.136)
            face((0,0,.106),2.064,.244,.046,DARK,ENAMEL,.114)
    with place((.573,0,2.578),yaw(pi)):
        table((0,.208,0),(1.379,.378,.432),BRONZE,WOOD,.118)
        table((0,.393,0),(1.409,.051,.462),BRASS,ALLOY,.085)
        for i in range(5):
            cyl((-.615+.305*i,.409,-.131),(-.615+.305*i,.73,-.131),.012,COPPER,ALLOY,8)
        cyl((-.615,.73,-.131),(.606,.73,-.131),.015,BRASS,ALLOY,8)


def bridge():
    table((-.584,-.064,0),(1.504,.12,1.064),DARK,ALLOY,.089)
    for s in SIDES:
        table((-.59,.013,s*.486),(1.497,.038,.064),BRASS,ALLOY,.031,.009)
        for i in range(4):
            table((-.116-i*.321,.036,s*.481),(.241,.014,.032),CREAM,LIGHT,.012,.005)
    for i in range(11):
        z=-.026-i*.119
        table((z,.001,0),(.102,.013,.819),GUN,FLOOR,.024,.003,1)
