# SPDX-License-Identifier: GPL-3.0-or-later
"""Occupied vestibule bays. The garden faces west, the harbour office east."""
from math import cos, pi, sin, sqrt, tau
from random import Random

from foundry import (ALLOY, CANVAS, ENAMEL, FLOOR, GLASS, LEAF, LIGHT, LIT, O, POT,
                     WOOD, X, Y, Z, add, basis, beam, box, cyl, ell, hoop, meshes,
                     norm, pitch, place, roll, shade, tube, turn, yaw)
from outer.sections import loft
from hall.metalwork import disc, rim, stroke
from .profiles import plate, table
from .fittings import BRASS, COPPER, HONEY, IVORY, NAVY, TEAL, foliage, rivet, sconce, star
from .lounge import WALNUT, cup, seat

MINT = '9bfdec'
BRONZE = '915132'
DARK = '13262c'
BLUE = '24767d'
INDIGO = '263543'
PAPER = 'ecd5a6'


def edge(side, r):
    """Only the curved apron and outer return. No glass across either entrance."""
    yield side*2.441, 10.294-r, 0, -1
    for j in range(13):
        a = (j/12-1)*pi*.5
        yield side*(3.569+r*cos(a)), 10.294+r*sin(a), side*cos(a), sin(a)
    for j in range(9):
        a = j*pi*.399/8
        yield side*(3.569+r*cos(a)), 12.378+r*sin(a), side*cos(a), sin(a)


def surround(side, shape, c, mat=ENAMEL):
    m = meshes[mat]
    last = []
    for i, (y, r, *tone) in enumerate(shape):
        y0,r0 = shape[max(i-1,0)][:2]
        y1,r1 = shape[min(i+1,len(shape)-1)][:2]
        u,v,_ = norm(add(norm((y-y0,r0-r,0)),norm((y1-y,r-r1,0))))
        tint = shade(c,tone[0]) if tone else c
        row = []
        for x,z,nx,nz in edge(side,r):
            row.append(m.vertex((x,y,z),(nx*u,v,nz*u),tint,x*.3+z*.35,y*.5))
        if last:
            m.connect(last,row)
        last = row


def envelope(side):
    """Replace the solid, closed skirt with a double-walled curved sill."""
    surround(side, [(-.012,.503),(.048,.601),(.119,.647),(.398,.638),(.474,.606),
                    (.474,.513),(.424,.494),(.134,.488),(.001,.465)], IVORY)
    surround(side, [(.332,.641),(.348,.666),(.402,.665),(.449,.631),(.471,.563)], TEAL)
    surround(side, [(.444,.581),(.463,.622),(.502,.624),(.526,.597),(.526,.495),
                    (.512,.461),(.465,.461),(.437,.498)], BRASS, ALLOY)
    surround(side, [(.203,.488),(.177,.481),(.168,.454),(.041,.446),(.002,.454)], TEAL)
    surround(side, [(.184,.494),(.18,.467),(.164,.45),(.143,.446)], COPPER, ALLOY)
    surround(side, [(.486,.57),(.702,.599),(1.728,.619),(2.109,.571),
                    (2.269,.526)], 'aac3b6', GLASS)
    surround(side, [(2.276,.451),(2.221,.453),(2.179,.487),(2.172,.546),
                    (2.206,.593),(2.25,.601),(2.326,.553)], BRONZE, ALLOY)
    surround(side, [(2.212,.461),(2.195,.442),(2.166,.441),(2.158,.566)], BRASS, ALLOY)
    with place((3.029*side,0,11.336)):
        loft(.54,1.042,[(2.30,.592),(2.322,.656),(2.372,.686),
                       (2.729,.678),(2.816,.552)],IVORY,n=7,caps=True)
        loft(.54,1.042,[(2.299,.648),(2.342,.69),(2.45,.687),
                       (2.473,.667)],TEAL,n=7)
    for j in (0,1,2):
        a = j*pi*.25
        with place((side*3.569,0,10.294),yaw(-side*a)):
            tube([(0,.482,-.582),(0,.776,-.607),(0,1.729,-.626),
                  (0,2.092,-.582),(0,2.193,-.562)], .031,BRONZE,ALLOY,8)
            tube([(0,.482,-.554),(0,1.728,-.589),(0,2.177,-.529)], .012,BRASS,ALLOY,6)
    for z in (11.086,12.34):
        for r,thickness,c,mat in ((.602,.039,TEAL,ENAMEL),(.563,.012,BRASS,ALLOY)):
            tube([(side*(3.569+f),y,z) for y,f in ((.491,r-.022),(.719,r),
                  (1.723,r+.023),(2.095,r-.034),(2.206,r-.053))],thickness,c,mat,8)
        for y in (.554,2.132):
            with place((side*4.136,y,z)):
                table(O,(.124,.068,.106),BRASS,ALLOY,.023,.009)
    # The forward buttress closes the airlock's leaf pocket. The inner side
    # and rear opening are the continuous vestibule wall and hall arch.
    box((side*2.154,1.155,9.809),(.622,2.308,.288),IVORY,ENAMEL,.018)
    box((side*2.454,1.155,9.799),(.115,2.308,.35),TEAL,ENAMEL,.021)
    box((side*2.424,1.155,9.973),(.061,2.268,.06),BRASS,ALLOY,.014)
    box((side*1.874,1.156,11.362),(.087,2.308,3.003),TEAL,ENAMEL,.013)
    # Close the roof where the front fillet meets the inner partition.
    table((side*2.249,2.338,10.548),(.801,.117,1.41),IVORY,ENAMEL,.037,.014)


def room(side):
    # Walking floor meets the hall at z=13. The brass inlay sits just above it.
    columns = 2
    dx = 1.085
    for i in range(columns):
        for j in range(3):
            x = (1.84+(i+.5)*dx)*side
            z = 10.4+j*1.04
            table((x,-.01,z),(dx-.011,.031,1.031),
                  shade('46545f',.976+.044*((i+j)%2)),FLOOR,.048,.006)
            for sx in (-1,1):
                for sz in (-1,1):
                    rivet((x+sx*.471,.006,z+sz*.446),.012,'a07852',Y)
    box((side*3.991,-.006,11.408),(.17,.018,2.687),'324353',FLOOR,0)
    box((side*2.926,.002,12.958),(2.165,.005,.083),NAVY,ALLOY,.002)
    for x in (2.45,3.47):
        box((side*x,.008,11.792),(.021,.007,2.404),BRASS,ALLOY,.003)
    box((side*2.96,.008,10.589),(1.04,.007,.021),BRASS,ALLOY,.003)
    for z in (10.528,11.507,12.49):
        with place((1.917*side,1.174,z),yaw(side*pi*.5)):
            plate(O,(.962,2.108,.062),IVORY,ENAMEL,.091,.013)
            for dx in (-.393,.393):
                for y in (-.958,.958):
                    rivet((dx,y,.032),.013)
    for y,w,h in ((.105,.081,.196),(.209,.057,.024),(2.165,.069,.113)):
        box((side*1.955,y,11.344),(w,h,2.842),TEAL if h>.1 else BRASS,ALLOY,.009)
    for x in (2.322,3.671):
        box((side*x,2.262,11.324),(.111,.079,2.899),TEAL,ENAMEL,.024)
        box((side*x,2.222,11.324),(.048,.024,2.901),BRASS,ALLOY,.009)
    for z in (10.181,11.174,12.239):
        box((side*3.,2.267,z),(2.062,.068,.08),TEAL,ENAMEL,.015)
    with place((side*2.966,2.256,11.928),pitch(pi*.5)):
        plate(O,(.921,.511,.077),BRASS,ALLOY,.189,.014)
        plate((0,0,.047),(.837,.428,.055),NAVY,ALLOY,.162,.011)
        plate((0,0,.076),(.761,.345,.048),HONEY,LIGHT,.128,.014)
        for x in (-.229,.229):
            box((x,0,.099),(.021,.414,.018),COPPER,ALLOY,.006)
    with place((side*2.176,1.541,9.963)):
        star(O,.123)


def scale_ring(r, width, ink, mat=LIT, n=48):
    points = [(r*cos(tau*i/n),r*sin(tau*i/n)) for i in range(n)]
    stroke(points+[points[0]],width,ink,mat)


def radar():
    """Range graticule for the live traffic and sweep drawn by the station."""
    with place((3.29,1.065,10.265)):
        with place(O,pitch(pi*.5)):
            turn(O,[(-.349,.19),(-.311,.237),(-.207,.271),(-.111,.3),
                    (-.046,.297),(-.016,.273)],TEAL,ENAMEL,40)
            turn(O,[(-.133,.297),(-.121,.309),(-.103,.309),(-.098,.3)],COPPER,ALLOY,40,False)
            turn(O,[(-.053,.289),(-.036,.302),(-.014,.301),(-.007,.29),
                    (.005,.285),(.005,.258),(-.006,.25)],BRASS,ALLOY,48,False)
            turn(O,[(-.018,.263),(-.004,.26),(.016,.254),(.017,.247),
                    (.015,.239),(-.006,.236)],NAVY,ALLOY,48,False)
        disc((0,0,0),.241,'092e31',LIT,.012,48)
        with place((0,0,.002)):
            for j in range(1,5):
                scale_ring(.054*j,.0018 if j<4 else .003,'45987d')
            for j in range(48):
                with place(O,roll(tau*j/48)):
                    if j%6==0:
                        stroke([(.013,0),(.213,0)],.0015,'347769',LIT)
                    width = .006 if j%3==0 else .002
                    stroke([(.214,0),(.232 if j%3==0 else .222,0)],width,'7cc5a6',LIT)
                    if j%12==0:
                        stroke([(.229,-.012),(.209,0),(.229,.012)],.004,HONEY,LIT)
                    if j%4==0:
                        rivet((.273,0,.006),.01,BRONZE,Z)
            disc((0,0,.002),.007,MINT,LIGHT,.002,10)
        for side in (-1,1):
            x = side*.219
            plate((x,-.224,-.201),(.112,.192,.154),TEAL,ENAMEL,.04,.011)
            box((x,-.302,-.176),(.184,.031,.254),COPPER,ALLOY,.009)


def port_chart():
    """A measured engraving of the pad, both lanterns, hall and adjoining wings."""
    with place((1.967,1.267,11.338),yaw(pi*.5)):
        plate(O,(1.516,1.242,.082),TEAL,ENAMEL,.14,.018)
        rim((0,0,.066),1.362,1.09,.081,.041,.042,BRASS,ALLOY,.009,5)
        plate((0,0,.048),(1.381,1.108,.023),INDIGO,ENAMEL,.086,.008)
        for i in range(-5,6):
            box((i*.116,0,.061),(.0018,.962,.0016),'396575',ENAMEL,0)
        for i in range(-4,5):
            box((0,i*.116,.061),(1.292,.0018,.0016),'396575',ENAMEL,0)
        with place((0,-.249,.064)):
            def drawing(points, color=PAPER, width=.006):
                stroke([(.025*x,.025*z) for x,z in points],width,color,LIT)
            for r in (.216,.196):
                scale_ring(r,.005,'edba6b')
            for x in (-11.85,11.85):
                with place((x*.025,0,0)):
                    scale_ring(.035,.008,MINT,LIT,16)
                    scale_ring(.017,.003,MINT,LIT,16)
                j = 1 if x>0 else -1
                for z in (-.71,.71):
                    drawing([(8.6*j,z),(10.53*j,z)])
            drawing([(-4.,8.12),(-4.,15.35),(-15.8,15.35),(-15.8,28.32),
                     (-10.31,28.32),(-10.31,22.36),(-4.,22.36),(-4.,26.52),
                     (4.,26.52),(4.,21.32),(13.88,21.32),(13.88,13.68),
                     (4.,13.68),(4.,8.12),(-4.,8.12)])
            drawing([(-13.78,22.36),(-15.8,22.36)])
            drawing([(-11.52,22.36),(-10.31,22.36)])
            drawing([(-4,13),(4,13)])
            drawing([(-4,20.72),(4,20.72)])
            drawing([(4,13.68),(4,21.32)])
            drawing([(-13,18.86),(0,18.86),(0,9.2)],MINT,.004)
            for z in (-3,0,3):
                drawing([(-1.7,z-1),(0,z),(1.7,z-1)],MINT,.007)
            for x in (-1,1):
                for z in (3.8,-3.8):
                    with place((x*.092,z*.025,0)):
                        scale_ring(.008,.003,IVORY,LIT,10)
            drawing([(10,17.32),(18,17.32),(20.65,19.97)],MINT,.003)
            drawing([(-10.,25),(-17.014,25.),(-19.287,27.3)],MINT,.003)
            with place((.544,.194,0)):
                scale_ring(.061,.004,PAPER,LIT,24)
                stroke([(-.033,-.032),(0,.042),(.033,-.032),(0,-.021),
                        (-.033,-.032)],.005,HONEY,LIT)
            for i in range(20):
                x = -.592+i*.063
                stroke([(x,.753),(x,.742 if i%4 else .733)],.004,PAPER,LIT)
        for sx in (-1,1):
            for sy in (-1,1):
                rivet((.674*sx,.532*sy,.068),.015,BRONZE)


def communications():
    """Sloping instrument board and a real bezel for the harbour readout."""
    with place((2.645,.997,10.299)):
        plate((0,0,-.127),(.58,.396,.205),TEAL,ENAMEL,.072,.019)
        plate((0,0,-.024),(.566,.368,.036),BRASS,ALLOY,.065,.007)
        plate((0,0,-.007),(.503,.286,.014),'102026',ENAMEL,.041,.006)
        rim((0,0,.009),.489,.265,.038,.012,.017,NAVY,ALLOY,.004)
        for i in range(4):
            rivet((.26*(1 if i%2 else -1),.149*(1 if i//2 else -1),-.002),.01,BRONZE)
        box((0,-.23,-.116),(.368,.104,.162),NAVY,ALLOY,.013)
    # The positive-Z edge of this panel slopes down towards the observer.
    with place((3.013,.797,10.539),pitch(.157)):
        table(O,(1.363,.068,.359),BRASS,ALLOY,.064,.013)
        table((0,.024,0),(1.321,.053,.334),NAVY,ALLOY,.046,.011)
        for j in range(4):
            x = -.492+j*.125
            for i in range(3):
                z = (i-1)*.084
                table((x,.054,z),(.097,.018,.056),TEAL,ENAMEL,.012,.004,2)
                table((x,.07,z),(.079,.019,.037),
                      HONEY if i==j else 'a87947',LIT if i==j else ALLOY,.009,.003,2)
        for j in range(3):
            x = .114+j*.171
            turn((x,.052,-.025),[(0,.067),(.013,.069),(.019,.065)],BRASS,ALLOY,16)
            turn((x,.071,-.025),[(0,.052),(.047,.05),(.054,.043)],TEAL,ENAMEL,14)
            with place((x,.126,-.025),yaw(.348-j*.91)):
                box((0,0,-.019),(.007,.004,.034),HONEY,LIT,.001)
            for s in (-1,0,1):
                box((x+s*.029,.056,.094),(.018,.007,.017),MINT,LIT,.003)
        for s in (-1,1):
            for t in (-1,1):
                rivet((s*.624,.052,t*.117),.008,BRASS,Y)


def radio(p):
    """Sideband receiver with a small brass speaking grille and cloth cord."""
    with place(p):
        turn(O,[(0,.087),(.012,.092),(.026,.078),(.046,.036),(.076,.021)],BRASS,ALLOY,16)
        tube([(0,.072,0),(.008,.166,.001),(.011,.219,.041),(.011,.259,.08)],.015,TEAL,ALLOY,8)
        with place((.011,.316,.103),pitch(-.16)):
            plate(O,(.124,.188,.091),BRASS,ALLOY,.056,.012)
            plate((0,0,.048),(.098,.161,.025),DARK,ALLOY,.048,.009)
            for i in range(-3,4):
                plate((0,.018*i,.061),(.091-.004*abs(i),.009,.008),COPPER,ALLOY,.004,.002,2)
        tube([(-.046,.021,.031),(-.103,.013,.09),(-.153,.013,.032),(-.149,.013,-.144),
              (-.184,.016,-.214)],.008,DARK,CANVAS,6)


def chart_roll(p, d):
    with place(p,yaw(d)), place(O,roll(pi*.5)):
        turn(O,[(-.187,.029),(.181,.029)],PAPER,CANVAS,12)
        for s in (-1,1):
            turn((0,.115*s,0),[(-.012,.031),(.013,.031)],'a96643',CANVAS,12)
            cyl((0,s*.18,0),(0,s*.193,0),.019,WALNUT,WOOD,10)


def office():
    room(1)
    # Brass-footed writing cabinet. Its screens are kept low for sight of
    # the apron from the entrance, with no console across the return aisle.
    with place((3.018,0,10.346)):
        table((0,.064,0),(1.734,.108,.703),NAVY,ALLOY,.11,.015)
        table((0,.112,0),(1.67,.042,.687),BRASS,ALLOY,.092,.008)
        table((0,.401,0),(1.666,.562,.659),TEAL,ENAMEL,.079,.011)
        table((0,.693,0),(1.84,.068,.78),BRASS,ALLOY,.111,.013)
        table((0,.738,0),(1.888,.053,.805),WALNUT,WOOD,.107,.012)
        plate((0,.408,.33),(1.519,.455,.052),NAVY,ALLOY,.064,.012)
        for s in (-1,1):
            for i in range(3):
                y = .269+.137*i
                plate((s*.528,y,.366),(.397,.118,.034),WALNUT,WOOD,.024,.009)
                plate((s*.528,y,.394),(.113,.025,.024),BRASS,ALLOY,.009,.005)
        star((0,.419,.36),.119)
        for s in (-1,1):
            for j in range(5):
                box((s*.232,.28+j*.061,.357),(.112,.013,.015),BRASS,ALLOY,.004)
        box((0,.153,.351),(.515,.021,.024),HONEY,LIT,.004)
    radar()
    communications()
    radio((3.805,.765,10.254))
    cup((2.243,.765,10.557))
    port_chart()
    with place((2.066,.803,11.338),yaw(pi*.5)):
        table((0,0,0),(1.41,.047,.232),BRASS,ALLOY,.048,.011)
        table((0,.033,0),(1.442,.046,.252),WALNUT,WOOD,.052,.011)
        chart_roll((.354,.085,.016),.192)
        chart_roll((-.362,.085,-.012),-.087)
        chart_roll((-.421,.114,.018),.126)
    with place((1.974,1.743,12.345),yaw(pi*.5)):
        sconce(O)
    # Closed chart case tucked beside the writing surface.
    with place((2.059,.349,11.338),yaw(pi*.5)):
        plate(O,(1.281,.582,.215),TEAL,ENAMEL,.072,.009)
        for s in (-1,1):
            plate((s*.294,.014,.122),(.539,.474,.043),WALNUT,WOOD,.052)
            rivet((s*.103,.094,.146),.029,BRASS)


def blossom(p, size, angled, c):
    """Six translucent-looking petals curl away from the warm pollen bulb."""
    m = meshes[LEAF]
    with place(p,yaw(angled)), place(O,pitch(.697)):
        for i in range(6):
            with place(O,yaw(i*tau/6)):
                last = []
                for j in range(5):
                    t = j*.25
                    w = (.096,.27,.367,.411,.158)[j]
                    row = []
                    for s in (-1,0,1):
                        y = .406*t*t-.081*sin(pi*t)+.085*abs(s)
                        pt = (size*w*s,size*y,t*size)
                        color = shade(c,.71+.24*t+.084*abs(s))
                        n = norm((-.22*s,1,-.86*t))
                        row.append(m.vertex(pt,n,color,t,s*.5+.5))
                    if last:
                        m.connect(last,row)
                    last = row
        ell((0,size*.11,0),(size*.261,size*.236,size*.261),HONEY,LIGHT,8,4)
        for j in range(5):
            a = tau*j/5
            tip = (.076*cos(a)*size,.384*size,.076*sin(a)*size)
            ell(tip,(.057*size,.066*size,.051*size),'f1bf69',LEAF,5,3)


def lily(p, seed, size, color, glow=False):
    """A rosette of sword leaves. Each midrib continues through the folded blade."""
    rng = Random(seed)
    leaf = meshes[LEAF]
    with place(p,yaw(rng.uniform(0,tau))):
        for j in range(14):
            a = j*2.4
            radius = (.68+.22*cos(j))*size
            length = (1.32+.52*sin(j*7.1))*size if j<9 else (.94+.081*(j-9))*size
            green = rng.choice(('28674e','439163','719641','8fbc54','34816d','427345'))
            with place(O,yaw(a)):
                last = []
                for i in range(6):
                    t = i*.2
                    w = (.017,.113,.136,.123,.067,.002)[i]*size
                    row = []
                    for s in (-1,0,1):
                        d = radius*sin(1.424*t)
                        y = length*(.76*t+.21*sin(t*pi))-.31*radius*t*t
                        n = norm((-.46*s,1,-1.72+2.63*t))
                        col = shade(green,(.83+.17*t)*(1.16 if not s else .88))
                        row.append(leaf.vertex((w*s,y+w*.23*abs(s),d),n,col,t,.5*s+.5))
                    if last:
                        leaf.connect(last,row)
                    last = row
        for j in range(4):
            with place(O,yaw(j*tau/4)):
                root = (0,0,0)
                h = size*rng.uniform(.92,1.451)
                head = (size*.09,h,size*rng.uniform(.38,.569))
                tube([root,(0,h*.417,size*.09),(.06*size,h*.793,.257*size),head],
                     [.019*size,.018*size,.016*size,.014*size],'547539',LEAF,5)
                if j%2 and glow:
                    with place(head):
                        turn(O, [(0,.038),(.039,.055),(.082,.041),(.131,.006)],MINT,LIGHT,10)
                        turn(O, [(-.017,.014),(.006,.032),(.021,.052)],'628f4d',LEAF,10)
                        for k in range(5):
                            with place(O,yaw(tau*k/5)):
                                tube([(.027,0,0),(.056,.038,0),(.042,.079,0),(.011,.124,0)],
                                     [.007,.004,.003,.002],'8baa62',LEAF,4)
                elif j%2:
                    ell(head,(.019,.029,.018),color,LEAF,6,4)
                else:
                    blossom(head,size*.225,0,color)


def pot(p, r, c, hanging=False):
    with place(p):
        turn(O,[(0,r*.737),(.093*r,.801*r),(.644*r,.951*r),(.982*r,r)],c,POT,14)
        turn(O,[(.796*r,.966*r),(.832*r,1.044*r),(.973*r,1.044*r),(1.003*r,.964*r)],
             COPPER,ALLOY,16,False)
        turn(O,[(.953*r,.928*r),(.996*r,.93*r)],'40291b',WOOD,14)
        if hanging:
            turn(O,[(-.086*r,.433*r),(-.022*r,.801*r),(.13*r,.829*r)],BRASS,ALLOY,12)
            for j in range(3):
                with place(O,yaw(j*tau/3)):
                    tube([(.529*r,-.031*r,0),(1.03*r,.821*r,0),(0,2.263-p[1],0)],
                         .0056,BRASS,ALLOY,5)
            turn((0,2.264-p[1],0),[(-.032,.029),(0,.045),(.045,.059)],COPPER,ALLOY)
    return add(p,(0,r,0))


def notebook():
    """Open botanical sketchbook, pencil and a folded seed packet."""
    with place((-2.466,.661,10.468),yaw(-.471)):
        table((0,.007,0),(.424,.014,.285),'713426',CANVAS,.024,.004)
        for s in (-1,1):
            with place((.005*s,.015,0),roll(.049*s)):
                table((s*.101,.01,0),(.198,.021,.263),PAPER,CANVAS,.012,.003)
                with place((s*.1,.022,.002),pitch(-pi*.5)):
                    if s<0:
                        for j in range(7):
                            if j==3:
                                continue
                            stroke([(-.059,.08-.027*j),(.062-j*.003,.08-.027*j)],.002,'836742',CANVAS)
                        stroke([(-.062,.103),(.05,.103)],.006,'39604c',CANVAS)
                        for i in range(3):
                            disc((.04*i-.05,-.009,.001),.011,('cf9345','9baa54','48754c')[i],LEAF,.002,9)
                    else:
                        stroke([(-.019,-.092),(.004,-.035),(.009,.024),(-.002,.075)],.003,TEAL,CANVAS)
                        for j in range(4):
                            for k in (-1,1):
                                with place((.017*k,-.064+.029*j,0),roll(-k*.745)):
                                    ell(O,(.009,.023,.0014),('699651','648444')[j%2],LEAF,7,3)
                        for j in range(6):
                            with place((0,.077,.001),roll(tau*j/6)):
                                ell((0,.017,0),(.009,.018,.0016),'a8553e',LEAF,6,3)
                        disc((0,.077,.003),.01,'dea14c',POT,.002,8)
        with place((-.177,.033,.022),pitch(-pi*.55)):
            turn(O,[(-.102,.004),(-.083,.007),(.093,.007)],'b97638',WOOD,6)
            turn(O,[(.092,.008),(.11,.007)],COPPER,ALLOY,8)
            turn(O,[(-.119,.001),(-.099,.005)],DARK,ALLOY,6)
        for z in (-.095,-.061,-.027,.008,.042,.077,.111):
            hoop((0,.028,z),.013,.002,BRASS,ALLOY,8,4)


def watering_can():
    with place((-3.332,.018,10.421),yaw(.35)):
        turn(O,[(0,.099),(.021,.125),(.185,.114),(.203,.091),
                (.235,.066),(.246,.066)],BLUE,ENAMEL)
        turn(O,[(.011,.119),(.017,.129),(.029,.128),(.034,.121)],COPPER,ALLOY,16,False)
        tube([(-.091,.046,0),(-.17,.061,0),(-.224,.126,0),(-.223,.197,0),
              (-.176,.219,0),(-.091,.195,0)],.012,BRASS,ALLOY,7)
        tube([(.089,.04,0),(.163,.084,0),(.26,.23,0),(.315,.283,0)],
             [.039,.026,.014,.018],BLUE,ENAMEL,9)
        with place((.317,.286,0),roll(-.88)):
            turn(O,[(-.019,.023),(.016,.061),(.024,.063),(.031,.052)],BRASS,ALLOY,12)
        star((0,.113,.119),.044,False)


def seed_shelf():
    with place((-1.974,0,11.491),yaw(-pi*.5)):
        plate((0,1.525,0),(1.771,.841,.084),TEAL,ENAMEL,.108,.012)
        plate((0,1.536,.041),(1.657,.732,.044),WALNUT,WOOD,.073,.01)
        table((0,1.325,.113),(1.852,.065,.224),BRASS,ALLOY,.046,.011)
        table((0,1.355,.123),(1.877,.045,.247),WALNUT,WOOD,.054,.011)
        table((0,1.891,.126),(1.834,.072,.245),TEAL,ENAMEL,.062,.011)
        table((0,1.847,.146),(1.51,.021,.09),HONEY,LIGHT,.031,.006)
        for j in range(8):
            x = (j-3.5)*.211
            h = (.185,.264,.21)[j%3]
            with place((x,1.378,.145)):
                if j%3==1:
                    turn(O,[(0,.05),(.131,.066),(.157,.059)],IVORY,POT)
                    lily((0,.15,0),249+j,.117,'f7cb92')
                else:
                    turn(O,[(0,.057),(.018,.064),(h-.027,.063),(h,.056)],
                         ('b96739','55896b','618f71','c5914d')[j%4], POT,12)
                    turn(O,[(h,.066),(h+.021,.066),(h+.026,.054)],BRASS,ALLOY,12)
                    plate((0,h*.47,.062),(.079,.059,.008),PAPER,CANVAS,.009,.002)
                    with place((0,h*.47,.069),roll(.6)):
                        ell(O,(.011,.022,.003),TEAL,LEAF,6,3)


def garden():
    room(-1)
    with place((-2.323,0,11.436),yaw(-pi*.5)):
        seat(1.127,'387067')
    seed_shelf()
    with place((-2.466,0,10.468)):
        turn(O,[(.004,.177),(.021,.188),(.052,.062),(.566,.035),(.592,.147)],BRASS,ALLOY)
        table((0,.603,0),(.627,.043,.578),BRASS,ALLOY,.109,.01)
        table((0,.638,0),(.601,.046,.564),WALNUT,WOOD,.095,.013)
    notebook()
    with place((-3.059,0,10.018)):
        table((0,.191,0),(.989,.371,.411),TEAL,ENAMEL,.103,.016)
        table((0,.368,0),(1.031,.064,.427),BRASS,ALLOY,.109,.013)
        table((0,.395,0),(.97,.026,.393),'513524',WOOD,.064,.006)
        lily((-.249,.401,0),86,.312,'ffeecc',True)
        lily((.205,.401,0),87,.243,'ff9898',True)
    # Stagger foliage around the seated sightline at z=11.436. Tall leaves
    # frame either side, with the low window box below the passenger's eyes.
    with place((-3.825,0,11.391),yaw(pi*.5)):
        table((0,.206,0),(1.626,.385,.355),WALNUT,WOOD,.126,.021)
        table((0,.385,0),(1.669,.067,.376),BRASS,ALLOY,.133,.011)
        table((0,.419,0),(1.583,.02,.315),'54351f',WOOD,.125,.007)
        for j in range(5):
            lily(((j-2)*.31,.423,0),181+j,.204 if j in (0,4) else .157,
                 ('faecd4','e796ae','ffb65a','f0ac6e','f3eccd')[j],j in (0,4))
        for j in (-1,1):
            star((j*.49,.224,.179),.061,False)
    root = pot((-3.731,.011,10.352),.239,IVORY)
    tube([root,(-3.749,.53,10.339),(-3.689,.901,10.361),(-3.706,1.16,10.331)],
         [.041,.029,.024,.017],WALNUT,WOOD)
    foliage((-3.69,.864,10.338),.65,.22,483,True)
    foliage((-3.727,.238,10.33),.247,.176,246,False)
    for i,p in enumerate(((-2.612,1.699,10.096),(-3.718,1.757,10.683),
                          (-3.736,1.542,12.123))):
        r = (.142,.118,.134)[i]
        plant = pot(p,r,(TEAL,BRONZE,IVORY)[i],True)
        lily(plant,621+i,.211,('f2ab83','baa0ee','fff2b4')[i],True)
        with place(plant,yaw((-.281,1.111,2.07)[i])):
            foliage(O,.556,r+.055,526+i,False,True)
    root = pot((-3.782,.009,12.352),.178,BLUE)
    lily(root,145,.34,'f6c7ab',True)
    # Watering can, terracotta cutting trays and an under-shelf grow light.
    watering_can()
    for j in range(2):
        p = pot((-2.137,.013,12.26+.226*j),.101,'c37149')
        lily(p,37+j,.187,'efeee6')
    with place((-1.981,1.56,10.287),yaw(-pi*.5)):
        sconce(O)
