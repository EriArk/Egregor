# SPDX-License-Identifier: GPL-3.0-or-later
"""Distaff and spinning wheel for the pastures, patterned cloth for fibre mills."""
from math import acos, hypot
from joinery_mill import *
from craft import LEFT, RIGHT, grain_bin, shelves, display


def bobbin(p,r,h,c):
    # District reel with distinct, neatly wound wool.
    with district_parts():
        trades.reel(p,r,h,c)


def yarn(p,r,c):
    ell(p,(r,r*.944,r),c,CANVAS,12,7,.18)
    with place(p,roll(.567)):
        for i in range(-2,3):
            hoop((0,.188*r*i,0),r*(.991-.022*i*i),r*.037,shade(c,1.153),CANVAS,12,4)


def churn(p,h):
    with place(p,village.uniform(h)):
        turn(O,[(0,.31),(.041,.33),(.72,.33),(.848,.206),(.93,.206)],
             'bac8c7',ALLOY,14)
        for y,r in ((.066,.344),(.694,.341),(.939,.233)):
            cuff((0,y,0),r,.044,TEAL,ENAMEL,14)
        cuff((0,.961,0),.214,.054,IRON,ALLOY)
        cuff((0,1.008,0),.079,.043,BRASS,ALLOY,10)
        for s in SIDES:
            tube([(s*.241,.812,0),(s*.418,.789,0),(s*.412,.636,0),(s*.31,.61,0)],
                 .026,BRASS,ALLOY,6)


def pastures():
    with place(LEFT):
        shelves([.137,.789,1.446],OAK)
        for j in range(2):
            for i in range(5):
                bobbin(((i-2)*.349,(.137,.789)[j],-.549),.164,.449+.104*(i%2),
                       ['fed9b1','f9f2df','c4a092'][(i+j)%3])
        with place((0,1.451,-.516)):
            grain_bin(O,1.546,.386,.183)
            for j in range(6):
                ell(((j-2.5)*.235,.224,0),(.173,rr(.143,.222),.183),CREAM,CANVAS,10,5,.237)
        for x,h in ((-.791,.661),(-.414,.423),(.056,.834)):
            churn((x,0,.211),h)
        grain_bin((.717,0,.576),.619,.517)
        yarn((.746,.327,.531),.213,CREAM)
        yarn((.547,.251,.645),.132,'c49678')
    with place(RIGHT):
        # Spindle sits above and to one side of the drive rim. Two strands
        # leave at tangent points on the wheel, running in front of the frame.
        for s in SIDES:
            beam((s*.922,.031,-.224),(0,1.064,-.264),.163,.202,TEAK)
            board((s*.833,.082,-.158),(.426,.161,.695),BARK,WOOD,.026)
        board((0,.177,-.228),(1.823,.116,.227),OAK,WOOD,.017)
        cyl((0,1.042,-.464),(0,1.042,.342),.068,BRASS,ALLOY)
        beam((-.844,.057,-.382),(-.844,1.951,-.421),.119,.168,BARK)
        cyl((-.844,1.888,-.406),(-.844,1.888,.229),.064,BRASS,ALLOY)
        with place((-.844,1.888,-.279),pitch(pi/2)):
            bobbin(O,.188,.411,CREAM)
        axle = atan2(.846,-.844)
        tangent = acos((.819-.064)/hypot(.844,.846))
        for a in (axle-tangent,axle+tangent):
            cyl((-.844+.064*cos(a),1.888+.064*sin(a),.105),
                (.819*cos(a),1.042+.819*sin(a),.105),.009,CREAM,CANVAS,6)
        display('range',(.396,0,.741),.921)
        bobbin((-.739,0,.55),.155,.412,CREAM)
        bobbin((-.482,0,.695),.126,.314,'dda975')
    return add(RIGHT,(0,1.042,.043))


def spindle():
    with place(B=pitch(pi/2)):
        band(.808,0,.131,.124,TEAK,WOOD,36)
        hoop((0,.063,0),.819,.023,CREAM,CANVAS,34,5)
        hoop(O,.711,.016,BRASS,ALLOY,28,5)
    for i in range(12):
        with place(B=roll(i*tau/12)):
            turn(O,[(.067,.041),(.131,.047),(.231,.029),(.337,.021),(.491,.041),
                    (.531,.037),(.639,.021),(.757,.044)],TEAK,WOOD,8)
            cuff((0,.503,0),.046,.044,GOLD,ALLOY,8)
            rivet((0,.786,.067),.021,GOLD)
    disc((0,0,.134),.172,TEAL,ENAMEL,.256,16)
    disc((0,0,.153),.135,BRASS,ALLOY,.044,16)
    windrose((0,0,.163),.12)


def skein():
    yarn((.061,.078,0),.09,CREAM)
    yarn((-.067,.066,.013),.077,'d8a57e')
    for x in (-.131,.012):
        cyl((x,.019,-.059),(x+.088,.179,-.042),.005,OAK,WOOD,5)


def cloth():
    # Pick-by-pick stepped pattern with a pale warp above the working edge.
    pattern = [
        "rrrrrrrrrrrrrrrrr", "rrrrrrrrrrrrrrrrr", "rgggggggggggggggr",
        "rgtwcgtwcgtwcgtwr", "rgcwtgcwtgcwtgcwr",
        "rrrrrrrrrrrrrrrrr", "cccctcccrccctcccc",
        "ccctttcrrrctttccc", "cctttrrrwrrrtttcc", "ctttrrrwwwrrrtttc",
        "tttrrrwwywwrrrttt", "ttrrrwwyyywwrrrtt", "trrrwwyytyywwrrrt",
        "ttrrrwwyyywwrrrtt", "tttrrrwwywwrrrttt", "ctttrrrwwwrrrtttc",
        "cctttrrrwrrrtttcc", "ccctttcrrrctttccc", "cccctcccrccctcccc",
        "rrrrrrrrrrrrrrrrr", "rrrrrrrrrrrrrrrrr"]
    palette = {'r':'ac3056','t':'28827f','c':'283f6d','g':OCHRE,'w':CREAM,'y':HONEY}
    for j,row in enumerate(pattern):
        for i,tone in enumerate(row[:17]):
            face(((i-8)*.083,.794-j*.056,.079),.0832,.0562,palette[tone],CANVAS)


def loom():
    with place(LEFT):
        for s in SIDES:
            x=s*.919
            board((x,.131,0),(.247,.252,1.178),OAK,WOOD,.012)
            board((x,1.078,0),(.146,1.949,.203),TEAK,WOOD,.025)
            for y in (.259,.807,1.874):
                board((x,y,0),(.192,.116,.236),BRASS,ALLOY,.014)
                rivet((x,y,.118),.041)
            beam((x,.037,-.599),(x,1.346,0),.122,.124,DARK)
            cuff((x,2.061,0),.098,.116,GOLD,ALLOY)
        for y in (.202,1.993):
            cyl((-1.097,y,0),(1.097,y,0),.084,BARK,WOOD,12)
            cyl((-.784,y,0),(.784,y,0),.107,COPPER,ALLOY,12)
        for j in range(35):
            x=(j-17)*.042
            y=.786 if j%2 else .269
            tube([(x,.197,.094),(x,y,.087),(x,1.647,.002),(x,1.997,.099)],
                 .009,CREAM if j%4 else GOLD,CANVAS,5)
        with place((0,.517,.043)):
            cloth()
        board((0,1.339,.116),(1.797,.061,.164),TEAK,WOOD,.011)
        board((0,1.303,.217),(1.767,.026,.034),GOLD,ALLOY,.005)
        for i in range(3):
            bobbin((-.706+.291*i,0,.611),.134,.307+.096*(i%2),[TEAL,CORAL,INDIGO][i])
        yarn((.687,.19,.615),.201,HONEY)
    with place(RIGHT):
        shelves([.203,.87,1.517],TEAK)
        hues = [TEAL,RED,INDIGO,HONEY,'a8477a',CREAM]
        for j,y in enumerate((.203,.87,1.517)):
            for i in range(6):
                color=hues[(i+j)%6]
                x=(i-2.5)*.273
                if j==1:
                    bobbin((x,y,-.548),.126,.471+.089*(i%2),color)
                else:
                    for k in range(3):
                        slab((x,y+.069+k*.146,-.477),(.252,.142,.318),color,CANVAS,.063)
                        board((x,y+.064+k*.146,-.315),(.039,.134,.012),GOLD,CANVAS)
        display("loom",(0,0,.516),1.241)
    return add(LEFT,(0,1.443,.13))


def shuttle():
    for s in SIDES:
        beam((-.237,0,0),(-.122,0,.059*s),.046,.036,TEAK)
        beam((.237,0,0),(.122,0,.059*s),.046,.036,TEAK)
        board((0,0,s*.059),(.255,.047,.033),OCHRE,WOOD,.008)
    cyl((-.116,0,0),(.116,0,0),.058,RED,CANVAS,10)
    for s in SIDES:
        cyl((s*.121,0,0),(s*.147,0,0),.062,GOLD,ALLOY,10)


def bolt():
    for j,c in enumerate((TEAL,CREAM,'b5245b')):
        slab((0,.03+.056*j,0),(.254,.059,.152),c,CANVAS,.024)
        board((.048,.03+.056*j,.079),(.03,.056,.012),GOLD,CANVAS)


RECIPES = {
    "range": (pastures, spindle, skein),
    "loom": (loom, shuttle, bolt),
}
