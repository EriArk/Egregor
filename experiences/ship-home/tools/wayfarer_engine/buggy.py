# SPDX-License-Identifier: GPL-3.0-or-later
"""Wayfarer's all-terrain tender, modelled at MissionDeck's wheel and hinge pivots."""
from math import cos, pi, sin, tau
from foundry import (
    ALLOY, CANVAS, CORD, ENAMEL, LIGHT, LIT, O, X, Y, Z, add, box, cyl, hoop,
    madd, norm, pitch, place, roll, rounded, sub, tube, turn, yaw,
)
from stock import (
    BAND, BRONZE, DARK, INK, IRON, IVORY, LIP, MINT, RED, RUBBER, SEAL, STEEL,
    TEAL, VERDE, bezel, button, face, ferrule, line, polygon, rim, screw,
    sticker,
)

SEAT="663831"
PIPING="ad6b46"
TIRE="242324"
TREAD="373637"
SAFFRON="c85e2e"
AXLES=(-.78,.73)


def lug(x, angle, slope, w):
    """Stepped chevrons. Wrap the lugs off the crown onto both shoulders."""
    outline=[(-1.,-.75),(-.67,-1.),(.56,-.97),(1.,-.54),(.96,.63),(.73,.97),(-.94,.89)]
    top=[]
    bottom=[]
    for u,v in outline:
        px=x+u*w
        a=angle+v*.077+u*slope
        r=.397-max(abs(px)-.096,0)*.518
        top.append((r*cos(a),px,r*sin(a)))
        bottom.append(((r-.039)*cos(a),px,(r-.039)*sin(a)))
    polygon(top,(cos(angle),0,sin(angle)),TREAD,CORD)
    for j,p in enumerate(top):
        q=top[(j+1)%len(top)]
        dx=q[0]-p[0]
        dy=q[1]-p[1]
        dz=q[2]-p[2]
        normal=norm((dy*sin(angle),dz*cos(angle)-dx*sin(angle),-dy*cos(angle)))
        polygon([p,q,bottom[(j+1)%len(top)],bottom[j]],normal,TIRE,CORD)


def wheel():
    # Pivot axis +X. The entire assembly rotates with its wheel.
    with place(O,roll(-pi*.5)):
        turn(O,[(-.141,.183),(-.149,.223),(-.147,.30),(-.124,.345),
                (-.092,.371),(.078,.371),(.119,.354),(.148,.30),
                (.156,.251),(.149,.204),(.141,.193)],
             TIRE,CORD,36,False)
        for i in range(32):
            a=tau*i/32
            lug(.0,a,.016 if i%2==0 else -.016,.050)
            for side in (-1,1):
                lug(side*.105,a+.07,.040*side,.045)
        hoop((0,.15,0),.222,.008,TREAD,CORD,32,5)
        hoop((0,.15,0),.276,.004,TREAD,CORD,32,4)
        turn(O,[(-.142,.194),(-.119,.202),(.078,.190),(.139,.202),(.153,.197),
                (.154,.18),(.134,.173),(.068,.166),(.065,.052)],STEEL,ALLOY,28)
        hoop((0,.155,0),.184,.008,LIP,ALLOY,30,5)
        turn(O,[(.063,.152),(.072,.153),(.079,.107),(.126,.081),
                (.136,.066)],IRON,ALLOY,20)
        for i in range(8):
            with place(O,yaw(tau*i/8)):
                cyl((0,.078,.117),(0,.093,.117),.024,SEAL,ENAMEL,8)
                cyl((0,.112,.072),(0,.139,.072),.012,LIP,ALLOY,6)
                cyl((0,.151,.191),(0,.158,.191),.006,IRON,ALLOY,6)
        turn(O,[(.119,.055),(.151,.052),(.161,.042)],BRONZE,ALLOY,10)
        cyl((0,.159,0),(0,.166,0),.032,DARK,ENAMEL,12)


def rail():
    # Local hinge origin for both the folded rail in the field and the
    # fixed show model in the bay. No crossbars across a hinge boundary.
    points=[O,(0,.73,.30),(0,.73,.98),(0,0,1.41)]
    line(points,.035,"a69581",ALLOY,.09,12)
    for point,axis in [(O,(0,.73,.30)),(points[-1],(0,.73,-.43))]:
        axis=norm(axis)
        ferrule(madd(point,axis,.087),axis,.045,.161,IRON)
        for t in (.022,.142):
            ferrule(madd(point,axis,t),axis,.048,.018,BAND)
        cyl(madd(point,X,-.057),madd(point,X,.057),.034,IRON,ALLOY,8)
    cyl((0,.73,.45),(0,.73,.83),.042,SEAT,CANVAS,10)
    for u in (.452,.828):
        ferrule((0,.73,u),Z,.043,.022,IRON)


def running_gear():
    rounded((0,.619,0),(.788,.254,1.84),INK,ENAMEL,.137,.052)
    for z in AXLES:
        cyl((-.734,.571,z),(.734,.571,z),.059,IRON,ALLOY,10)
        with place((0,.569,z),roll(.5*pi)):
            turn(O,[(-.18,.06),(-.105,.134),(-.053,.159),(.067,.159),
                    (.155,.084),(.205,.059)],STEEL,ALLOY,14)
        for s in (-1,1):
            far=(.625*s,.539,z+.105)
            for d in (-.26,.26):
                cyl((.178*s,.519,z+d),far,.025,STEEL,ALLOY,8)
            start=(s*.555,.532,z+.137)
            end=(s*.409,.934,z+.137)
            axis=sub(end,start)
            cyl(start,end,.035,STEEL,ALLOY,10)
            path=[add(madd(start,axis,.117+i*.0136),(.059*cos(.77*i),0,
                                                              .059*sin(.77*i))) for i in range(57)]
            tube(path,.014,RED,ENAMEL,6)
            for t in (.101,.912):
                ferrule(madd(start,axis,t),axis,.073,.036,IRON,10)
    for s in (-1,1):
        x=s*.632
        rounded((x,.530,0),(.278,.073,.714),IRON,ALLOY,.09,.015,3)
        for i in range(3):
            box((x+s*(i-1)*.069,.57,0),(.034,.015,.583),RUBBER,CORD,.005)
        line([(s*.485,.52,-.51),(s*.716,.52,-.213),
              (s*.716,.52,.196),(s*.485,.52,.496)],.037,STEEL,ALLOY,.081)
        for z in AXLES:
            # Mudguards leave the tyre crowns and approach angle open.
            with place((s*.607,1.027,z),pitch(.087 if z>0 else -.082)):
                rounded(O,(.336,.077,.592),TEAL,ENAMEL,.084,.023)
                rounded((0,.034,0),(.305,.024,.472),VERDE,ENAMEL,.08,.011,2)
                with place((0,-.086,-.267 if z>0 else .267),pitch(.35 if z>0 else -.35)):
                    face(O,(.328,.208,.052),DARK,ENAMEL,.034,.016)
        line([(s*.604,.882,-.506),(s*.616,.682,-.282),
              (s*.616,.682,.296),(s*.604,.91,.446)],.025,STEEL,ALLOY,.065)


def cockpit():
    # Driver centreline and clear access are fixed by the avatar marker.
    rounded((0,.803,-.057),(1.046,.136,1.84),DARK,ENAMEL,.143,.052)
    rounded((0,.893,-.032),(.767,.104,.483),IRON,ALLOY,.123,.022)
    rounded((0,.951,-.015),(.676,.094,.439),SEAT,CANVAS,.088,.039)
    with place((0,1.174,-.299),pitch(-.145)):
        face(O,(.672,.52,.139),SEAT,CANVAS,.126,.045)
        face((0,.03,.056),(.505,.43,.088),"824837",CANVAS,.088,.04)
        for y in (-.124,-.055,.014,.083,.152):
            line([(-.197,y,.099),(.197,y,.099)],.005,SEAT,CANVAS)
        bezel((0,.027,.095),.454,.402,.073,.006,PIPING,CANVAS)
        for s in (-1,1):
            cyl((s*.091,.176,0),(s*.091,.354,0),.019,STEEL,ALLOY,8)
            with place((s*.314,0,.044),yaw(-.36*s)):
                face(O,(.111,.476,.165),SEAT,CANVAS,.052,.044)
        face((0,.32,.022),(.326,.164,.166),SEAT,CANVAS,.056,.052)
        bezel((0,.32,.102),.235,.109,.052,.004,PIPING,CANVAS,4,4)
    for s in (-1,1):
        x=s*.447
        rounded((x,.922,-.009),(.159,.14,.56),TEAL,ENAMEL,.074,.041)
        rounded((x,.998,-.062),(.139,.046,.404),SEAT,CANVAS,.063,.021)
        for z in (-.262,.158):
            cyl((x,.962,z),(x,.995,z),.024,LIP,ALLOY,6)
    cyl((0,.987,.475),(0,1.215,.29),.037,STEEL,ALLOY,12)
    with place((0,1.199,.269),pitch(-.676)):
        hoop(O,.177,.019,SEAT,CANVAS,26,8)
        for i in range(3):
            a=tau*i/3+pi*.5
            cyl(O,(.174*cos(a),0,.174*sin(a)),.014,IRON,ALLOY,8)
        ferrule(O,Y,.062,.051,DARK)
        ferrule((0,.026,0),Y,.044,.008,BAND)
    face((0,1.078,.442),(.89,.169,.18),DARK,ENAMEL,.054,.023)
    with place((0,1.09,.349),yaw(pi)):
        for i in (-1,0,1):
            button((i*.112,0,0),.05,.021,IRON)
            button((i*.112,0,.021),.038,.006,IVORY,LIT)
            rim((i*.112,0,.026),.042,.005,LIP)
        for s in (-1,1):
            for i in range(3):
                button((s*(.247+i*.052),-.028,0),.012,.019,MINT,LIT)


def towing():
    line([(-.264,.521,1.063),(-.264,.72,1.126),
          (.264,.72,1.126),(.264,.521,1.063)],.027,STEEL,ALLOY,.058,10)
    cyl((-.46,.496,1.048),(.46,.496,1.048),.032,STEEL,ALLOY,10)
    with place((0,.572,1.085),roll(-pi*.5)):
        turn(O,[(-.241,.067),(-.20,.085),(.20,.085),(.241,.067)],IRON,ALLOY,14)
        for s in (-1,1):
            ferrule((0,s*.136,0),Y,.124,.036,STEEL)
            ferrule((0,s*.201,0),Y,.087,.028,BRONZE)
        tube([(.093*sin(i*.71),-.119+.0021*i,.093*cos(i*.71)) for i in range(113)],
             .009,STEEL,CORD,5)
    for s in (-1,1):
        line([(s*.437,.491,1.046),(s*.469,.501,.915),
              (s*.594,.537,.836)],.027,IRON,ALLOY,.048,8)
        ferrule((s*.427,.496,1.048),X,.041,.049,BRONZE,8)
    # Short, captive tow line and the thumb catch on the red hook.
    line([(0,.578,1.179),(0,.483,1.189),(.03,.466,1.195)],.014,IRON,ALLOY,.02)
    tube([(.042*cos(i*.346),.422+.064*sin(i*.346),1.195) for i in range(4,20)],
         .012,"d43b23",ENAMEL,7)
    cyl((-.012,.484,1.195),(.041,.438,1.195),.006,LIP,ALLOY,6)


def coachwork():
    # Curved cowl, clay-coloured bonnet and paired enamel headlamp wells.
    face((0,.928,.989),(.899,.307,.195),TEAL,ENAMEL,.123,.045,5)
    with place((0,1.087,.734),pitch(.13)):
        rounded(O,(1.296,.142,.795),SAFFRON,ENAMEL,.15,.057,5)
        rounded((0,.065,-.006),(.666,.027,.746),"c66837",ENAMEL,.117,.012)
        for s in (-1,1):
            x=s*.348
            cyl((x,.071,-.275),(x,.071,.311),.004,BRONZE,ALLOY,6)
            for t in (-.236,.254):
                ferrule((s*.362,.073,t),Y,.016,.006,IRON,8)
            for i in range(4):
                box((s*.461,.072,-.181+.037*i),(.125,.013,.017),IRON,ALLOY,.003)
        for t in (-.24,.26):
            box((0,.079,t),(.076,.022,.028),BAND,ALLOY,.006)
    for s in (-1,1):
        with place((s*.446,.984,1.052),yaw(s*.082)):
            face(O,(.371,.18,.135),TEAL,ENAMEL,.062,.024,4)
            face((0,0,.066),(.288,.141,.048),IRON,ALLOY,.042,.021)
            face((0,0,.089),(.231,.089,.024),"ffdc9c",LIGHT,.021,.011)
            bezel((0,0,.095),.252,.110,.027,.008,LIP)
            for u in (-1,1):
                screw((u*.162,0,.071),.011,LIP)
        line([(s*.38,.724,.879),(s*.394,.826,1.037),
              (s*.504,.957,1.038)],.022,STEEL,ALLOY,.029)
    sticker((.092,.877,1.087),.066,VERDE,LIP,TEAL)
    with place((-.125,.923,1.089)):
        button(O,.122,.009,TEAL,ENAMEL,24)
        rim((0,0,.008),.122,.006,BAND)
        for i in range(8):
            with place((0,0,.011),roll(tau*i/8)):
                polygon([(-.018,0,0),(0,.106 if i%2==0 else .078,0),(.018,0,0)],Z,LIP)
        button((0,0,.01),.023,.009,BAND)
    # Rear bed is level with the removable surface payload.
    rounded((0,.887,-.772),(1.141,.223,.541),TEAL,ENAMEL,.094,.047)
    rounded((0,.994,-.772),(.972,.022,.458),RUBBER,CORD,.078,.01,3)
    for i in range(-3,4):
        box((i*.133,1.006,-.772),(.017,.009,.337),IRON,ALLOY,.003)
    with place((0,.796,-1.056),yaw(pi)):
        face(O,(1.21,.251,.126),DARK,ENAMEL,.054,.03)
        for i in range(8):
            box(((i-3.5)*.073,0,.067),(.021,.143,.029),SEAL,ALLOY,.009)
        for s in (-1,1):
            face((s*.449,.024,.057),(.218,.114,.081),IRON,ALLOY,.043,.017)
            face((s*.449,.024,.097),(.174,.073,.025),"ea4325",LIGHT,.024,.011)
            cyl((s*.396,-.179,-.293),(s*.396,-.179,.09),.061,IRON,ALLOY,12)
            button((s*.396,-.179,.09),.05,.006,SEAL)
        line([(-.635,-.095,0),(-.449,-.191,.099),(.449,-.191,.099),
              (.635,-.095,0)],.037,STEEL,ALLOY,.087)


def build():
    running_gear()
    cockpit()
    towing()
    coachwork()
