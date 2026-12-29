# SPDX-License-Identifier: GPL-3.0-or-later
"""Pier joinery, Lantern brasswork and a clear centre aisle to the sample tray."""
from joinery_mill import *
from west import workshop, fittings
from outer.watch import _atlas


def inlay(p,w,d,color,finish=CANVAS,edge=0.):
    """Only the upper faces are visible in the closed room."""
    m = meshes[finish]
    u,v = rr(0,1),rr(0,1)
    corners = ((-1,-1), (1,-1), (1,1), (-1,1))
    def row(delta,y,tone):
        result = []
        for i,j in corners:
            x,z = i*(w*.5-delta), j*(d*.5-delta)
            result.append(m.vertex(add(p,(x,y,z)), Y, tone,x*.34+u,z*.64+v))
        return result
    panel = row(edge,0,color)
    m.quad(*panel)
    if edge:
        lip = row(0,-edge,shade(color,.579))
        m.connect(panel+panel[:1], lip+lip[:1])


def boards():
    board((0,-.059,0),(7.54,.106,8.48),DARK)
    # Alternating stagger keeps adjacent seams out of line.
    for i in range(35):
        z = (i-17)*.24
        cuts = [-3.76, -2.9+1.6*((i*.618)%1), .34+1.8*((i*.618)%1), 3.76]
        for l, r in zip(cuts, cuts[1:]):
            inlay(((l+r)/2,0,z),r-l-.004,.235,
                  choose(['aa6641','a76343','b46c49','c38455','ae6846']), WOOD, .004)
            for end in (l+.048,r-.048):
                inlay((end,.001,z),.012,.013,DARK,ALLOY)
    # A woven runner with graduated braid, cut fringe and inlaid compass.
    with place((-.972,.006,1.029)):
        board(O,(1.69,.011,4.501),WHITE,TRADE,.004)
        for s in SIDES:
            for u,t,c in ((.803,.031,CREAM),(.759,.018,OCHRE),(.665,.018,GOLD),(.622,.011,CREAM)):
                inlay((s*u,.007,0),t,4.44,c)
            for j in range(26):
                with place((s*.714,.007,(j-12.5)*.165),yaw(pi*.25)):
                    inlay(O,.046,.046,CREAM if j%2 else HONEY)
            for j in range(40):
                inlay(((j-19.5)*.041,0,2.277*s),.023,rr(.064,.091),CREAM)
            for j in range(3):
                inlay((0,.007,s*(2.196-.045*j)),1.519,.022,CREAM if j%2 else GOLD)
        with place((0,.009,.46),pitch(-pi/2)):
            for r,w in ((.462,.024),(.402,.013)):
                crescent(O,r,w,CREAM,CANVAS,n=42)
            windrose((0,0,.002),.395,CANVAS)


def lining(width):
    board((0,.404,-.029),(width,.836,.081),DARK)
    n = round(width/.26)
    for i in range(n):
        x = ((i+.5)/n-.5)*width
        # These are painted panels in a continuous backing, with no visible ends.
        tone = shade(WHITE,rr(.79,1.))
        face((x,.412,.052),width/n-.007,.726,tone,LOCAL)
    for y, h, d, c, mat in ((.089,.173,.136,BARK,WOOD),(.182,.032,.123,TEAK,WOOD),
                             (.732,.026,.101,BRASS,ALLOY),(.78,.069,.131,OAK,WOOD),
                             (.827,.042,.17,TEAK,WOOD),(2.611,.143,.153,DARK,WOOD),
                             (2.511,.061,.119,TEAK,WOOD),(2.464,.019,.089,GOLD,ALLOY)):
        board((0,y,.025),(width,h,d),c,mat,.009)


def sash():
    # The bright background and muntins are separate. Sun can pass through
    # the openings in the offline bake. No live capture or other viewport.
    with place((0,1.644,.04)):
        face(O,2.527,1.582,WHITE,GLASS)
        rim((0,0,.077),2.41,1.502,(.362,.362,.025,.025),.087,.128,OAK,WOOD,.013,4)
        rim((0,0,.086),2.404,1.491,(.36,.36,.02,.02),.017,.017,GOLD,ALLOY,.005,4)
        for i in [-2,-1,0,1,2]:
            board((i*.408,0,.039),(.038 if i%2 else .064,1.52,.048),CREAM,ENAMEL,.005)
        board((0,.312,.041),(2.396,.046,.059),CREAM,ENAMEL,.006)
        for i in range(-3,3):
            for s in SIDES:
                beam(((i+.5)*.408,.342,.054),((i+.5+.48*s)*.408,.727,.054),
                     .018,.026,GOLD,ALLOY,0.)
        board((0,-.769,.079),(2.63,.061,.297),TEAK,WOOD,.012)
        for s in SIDES:
            # Gathered curtains taper to a tied waist, flaring below.
            for j in range(5):
                x = s*(1.446-.107*j)
                xx = s*(1.364-.047*j)
                mesh = meshes[TRADE if j!=1 else CANVAS]
                old = []
                for y, t, z, col in ((.814,0,.156,.92),(.51,.18,.216,1.),(-.24,1.,.198,.61),
                                      (-.34,.84,.213,.87),(-.845,.4,.233,.84)):
                    row = []
                    for i in range(5):
                        u = i*.25
                        px = x*(1-t)+xx*t+(u-.5)*(.136-.077*t)
                        n = norm(((u-.5)*2.4,.04,.78))
                        row.append(mesh.vertex((px,y,z+.047*sin(pi*u)),n,
                                               shade(WHITE if j!=1 else CREAM,col),u,y))
                    if old:mesh.connect(old,row)
                    old=row
            board((1.266*s,-.245,.24),(.309,.068,.086),BRASS,ALLOY,.014)
            village.diamond((1.257*s,-.24,.291),.071,HONEY,LIT)


def flanks():
    for s in SIDES:
        with place((-3.75*s,0,.52),yaw(s*pi/2)):
            for z1,z2 in ((-4.744,-1.23),(1.23,3.701)):
                # The left wall's local +X points along -Z.
                x = (z1+z2)*(-.5 if s>0 else .5)
                board((x,1.412,-.044),(z2-z1,2.848,.093),CREAM,PLAIN)
            board((0,2.59,-.048),(2.49,.382,.098),CREAM,PLAIN)
            board((0,.426,-.048),(2.49,.852,.098),BARK,WOOD)
            sash()
            with place((.52*s,0,0)):
                lining(8.4)
                for u in (-3.593,-1.106,2.197,3.869):
                    x=-s*u
                    board((x,1.389,.061),(.163,2.798,.18),BARK,WOOD,.018)
                    for h in (.18,.823,2.44):
                        board((x,h,.062),(.18,.066,.199),BRASS,ALLOY,.009)
                    if u in (-1.106,2.197):
                        fittings.sconce((x,1.807,.138))
                # Coat pegs below the fascia, with a workshop apron.
                with place((-s*3.025,0,.05)):
                    board((0,1.71,0),(1.307,.109,.108),TEAK,WOOD,.012)
                    for i in range(-2,3):
                        x=i*.251
                        cyl((x,1.702,.036),(x,1.759,.141),.024,BRASS,ALLOY,7)
                        ell((x,1.759,.139),(.037,.037,.037),GOLD,ALLOY,7,4)
                    if s>0:
                        tube([(-.128,1.444,.122),(0,1.783,.113),(.128,1.444,.122)],.022,TEAK,WOOD,6)
                        slab((0,1.294,.105),(.307,.33,.073),WHITE,TRADE,.06)
                        slab((0,.904,.117),(.504,.586,.076),WHITE,TRADE,.036)
                        board((0,1.167,.163),(.542,.045,.023),OCHRE,WOOD,.009)
                        slab((0,.9,.162),(.329,.158,.051),TEAK,WOOD,.029)
                        studs((0,.941,.187),.273,.023,.009)
                    else:
                        with place((0,1.481,.103),pitch(pi/2)):
                            turn(O,[(0,.34),(.059,.325),(.079,.183),(.19,.171),(.23,.122)],HONEY,CANVAS,20)
                            cuff((0,.104,0),.187,.036,CORAL,CANVAS,18)


def endcaps():
    for s in SIDES:
        with place((0,0,-4.2*s),yaw(0 if s==1 else pi)):
            board((0,1.41,-.087),(7.608,2.848,.18),CREAM,PLAIN)
            m = meshes[PLAIN]
            m.tri(*[m.vertex(p,Z,CREAM,p[0],p[1]) for p in
                    ((-3.83,2.76,0),(3.83,2.76,0),(0,3.948,0))])
            lining(7.59)
            for j in SIDES:
                board((j*3.522,1.42,.082),(.183,2.84,.182),OAK,WOOD,.008)
                beam((j*3.502,1.878,.091),(j*2.797,2.632,.091),.134,.128,BARK)
            if s==1:
                # Glazed windmill hub behind the work station.
                with place((0,2.09,.168)):
                    disc(O,1.158,DARK,WOOD,.148,48)
                    with place((0,0,.021),pitch(pi*.5)):
                        band(1.095,.014,.078,.095,BRASS,ALLOY,40)
                        hoop(O,1.015,.025,GOLD,ALLOY,40,5)
                    disc((0,0,.013),1.015,WHITE,GLASS,.011,48)
                    for j in range(16):
                        with place((0,0,.037),roll(j*pi/8)):
                            board((0,.899,0),(.025,.248,.048),TEAK,WOOD,.004)
                            if j%4==0:
                                board((0,.404,0),(.04,.81,.032),OAK,WOOD,.005)
                    with place((0,0,.042),pitch(pi*.5)):
                        hoop(O,.773,.028,OAK,WOOD,36,6)
                        hoop(O,.746,.009,GOLD,ALLOY,36,5)
                    disc((0,0,.082),.118,BRASS,ALLOY,.067,16)
                    star((0,0,.084),.084)
            else:
                with place((1.038,-.197,.135),village.uniform(1.312)):
                    village.orchard.portal(0,0,TEAL)
                # Matching five-sail emblem, two wayfinding lamps and a mat.
                disc((1.038,2.167,.144),.306,INK,ENAMEL,.144,28)
                crescent((1.038,2.167,.152),.296,.028,GOLD)
                windrose((1.038,2.167,.169),.265)
                for j in SIDES:
                    fittings.sconce((1.038+.744*j,1.264,.103))
                top((1.038,.016,.493),(1.37,.029,.754),TEAL,CANVAS,.042,.008)
                for j in range(8):
                    board((1.038,.031,.214+j*.081),(1.186,.006,.023),BRASS,CANVAS)
                # Inside face of the small shop window by the exit.
                with place((-1.692,1.396,.068)):
                    face(O,2.166,1.075,WHITE,GLASS)
                    rim((0,0,.074),2.141,1.073,.065,.079,.122,TEAK,WOOD,.015,3)
                    for j in [-1,0,1]:
                        board((.531*j,0,.039),(.048,1.114,.042),CREAM,ENAMEL,.006)
                    board((0,-.61,.119),(2.428,.102,.423),OAK,WOOD,.014)
                    for j in range(9):
                        x=(j-4)*.259
                        slab((x,.446,.116),(.261,.296,.089),WHITE if j%2 else CREAM,
                             TRADE if j%2 else CANVAS,(.011,.011,.128,.128),.008)
                    for i in [-1,1]:
                        pottery((.875*i,-.56,.149),.113,TEAL if i>0 else CORAL)
                        beam((.911*i,-.949,.029),(.911*i,-.671,.292),.069,.082,BRASS,ALLOY)


def ceiling():
    for s in SIDES:
        for i in range(15):
            x=(i+.5)*.252
            with place((x*s,3.91-x*.3,0),roll(-s*atan2(.3,1.))):
                board(O,(.273,.129,8.512),choose(['8e5434','914f37','a66546']),WOOD,.01)
        for x in (1.74,3.631):
            board((s*x,3.776-.3*x,0),(.178,.203,8.415),BARK,WOOD,.014)
    board((0,3.781,0),(.233,.256,8.456),DARK,WOOD,.018)
    for z in (-3.745,-1.106,2.197,3.868):
        for s in SIDES:
            beam((0,3.728,z),(s*3.72,2.614,z),.171,.183,TEAK)
    for s in SIDES:
        bell_lamp((s*1.12,2.032,-1.51),1.451,.878)
        # The aerial cable runs to both drop points.
        cyl((0,3.495,-1.51),(1.12*s,3.495,-1.51),.036,BRASS,ALLOY,8)
    cyl((0,3.493,-1.51),(0,3.743,-1.51),.072,DARK,WOOD,8)
    bell_lamp((0,2.664,1.164),1.037,1.27)


def braces(style):
    for z in (-1.106,2.197):
        with place((0,0,z)):
            for s in SIDES:
                if style=='terrace':
                    beam((s*3.602,1.982,0),(s*2.186,2.994,0),.11,.138,TEAK)
                    board((s*2.989,2.684,.012),(1.296,.117,.127),WHITE,LOCAL,.008)
                    studs((s*2.989,2.684,.082),1.,.041,.017)
                elif style=='estuary':
                    pts=[(s*(1.686+1.964*cos(i*.098)),1.901+1.217*sin(i*.098),0) for i in range(17)]
                    tube(pts,.079,WHITE,LOCAL,8)
                    tube([add(p,(0,0,.073)) for p in pts],.015,GOLD,ALLOY,5)
                    for j in (4,6,8,10,12):
                        x,y,_=pts[j]
                        cyl((x,y,0),(x,3.744-abs(x)*.3,0),.026,TEAK,WOOD,7)
                else:
                    beam((s*3.61,1.934,0),(s*2.966,2.776,0),.132,.146,WHITE,LOCAL)
                    beam((s*2.966,2.776,0),(s*.68,3.503,0),.126,.139,WHITE,LOCAL)
                    for k in range(4):
                        x=2.962-k*.436
                        with place((s*x,3.68-.3*x,.084),roll(pi/4)):
                            board(O,(.19,.19,.038),GOLD,ALLOY,.012)
                            board((0,0,.023),(.134,.134,.02),AQUA,LIT)


def cabinets():
    # The worktop is at 68 cm. Give the worker an actual raised tread.
    top((0,.069,-2.446),(2.274,.138,1.317),DARK,WOOD,.035)
    top((0,.158,-2.434),(2.195,.044,1.278),TEAK,WOOD,.032)
    for i in range(5):
        board((0,.181,-2.918+i*.241),(2.121,.003,.008),BARK)
    top((0,.294,-1.749),(2.405,.589,.648),INK,ENAMEL,.081)
    for i in range(18):
        board(((i-8.5)*.126,.33,-1.418),(.119,.473,.066),shade(WHITE,rr(.85,1.)),TRADE,.007)
    for h,b,d,c,m in ((.069,.13,.737,DARK,WOOD),(.142,.028,.751,BRASS,ALLOY),
                       (.526,.047,.731,GOLD,ALLOY),(.574,.049,.776,OAK,WOOD),
                       (.604,.029,.801,BRASS,ALLOY),(.644,.072,.81,TEAK,WOOD)):
        top((0,h,-1.749),(2.588,b,d),c,m,.065)
    for s in SIDES:
        studs((.549*s,.333,-1.383),.724,.277,.019)
        board((s*1.132,.32,-1.373),(.093,.46,.056),TEAK,WOOD,.009)
        with place((s*.701,.335,-1.371),roll(pi/4)):
            board(O,(.159,.159,.032),GOLD,ALLOY,.01)
            board((0,0,.017),(.117,.117,.021),TEAL,ENAMEL,.009)
            village.diamond((0,0,.028),.068,CREAM,LIT)
    disc((0,.342,-1.355),.227,INK,ENAMEL,.083,24)
    windrose((0,.342,-1.33),.193)
    crescent((0,.342,-1.328),.226,.021,GOLD)
    # The desk bell and the turquoise inlay identify the visitor's side.
    top((.137,.686,-1.736),(1.367,.012,.662),TEAL,CANVAS,.04,.004)
    for u in (-.507,.776):
        board((u,.693,-1.736),(.012,.002,.593),GOLD,CANVAS)
    with place((-.329,.692,-1.586)):
        cuff((0,.014,0),.132,.028,INK,ENAMEL,18)
        cuff((0,.038,0),.124,.023,GOLD,ALLOY,18)
        cuff((0,.061,0),.109,.026,MINT,LIGHT,18)
        turn(O,[(.074,.102),(.117,.091),(.146,.047),(.149,.024)],GOLD,ALLOY,18)
    with place((-.886,.681,-1.793),yaw(-.17)):
        _atlas(RED, True)
    tumbler((1.018,.681,-1.894),CREAM)
    for s in SIDES:
        with place((s*2.388,0,-2.921)):
            board((0,.211,0),(2.369,.423,2.115),BARK,WOOD,.017)
            for j in (-1,0,1):
                x=j*.742
                slab((x,.245,1.071),(.711,.292,.081),TEAK,WOOD,.061)
                slab((x,.231,1.123),(.588,.201,.03),OAK,WOOD,.045)
                for k in SIDES:
                    board((x+k*.089,.264,1.152),(.026,.048,.071),COPPER,ALLOY,.007)
                cyl((x-.131,.264,1.189),(x+.131,.264,1.189),.017,GOLD,ALLOY,8)
                studs((x,.233,1.139),.499,.106,.011)
            board((0,.43,0),(2.407,.062,2.177),TEAK,WOOD,.009)
            board((0,.392,1.098),(2.364,.033,.029),GOLD,ALLOY,.006)
            board((0,.465,-.03),(2.337,.008,2.061),INK,ENAMEL)
    with place((0,0,-3.844)):
        board((0,.403,0),(2.613,.821,.531),TEAK,WOOD,.02)
        board((0,.834,0),(2.716,.065,.593),BARK,WOOD,.009)
        for s in SIDES:
            for i in range(3):
                x=s*(.21+i*.405)
                board((x,.426,.27),(.387,.673,.074),WHITE,LOCAL,.01)
                rivet((x,.638,.307),.038)


def sundries():
    from west.lounge import seat
    from west.kitchen import kettle
    with place((3.313,0,.461),yaw(-pi/2)):
        seat(2.541, 'ae4943', False)
    with place((-3.377,0,.528),yaw(pi/2)):
        board((0,.257,0),(2.489,.518,.612),BARK,WOOD,.021)
        for j in range(9):
            board(((j-4)*.269,.252,.306),(.254,.407,.05),TEAK,WOOD,.012)
        board((0,.545,0),(2.575,.056,.676),OAK,WOOD,.012)
        for s in SIDES:
            pottery((s*1.011,.573,0),.155,TEAL if s>0 else CORAL)
        with place((0,.574,.014),yaw(.242)):
            kettle((.064,0,-.037))
            tumbler((-.319,0,.051),TEAL)
            tumbler((.437,0,.032),RED)
    # Low luggage locker under the pegs. Heavy binders lie flat.
    with place((-3.361,0,3.013),yaw(pi/2)):
        board((0,.27,0),(1.308,.55,.61),OAK,WOOD,.023)
        board((0,.549,0),(1.372,.063,.676),TEAK,WOOD,.014)
        for s in SIDES:
            workshop.drawers((s*.316,.064,.31),.624,3)
            with place((s*.33,.581,.048),yaw(.163*s)):
                _atlas(TEAL if s==1 else RED)
                if s<0:
                    with place((.044,.057,.036),yaw(-.33)):
                        _atlas(INDIGO)
    with place((3.38,0,3.048),yaw(-pi/2)):
        board((0,.273,0),(1.311,.546,.591),WHITE,LOCAL,.024)
        board((0,.56,0),(1.365,.05,.663),TEAK,WOOD,.013)
        for j in (-1,0,1):
            slab((.422*j,.273,.31),(.394,.42,.059),BARK,WOOD,.024)
            rivet((.422*j,.384,.339),.028)
        for s in SIDES:
            pottery((.434*s,.586,0),.134,TEAL if s>0 else RED)
        with place((-.043,.586,.045),yaw(-.27)):
            _atlas(INDIGO, True)


def plunger():
    cuff((0,.012,0),.018,.057,INK,ALLOY,9)
    cuff((0,.049,0),.043,.028,MINT,LIT,12)
