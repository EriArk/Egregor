# SPDX-License-Identifier: GPL-3.0-or-later
"""The residential district bakes its provisions here."""
from joinery_mill import *
from craft import LEFT, RIGHT, display, shelves, grain_bin


def loaf(p, long=False):
    with place(p):
        ell((0,.074,0),(.244 if long else .132,.089,.109),'e69036',POT,12,7,.47)
        for i in (-1,0,1):
            with place((i*(.102 if long else .051),.162-.018*abs(i),0),yaw(-.35)):
                ell(O,(.017,.009,.061),'ffe09b',PLAIN,7,4)


def buns(p):
    with place(p):
        grain_bin(O,1.54,.424,.174)
        for i in range(6):
            with place(((i-2.5)*.234,.221,0),roll(.13*(i%2))):
                ell(O,(.108,.141,.115),'dc7228',POT,10,6,.49)
                for a in (-.062,0,.062):
                    ell((0,a,.101-abs(a)*.201),(.062,.012,.023),'ffcb72',PLAIN,7,4)


def hearth():
    # A real vaulted opening. The peel swings under a ring of brick voussoirs.
    board((0,.149,.003),(1.957,.303,1.3),'8e4530',POT,.06)
    for s in SIDES:
        board((s*.831,.644,-.09),(.332,.806,1.134),'a5482d',POT,.03)
        for j in range(4):
            board((s*.817,.403+j*.178,.486),(.287,.162,.213),
                  choose(['ce633a','d67845','bd4c30']),POT,.013)
    for j in range(15):
        a=(j+.5)*pi/15-pi/2
        with place((0,1.022,-.067),roll(a)):
            board((0,.835,-.026),(.184,.329,1.131),'ae4532',POT,.012)
            board((0,.825,.553),(.151,.32,.236),choose(['e18c49','c3542a','d76d33']),POT,.013)
    with place((0,1.015,.638),pitch(pi*.5)):
        tube([(cos(i*pi/24)*.659,0,-sin(i*pi/24)*.659) for i in range(25)],.033,GOLD,ALLOY,6)
    disc((0,.988,-.602),.807,'633126',POT,.067,24)
    board((0,.717,-.634),(1.573,.969,.089),'381b21',POT)
    # Glowing embers, short flames, copper hood and chimney to the rafters.
    for i in range(11):
        h=rr(.28,.711)
        x=(i-5)*.113
        ell((x,.401,-.469),(.137,.107,.137),'f5391c',LIGHT,8,4)
        for d,c in [(0,'ff5713'),(.069,'ffd440')]:
            with place((x,.445,-.456+d),roll(.121*cos(i))):
                u=h*(.69 if d else 1.)
                tube([O,(-.017,u*.29,0),(.029,u*.57,.019),(.04,u*.79,0),(-.009,u,0)],
                     [.076,.087,.054,.021,.003],c,LIGHT,6)
    for s in SIDES:
        board((s*.516,.254,.761),(.108,.204,.439),INK,ALLOY,.018)
    board((0,.31,.281),(2.022,.109,1.394),INK,ENAMEL,.033)
    board((0,.298,.979),(1.953,.04,.041),GOLD,ALLOY,.007)
    for k in range(6):
        board(((k-2.5)*.318,.158,.668),(.274,.139,.026),TEAK,WOOD,.013)
    turn((0,1.693,-.266),[(0,.551),(.326,.338),(.381,.171),(.414,.164),(1.086,.164)],COPPER,ALLOY)
    for y,r in ((2.097,.213),(2.481,.183)):
        cuff((0,y,-.266),r,.07,GOLD,ALLOY)
    for s in SIDES:
        for j in range(4):
            board((s*.835,.102+j*.106,.797),(.028,.039,.372),INK,ALLOY,.005)


def homes():
    with place(LEFT):
        hearth()
        with place((1.011,0,.329),roll(-.12)):
            cyl(O,(0,1.931,0),.033,TEAK,WOOD,8)
            slab((0,.283,.037),(.373,.513,.068),OCHRE,WOOD,.114)
    with place(RIGHT):
        shelves([.236,.837,1.454],TEAK)
        for level in (.236,.837,1.454):
            buns((0,level,-.537))
        with place((-.602,0,.404),yaw(.23)):
            turn(O,[(0,.231),(.129,.271),(.31,.267),(.371,.144),(.42,.152)],CREAM,CANVAS,10)
            cuff((0,.413,0),.153,.049,RED,CANVAS,10)
            for j in range(13):
                with place((rr(-.08,.08),.439,rr(-.08,.08)),roll(rr(-.42,.42))):
                    h=rr(.48,.891)
                    cyl(O,(0,h,0),.009,HONEY,LEAF,4)
                    for k in range(5):
                        with place((.012*(-1)**k,h-.136+k*.034,0),roll(.576*(-1)**k)):
                            ell(O,(.022,.048,.024),GOLD,LEAF,5,3)
        with place((.393,.006,.578),yaw(-.179)):
            board((0,.049,0),(1.189,.099,.428),TEAK,WOOD,.017)
            display('homes',(0,.129,0),.911)
    return add(LEFT,(0,.368,.326))


def turn_bread():
    cuff((0,.019,0),.533,.038,IRON,ALLOY,24)
    hoop((0,.043,0),.506,.021,BRASS,ALLOY,24,5)
    for j in range(4):
        with place(O,yaw(j*pi/2)):
            loaf((0,.053,.292),True)
    loaf((0,.046,0))


RECIPES = {"homes": (homes, turn_bread, lambda: loaf(O))}
