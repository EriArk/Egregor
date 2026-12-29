# SPDX-License-Identifier: GPL-3.0-or-later
"""Refractory brick, live bank, insulated hood and three different flues."""
from join import *

SPRING = 1.414


def vault(inner, outer, a, b, back, front, c, mat):
    # One complete keystone in a barrel vault. Arch angles from the +X jamb.
    with facing((AXIS,SPRING,0)):
        plate_y([(r*cos(t),-r*sin(t)) for r,t in
                 ((inner,a),(inner,b),(outer,b),(outer,a))],
                back,front,shade(c,.83),c,mat)


def firebox():
    # The fire is raised at the far side of the oven, behind the travelling pan.
    box((AXIS,.524,-1.477),(2.066,1.048,1.59),BARK,WOOD,.025)
    box((AXIS,1.029,-1.45),(2.109,.131,1.734),"584351",ALLOY,.023)
    box((AXIS,1.594,-2.217),(1.965,1.09,.121),"51212a",ENAMEL,.018)
    for i in range(5):
        for j in range(5):
            plank((AXIS+(i-2)*.288+(j%2)*.12,1.239+j*.188,-2.149),
                  (.276,.182,.045),shade("9a3c2c",rr(.58,1.06)),ENAMEL)
    box((AXIS,1.208,-1.847),(1.51,.251,.596),"472531",ENAMEL,.014)
    # Dark grate and split char between the incandescent seams. The ash
    # trough catches the front edge of the bed just behind the guard bars.
    box((AXIS,1.302,-1.526),(1.4,.102,.097),GRAPHITE,ALLOY,.011)
    box((AXIS,1.328,-1.467),(1.381,.022,.03),DULL,ALLOY,.004)
    for i in range(-5,6):
        x=AXIS+i*.121
        ell((x,1.362,-1.741),(.098,.074,.16),shade("ff571e",rr(.74,1.14)),EMBER,8,5,.41)
        ell((x+.009,1.355,-1.568),(.083,.076,.067),shade("ff862e",rr(.55,1.)),EMBER,8,4,.42)
        ell((x-.015,1.339,-1.53),(.072,.059,.058),"583031",ENAMEL,7,4,.37)
        if i%2==0:
            bar((x,1.326,-1.463),(x,1.441,-1.476),.022,GRAPHITE)
    box((AXIS,1.417,-1.471),(1.376,.022,.026),GRAPHITE,ALLOY,.005)
    for i in range(-5,6):
        x = AXIS+i*.11
        h = rr(.383,.605)-.195*abs(i)*.2
        z = -1.838+rr(-.07,.061)
        lick(x,z,h,.111,0)
        lick(x-.021,z+.129,h*.704,.075,1)
    # The shutter winds behind the outer arch into the cavity under the hood.
    tambour(AXIS,1.074,2.175,-.854,1.475,16,DOOR)


def lick(x,z,h,r,core):
    m = meshes[FLAME]
    rows = []
    turn_sign = choose(SIDES)
    for j,(t,shift,w,c) in enumerate([
        (0.,.0,.65,"ff6923"),(.16,.2,1.,"ffbc30"),(.39,-.2,.88,"ff951b"),
        (.67,-.4,.51,"fc6918"),(.86,.11,.31,"ea411c"),(1.,.62,.0,"a62e28")
    ]):
        color = (("ffae26","fffcb3","fff8a4","ffe352","ffb82d","ff7324")[j] if core else c)
        row = []
        for k in range(8):
            a = k*tau/7
            p = (x+r*(shift*turn_sign+w*cos(a)),1.329+h*t,z+r*w*sin(a))
            row.append(m.vertex(p,norm((cos(a),t*.3,sin(a))),color,t,x))
        if rows: m.connect(rows[-1],row)
        rows.append(row)


def masonry():
    for s in SIDES:
        x = AXIS+s*.873
        box((x,1.64,-1.547),(.318,1.185,1.327),"753f41",ENAMEL,.009)
        box((AXIS+s*.955,1.684,-.706),(.152,1.189,.216),GLAZED,LOCAL,.017)
        box((AXIS+s*.817,1.689,-.728),(.214,1.177,.213),"804545",ENAMEL,.014)
        for j in range(2):
            box((AXIS+s*.816,1.175+j*.158,-.678),(.221,.148,.211),
                (BRICK,MAPLE)[j],ENAMEL,.012)
        for j in range(4):
            medallion((AXIS+s*.961,1.237+j*.272,-.59),.055,.088,GILT if j%2 else SOFT)
        for y in (1.095,1.433,2.121):
            box((x,y,-.665),(.338,.063,.223),DULL,ALLOY,.012)
            button((x,y,-.541),.019,GILT)
        # Corner spandrels close the small gaps around the arch.
        for i in range(6):
            h = (i+.5)*.135
            run = max(.05,.93-sqrt(max(.0,.725**2-(h-.068)**2)))
            plank((AXIS+s*(.928-run*.5),SPRING+h,-.713),
                  (run,.135,.12),"844042",ENAMEL)
    for i in range(15):
        a,b = i*pi/15,(i+1)*pi/15
        vault(.705,.894,a,b,-2.19,-.904,"853f32",ENAMEL)
        vault(.686,.911,a,b,-.793,-.609,"642c29",ENAMEL)
        c = shade(choose([BRICK, "bd513a", "db7748", "e59453"]),rr(.96,1.05))
        vault(.696,.921,a+.006,b-.006,-.669,-.56+rr(-.006,.006),c,ENAMEL)
        vault(.672,.701,a,b,-.623,-.543,"f6bd65",ALLOY)
        vault(.904,.932,a,b,-.62,-.536,DULL,ALLOY)
        t=(a+b)*.5
        if i%2==0:
            button((AXIS+.816*cos(t),SPRING+.816*sin(t),-.555),.021,GILT)
    # Upper and lower lands, pressure trim and a full-depth hood base.
    box((AXIS,2.291,-1.437),(2.124,.226,1.673),BARK,WOOD,.022)
    box((AXIS,2.284,-.574),(2.116,.156,.094),GLAZED,LOCAL,.019)
    box((AXIS,2.381,-1.424),(2.151,.077,1.788),GILT,ALLOY,.015)
    box((AXIS,2.337,-.532),(2.104,.052,.067),CHERRY,WOOD,.007)
    for s in SIDES:
        for i in range(5):
            medallion((AXIS+s*(.33+i*.145),2.263,-.522),.046,.033,SOFT)


def gauge():
    x,y,z = NEEDLE
    button((x,y,z-.129),.213,GRAPHITE,ALLOY,32,.097)
    button((x,y,z-.033),.186,MILK,ENAMEL,32,.013)
    border((x,y,z-.021),.193,.014,GILT,ALLOY,32)
    # A graduated hot sector, with a flame symbol instead of lettering.
    with place(NEEDLE):
        for i in range(-6,7):
            with place(O,roll(-i*.228)):
                plank((0,.139,-.015),(.019,.041 if i%3==0 else .026,.009),
                      RUBY if i>2 else GRAPHITE,ENAMEL)
        medallion((0,-.094,-.013),.032,.041,BRICK,ENAMEL)
        box((0,.043,.002),(.015,.147,.011),APRON,DIAL+ENAMEL,.003)
        button(O,.022,DULL)
    for s in SIDES:
        with place((x+.26*s,2.244,z-.092),roll(-s*1.44)):
            sprig(0,0,0,1.24,0.,GILT)


def kiln():
    box((AXIS,1.756,-2.335),(2.116,3.512,.077),GRAPHITE,ALLOY,.016)
    firebox()
    masonry()
    gauge()
    warmer()


def stack(x,z,start,diameter,mat,colour):
    """Banded uptake with a terminal elbow into the rear wall."""
    y = 3.213
    r = diameter*.5
    tube([(x,start,z),(x,y-.149,z),(x,y-.063,z-.026),(x,y,z-.101),
          (x,y+.015,z-.167),(x,y+.015,-2.321)],r,colour,mat,14)
    for v in (start+.022,y-.164):
        stripe((x,v,z),r+.029,.058,DULL,ALLOY,14)
        stripe((x,v+.022,z),r+.036,.017,GILT,ALLOY,14)
    with facing((x,y+.015,-2.332)):
        turn(O,[(0,r+.071),(.059,r+.071),(.113,r+.028)],GRAPHITE,ALLOY,16)


def terrace():
    # Lime-washed beehive over the brick arch, two bands of terracotta.
    with place((AXIS,2.407,-1.395)):
        turn(O,[(0,.983),(.073,.99),(.189,.907),(.326,.768),(.416,.611),
                (.491,.396),(.513,.294)],SOFT,ENAMEL,28,True,(1,.839))
        for i in range(13):
            a = (i-6)*pi/13
            box((.984*sin(a),.044,.822*cos(a)),(.073,.077,.062),BRICK,ENAMEL,.021)
        stripe((0,.521,0),.337,.066,BRICK,ENAMEL,18)
        hoop((0,.505,0),.331,.026,GILT,ALLOY,18,5)
        for i in range(9):
            a = (i-4)*.331
            with place((.859*sin(a),.206,.729*cos(a)),yaw(a)):
                with place(O,pitch(-.69)):
                    medallion((0.,0.,.015),.061,.087,GLAZED,LOCAL)
    stack(AXIS,-1.395,2.939,.401,ALLOY,DULL)


def basin():
    # A lacquered onion roof held by bright radial seams. Hot air collected
    # on the right, a slim intake tube alongside the main damper on the left.
    path = [(2.409,.95),(2.515,1.022),(2.616,.992),(2.772,.746),
            (2.839,.503),(2.944,.286),(3.022,.234)]
    with place((AXIS,0,-1.406)):
        turn(O,path,GLAZED,LOCAL,24,True,(1,.829))
        for i in range(-4,5):
            a = i*pi/8
            tube([((r+.008)*sin(a),y,.829*(r+.008)*cos(a)) for y,r in path],
                 .016,GILT,ALLOY,6)
        turn(O,[(2.982,.266),(3.056,.269)],DULL,ALLOY,16)
        for i in range(-3,4):
            a = (i+.5)*pi/8
            button((.995*sin(a),2.536,.82*cos(a)),.046,GILT)
    stack(AXIS,-1.406,3.042,.366,ALLOY,GRAPHITE)
    stack(.474,-1.718,2.495,.125,ALLOY,DULL)
    stack(2.146,-1.718,2.495,.125,ALLOY,DULL)


def estuary():
    # Copper canopy folds up to a rectangular box with twin vent pipes.
    with place((AXIS,2.403,-1.397)):
        blade([(0,0,0,1.002,.81),(0,.111,.0,.989,.798),
               (0,.361,-.059,.783,.609),(0,.546,-.096,.618,.473)],
              DULL,ALLOY,.165)
        box((0,.534,-.095),(1.31,.062,1.037),GRAPHITE,ALLOY,.019)
        for i in range(-4,5):
            bar((i*.207,.051,.813),(i*.134,.514,.403),.029,GILT)
        for i in range(-3,4):
            x=i*.215
            with facing((x,.097,.815)):
                race(O,.107,.028,.043,GILT,ALLOY,10,pi,-pi/2)
        for i in range(-2,3):
            box((0,.643+i*.031,.098),(1.063,.018,.245),GLAZED,LOCAL,.004)
    for s in SIDES:
        stack(AXIS+s*.452,-1.49,2.932,.292,ALLOY,DULL)


def warmer():
    # Pearl enamel relief and air intakes on the aisle side of the brickwork.
    # Even the raised edge stays to the right of the worker clearance.
    with place((.278,1.704,-1.519),yaw(-pi/2)):
        box((0,0,.006),(1.173,.967,.029),GLAZED,LOCAL,.012)
        for s in SIDES:
            plank((s*.523,0,.022),(.021,.87,.015),GILT,ALLOY)
            for i in range(2):
                plank((0,s*(.385+i*.046),.022),(.994,.019,.017),DULL,ALLOY)
            for i in range(3):
                plank((s*.388,.091-i*.091,.022),(.136,.036,.014),BARK,WOOD)
            sprig(s*.056,-.207,.028,1.42,-s*.447,GILT)
        sprig(0,-.207,.028,1.913,0.,SOFT)
