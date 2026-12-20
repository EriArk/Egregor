# SPDX-License-Identifier: GPL-3.0-or-later
"""The working mess counter, using the physical origins of galley_counter.gd."""
from math import cos, pi, sin, tau

from foundry import (ALLOY, ENAMEL, LIGHT, O, POT, WOOD, X, Y, Z, add, box, cyl,
                     ell, hoop, pitch, place, roll, shade, tube, turn, yaw)
from hall.metalwork import plaque
from .fittings import BRASS, COPPER, HONEY, IVORY, NAVY, TEAL, foliage, planter, rivet, star
from .profiles import plate, table
from .lounge import WALNUT, cup, lamp, seat


def hob(p):
    """Exact .189 m collar. The cooking mesh sits at y=1.004 when a pan is in use."""
    with place(p):
        turn(O, [(0,.174),(.009,.185),(.035,.185),(.05,.169)], BRASS, ALLOY, 24)
        turn(O, [(.047,.167),(.107,.167),(.126,.159)], TEAL, ENAMEL, 24)
        turn(O, [(.121,.16),(.132,.18),(.148,.18),(.155,.172)], COPPER, ALLOY, 24)
        turn(O, [(.151,.169),(.171,.175),(.189,.166)], NAVY, ALLOY, 24)
        for i in range(12):
            with place(O,yaw(tau*i/12)):
                box((.166,.084,0), (.012,.046,.034), NAVY, ALLOY, .004)
        for r in (.061,.093,.126,.155):
            hoop((0,.189,0), r,.0017, BRASS, ALLOY, 24, 4)


def kettle(p):
    with place(p):
        turn(O, [(0,.107),(.013,.122),(.069,.139),(.116,.133),
                 (.183,.099),(.194,.072)], IVORY, POT, 24)
        turn(O, [(.192,.089),(.205,.089),(.226,.036),(.228,.011)], COPPER, ALLOY, 20)
        ell((0,.246,0), (.021,.019,.021), WALNUT, WOOD)
        tube([(x,y,0) for x,y in ((.099,.059),(.147,.081),(.181,.122),(.198,.169),(.221,.189))],
             [.041,.033,.026,.022,.027], IVORY, POT, 10)
        tube([(x,y,0) for x,y in ((-.117,.064),(-.168,.037),(-.206,.065),(-.21,.118),
                                   (-.173,.159),(-.105,.166))], .015, WALNUT, WOOD, 8)
        for y,r in ((.037,.134),(.048,.137)):
            hoop((0,y,0), r,.004, TEAL, ENAMEL, 22, 4)


def cabinet():
    with place((-13.25,0,27.49), yaw(pi)):
        table((0,.367,0), (3.193,.717,.837), TEAL, ENAMEL, .074, .024)
        table((0,.064,0), (3.207,.116,.876), NAVY, ALLOY, .076)
        table((0,.122,0), (3.223,.021,.869), BRASS, ALLOY, .065)
        for j in range(5):
            x = (j-2)*.597
            plate((x,.397,.416), (.559,.489,.041), COPPER, ALLOY, .067, .009)
            plate((x,.397,.436), (.521,.451,.033), WALNUT, WOOD, .051, .007)
            for k in range(7):
                box((x+(k-3)*.064,.352,.453), (.019,.263,.016), '64351e', WOOD, .005)
            for s in (-1,1):
                box((x+s*.097,.542,.473), (.018,.027,.064), COPPER, ALLOY, .005)
            cyl((x-.122,.542,.505), (x+.122,.542,.505), .014, BRASS, ALLOY, 8)
            cyl((x,.693,.414), (x,.693,.474), .04, BRASS)
            box((x,.709,.477), (.012,.019,.009), NAVY, ENAMEL, .002)
        table((0,.746,0), (3.256,.047,.899), BRASS, ALLOY, .072)
        table((0,.786,0), (3.28,.058,.91), WALNUT, WOOD, .073, .012)
        plate((0,1.099,-.661), (3.623,.697,.17), TEAL, ENAMEL, .082, .017)
        for i in range(11):
            for j in range(2):
                plate(((i-5)*.315,.96+j*.229,-.572), (.309,.219,.032),
                      shade(IVORY,(1,.983,1.02)[(i+j)%3]), POT, .018,.006,2)
        table((0,1.226,-.52), (3.646,.061,.384), BRASS, ALLOY)
        table((0,1.273,-.52), (3.657,.051,.395), WALNUT, WOOD)
        for i in range(10):
            h = (.188,.121,.148,.212)[i%4]
            x = (i-4.5)*.305
            c = (IVORY, '669e99', 'd57b48', '94a367')[i%4]
            with place((x,1.299,-.504)):
                turn(O, [(0,.068),(.014,.081),(h-.022,.082),(h,.065)], c, POT, 12)
                turn(O, [(h,.078),(h+.016,.077),(h+.027,.06)], COPPER, ALLOY, 12)
                rivet((0,h+.027,0), .019, BRASS, Y)
                plate((0,h*.47,.081), (.079,.045,.005), IVORY, ENAMEL, .012, .002, 2)
        # Keep the visible work surface under the recipe camera clear.
        hob((.87,.815,0))
        hob((.40,.815,0))
        kettle((.87,1.003,0))
        table((-1.119,.892,0), (.503,.154,.423), TEAL, ENAMEL, .051)
        table((-1.119,.981,0), (.527,.044,.438), BRASS, ALLOY, .06)
        for j in range(4):
            turn((-1.119,1.007+.021*j,0), [(0,.13),(.018,.174),(.029,.172),(.022,.131)],
                 IVORY, POT, 20)
        cup((-1.306,.815,.279))
        cup((-1.065,.815,.285), '9fc1b7')


def hood():
    with place((-13.25,0,28.132), yaw(pi)):
        plate((0,2.13,0), (3.333,.724,.388), TEAL, ENAMEL, .122, .022)
        table((0,1.827,.181), (3.594,.087,.687), BRASS, ALLOY, .142)
        table((0,1.782,.207), (3.526,.041,.656), NAVY, ENAMEL, .121)
        table((0,1.752,.379), (3.185,.031,.105), HONEY, LIGHT, .05)
        for s in (-1,1):
            plate((s*1.17,2.105,.193), (.686,.339,.045), NAVY, ALLOY, .066, .011)
            for j in range(4):
                box((s*1.17,2.012+j*.069,.218), (.594,.034,.033), '537c74', ALLOY, .009)
        plaque((0,2.093,.256), 1.354,.332)
        for j in (0,1):
            with place((1.219+j*.246,1.616,.227)):
                hoop((0,0,0),.04,.006,BRASS,ALLOY,12,5)
                cyl((0,.161,0), (0,.002,0), .009, BRASS)
                with place(O,pitch(pi*.5)):
                    turn(O, [(-.064,.096),(-.033,.113),(.01,.103)], COPPER, ALLOY)
                    turn(O, [(.007,.089),(.011,.089)], NAVY, ALLOY)
        turn((-1.519,1.299,.138), [(0,.078),(.137,.099),(.153,.101)], IVORY, POT)
        foliage((-1.519,1.443,.187), .211,.113,517)


def breakfast(z, stacked=False):
    with place((-15.,0,z)):
        for s in (-1,1):
            with place((0,0,s*.576), yaw(pi if s>0 else 0)):
                seat(1.018, '3a7269', False)
        turn(O, [(0,.179),(.024,.193),(.044,.137),(.061,.054),
                 (.429,.054),(.456,.14),(.471,.157)], BRASS, ALLOY, 16)
        table((0,.496,0), (1.073,.055,.586), COPPER, ALLOY, .09, .01)
        table((0,.5315,0), (1.11,.034,.607), WALNUT, WOOD, .093)
        lamp((-.291,.5485,0))
        if stacked:
            for j in range(3):
                turn((.112,.549+.024*j,0), [(0,.117),(.019,.159),(.03,.162),
                                             (.032,.155),(.019,.121)], IVORY, POT, 18)
            cup((.366,.549,.104))
        else:
            table((.13,.556,0), (.396,.016,.26), TEAL, ENAMEL)
            for j in range(3):
                with place((.13,.607,(j-1)*.069),yaw(j*.049)):
                    ell(O, (.133,.048,.039), 'cb7938', POT, 8,5)
                    for s in (-1,1):
                        with place((s*.047,.046,0), yaw(.54)):
                            ell(O,(.012,.003,.026), 'edba70', POT,7,3)


def kitchen():
    # Join the curved waist rails to the kitchen hood. Steel straps protect
    # the junctions between the curved ends and the flat splashback.
    for x in (-14.88,-11.23):
        box((x,1.257,28.201),(.064,2.499,.056),TEAL,ENAMEL,.012)
        for y in (.209,2.219):
            box((x,y,28.184),(.097,.122,.057),BRASS,ALLOY,.012)
            rivet((x,y,28.149),.019,COPPER,(0,0,-1))
    box((-13.055,2.213,28.205),(3.655,.079,.051),BRASS,ALLOY,.01)
    for z in (23.748,25.617,27.056):
        box((-13.055,2.491,z),(5.284,.047,.023),'b08a63',ALLOY,.006)
    for x in (-13.959,-12.087):
        box((x,2.494,25.31),(.021,.044,5.816),'b08a63',ALLOY,.005)
    cabinet()
    hood()
    breakfast(24.15)
    breakfast(25.84, True)
    planter((-10.871,0,24.401), 308, True)
    with place((-10.972,0,26.348),yaw(-pi*.5)):
        seat(1.395, '3a7269')
