# SPDX-License-Identifier: GPL-3.0-or-later
"""Listening room. A level parquet floor leaves all sides of the piano accessible."""
from math import acos, cos, pi, sin, sqrt, tau

from foundry import (ALLOY, CANVAS, ENAMEL, LEAF, LIGHT, LIT, O, POT, WOOD, Y,
                     add, box, cyl, ell, hoop, meshes, norm, pitch, place, roll, shade,
                     tube, turn, yaw)
from hall.metalwork import arch, disc, plaque, stroke
from .auditorium import AFT, COVE, CURVE, FORWARD, INK, R, STEM
from .fittings import BRASS, COPPER, HONEY, IVORY, NAVY, TEAL, planter, rivet, star
from .lounge import WALNUT, case, cup, seat
from .profiles import plate, profile, table

PLUM, VELVET = '633950', '265a61'
ORCHID, OPAL = 'e5c4ff', 'ffebd2'
PORT, CENTER = -15.80,20.923
SOFAS = [(-21.59,21.76,pi,1.53),(-19.28,21.76,pi,1.53),
         (-17.00,21.76,pi,1.53),(-23.70,18.73,pi*.5,1.641),
         (-17.84,15.16,0.,1.506)]


def notes(at):
    """A pair of luminous beamed quavers over the entrance plaque."""
    with place(at):
        disc(O,.142,BRASS,ALLOY,.043)
        disc((0,0,.004),.127,PLUM,ENAMEL)
        with place((0,0,.009)):
            for s in (-1,1):
                x,y = s*.045,.011*s
                with place((x-.012,y-.056,0),roll(.337)):
                    ell(O,(.034,.022,.009),OPAL,LIGHT,10,4)
                box((x+.015,y+.009,0),(.011,.123,.011),OPAL,LIGHT,.002)
            stroke([(-.035,.049),(.068,.074)],.025,OPAL)


def twisted_post():
    """Three wire strands laid into the spun brass columns."""
    turn(O,[(.006,.099),(.097,.1),(.119,.087),(.141,.069),
            (.168,.066),(1.537,.066),(1.585,.093),(1.627,.094)],
         TEAL,ENAMEL,12)
    for y in (.083,.161,1.532,1.61):
        turn((0,y,0),[(-.026,.071),(-.019,.093),(.013,.093),(.029,.073)],
             COPPER,ALLOY,12,False)
        turn((0,y,0),[(-.013,.094),(.002,.094)],BRASS,ALLOY,12,False)
    for j in range(3):
        points = []
        for i in range(26):
            a = i*tau*2.5/25+j*tau/3
            points.append((.065*cos(a),.167+i*1.371/25,.065*sin(a)))
        tube(points,.012,BRASS if j else COPPER,ALLOY,5)


def portal():
    # A pair of deep, rolled surrounds meets in the pressure wall. The
    # former luggage pile has moved behind the departures display.
    with place((PORT,0,CENTER),yaw(pi*.5)):
        box((0,2.342,0),(2.91,.488,.219),TEAL,ENAMEL,.009)
        for s in (-1,1):
            box((1.282*s,1.211,0),(.323,2.422,.223),TEAL,ENAMEL,.007)
        for s in (-1,1):
            with place((0,0,.212*s),yaw(0 if s>0 else pi)):
                arch(O,2.24,2.096,.439,.213,False)
                for sign in (-1,1):
                    with place((1.244*sign,0,.017)):
                        twisted_post()
                    # The solid brass strands follow the spring of the arch.
                    for r in (.529,.582):
                        points = [(sign*(.681+r*cos(t*pi/28)),
                                   1.657+r*sin(t*pi/28),.009) for t in range(15)]
                        tube(points,.011,BRASS,ALLOY,5)
                    plate((1.245*sign,1.668,.044),(.151,.156,.061),INK,ENAMEL,.062,.012)
                    star((1.245*sign,1.668,.077),.061)
                plaque((0,2.264,.078),1.846,.329,INK)
                if s>0:
                    notes((-.688,2.264,.1))
                else:
                    with place((-.694,2.264,.095)):
                        disc(O,.133,BRASS)
                        disc((0,0,.004),.12,TEAL,ENAMEL)
                        with place((0,0,.011)):
                            # Head-on view of the Lantern lounge's compass.
                            star(O,.102)
                for x in (.622,.673,.724):
                    h = .077+abs(.673-x)*1.5
                    plate((x,2.264,.083),(.022,h,.019),ORCHID,LIGHT,.009,.003,2)
        table((0,.004,0),(2.232,.018,.536),INK,ALLOY,.05,.005)
        for sign in (-1,1):
            box((0,.013,sign*.228),(2.212,.007,.032),BRASS,ALLOY,.002)
        for i in range(-9,10):
            table((i*.11,.014,0),(.087,.007,.307),TEAL,ENAMEL,.017,.002,2)
            if i in (-8,-7,-5,-4,-3,-1,0,2,3,4,6,7,9):
                box((i*.11-.043,.018,-.071),(.052,.004,.171),BRASS,ALLOY,0)


def baggage():
    # The same four leather cases, now on a low slatted walnut rack.
    with place((-16.283,0,17.956),yaw(-pi*.5)):
        for x in (-.962,.962):
            table((x,.085,0),(.154,.166,.437),NAVY,ALLOY,.049,.012)
            table((x,.057,0),(.171,.023,.453),BRASS,ALLOY,.047,.007)
        table((0,.172,0),(2.168,.094,.486),COPPER,ALLOY,.055,.014)
        for k in (-1,0,1):
            table((0,.227,k*.148),(2.114,.039,.14),WALNUT,WOOD,.038,.008)
        for i,(x,w,a,c) in enumerate(((-.683,.51,.11,'9f5836'),
                                       (-.025,.615,-.11,'528084'),
                                       (.676,.448,.192,'b97b45'))):
            case((x,.249,0),(w,.289+i*.027,.314),a,c)
        case((-.012,.573,-.013),(.426,.333,.246),.183)


def planks():
    """Staggered rosewood boards clipped to the rounded end of the room."""
    m = meshes[WOOD]

    def bounds(z):
        delta = max(0.,FORWARD-z,z-AFT)
        left = STEM-sqrt(max(0.,R*R-delta*delta))
        right = -15.834
        if z<14.95:
            right = min(right,-14.68-2.36*acos((z-14.95)/.4)/pi)
        return left,right

    for j in range(40):
        depth = 7.81/40
        a = 14.55+depth*j+.003
        b = a+depth-.006
        x0,x1 = bounds(a)
        x2,x3 = bounds(b)
        cuts = [-25.+((j*7)%9)*.187+i*1.74 for i in range(7)]
        cuts = [x for x in cuts if max(x0,x2)+.19<x<min(x1,x3)-.19]
        prev = x0,x2
        for k,end in enumerate([(x,x) for x in cuts]+[(x1,x3)]):
            tint = shade('82533c',(.968,1.03,1.,.925,1.07,1.02,.966)[(j*3+k)%7])
            shift = sin(j*11.+k*14.)*4.
            row = [(prev[0]+.003,a),(prev[1]+.003,b),(end[1]-.003,b),(end[0]-.003,a)]
            m.quad(*[m.vertex((x,.004,z),Y,tint,x*.27+shift,z*1.245) for x,z in row])
            prev = end
    for d,w,c in ((.276,.031,BRASS),(.328,.012,COPPER),(.353,.008,BRASS)):
        tube([(x-u*d,.005,z-v*d) for x,z,u,v in CURVE[10:]],w*.5,c,ALLOY,5)


def marquetry():
    """Elliptic sunburst inlaid level with the floor beneath the instrument."""
    m = meshes[WOOD]
    with place((-20.8,0,16.677)):
        for j in range(32):
            a,b = j*pi/16,(j+1)*pi/16
            color = shade('683c2b', (1.15,.935,1.048,.907)[j%4])
            last = []
            for i in range(4):
                theta = a+(b-a)*i/3
                row = []
                for radius in (.184,1.):
                    p = (2.027*cos(theta)*radius,.006,1.618*sin(theta)*radius)
                    row.append(m.vertex(p,Y,color,i*.079+j*.37,radius))
                if last:
                    m.connect(last,row)
                last = row
            r = 1.92
            with place((r*cos(a),.009,r*.798*sin(a)),yaw(-a)):
                box(O,(.102 if j%4 else .207,.007,.014),BRASS,ALLOY,0)
        for r,w,c in ((1.777,.009,BRASS),(1.815,.017,COPPER),(2.016,.034,BRASS),
                      (2.084,.008,BRASS)):
            turn(O,[(.008,r),(.008,r-w)],c,ALLOY,80,False,(1.,.798))


def rose(p, size, main=False):
    """A warm opal globe inside three orbiting bands of lavender glass."""
    with place(p):
        r = size
        turn(O,[(-.057,.428*r),(-.046,.648*r),(-.023,.733*r),(.009,.742*r)],
             NAVY,ALLOY,28)
        turn(O,[(-.067,.421*r),(-.054,.669*r),(-.038,.708*r)],BRASS,ALLOY,28,False)
        turn(O,[(-.217,.049),(-.197,.076),(-.177,.055),(-.156,.041),
                (-.074,.041),(-.054,.112)],COPPER,ALLOY,14)
        turn(O,[(-.398,.074),(-.381,.139),(-.342,.184),(-.278,.221),
                (-.219,.216),(-.193,.156)],OPAL,LIGHT,24,True,
             (1. if main else .79,1. if main else .79))
        turn(O,[(-.451,.018),(-.414,.067),(-.393,.088),(-.383,.074)],BRASS,ALLOY,16)
        for k in range(8 if main else 6):
            with place(O,yaw(k*tau/(8 if main else 6))):
                tube([(.087,-.061,0),(.28*r,-.118,0),(.46*r,-.143,0),
                      (.75*r,-.135,0),(.993*r,-.194,0)],.012,BRASS,ALLOY,6)
                if main or k%2:
                    cyl((.613*r,-.037,0),(.963*r,-.189,0),.007,COPPER,ALLOY,5)
        rings = [(1.,-.203),(.756,-.251),(.537,-.294)] if main else [(1.,-.203),(.725,-.265)]
        for index,(radius,dy) in enumerate(rings):
            rr = r*radius
            n = 48 if main else 28
            turn((0,dy,0),[(-.033,rr-.006),(-.027,rr+.014),
                 (.014,rr+.014),(.033,rr-.006)],BRASS,ALLOY,n,False)
            turn((0,dy,0),[(.019,rr-.027),(-.019,rr-.031),(-.038,rr-.026),
                 (-.043,rr-.011),(-.031,rr)],ORCHID if radius!=.756 else OPAL,
                 LIGHT,n,False)
            for s in range(4):
                with place(O,yaw(pi*(s+.5)/2)):
                    target,drop = rings[index+1] if index+1<len(rings) else (.035/r,-.185)
                    cyl((rr,dy+.018,0),(target*r,drop+.008,0),.009,COPPER,ALLOY,5)


def ceiling():
    # Brass grooves spread from the suspended central rose and die into
    # the shadow rail. Their rhythm follows the window mullions.
    for j in (13,16,17,18,28,38,39,49,59,60,61):
        x,z,u,v = CURVE[j]
        end = x-.293*u,COVE-.021,z-.293*v
        start = -20.779,COVE-.021,18.199
        tube([start,end],.023,TEAL,ENAMEL,7)
        tube([add(start,(0,-.021,0)),add(end,(0,-.021,0))],.008,BRASS,ALLOY,5)
    for radius,w,c in ((1.172,.064,TEAL),(1.218,.018,BRASS),
                       (1.329,.011,COPPER),(1.982,.017,TEAL)):
        hoop((-20.779,COVE-.018,18.199),radius,w,c,ALLOY,58,6)
    rose((-20.779,COVE,18.199),.955,True)
    rose((-17.724,COVE,17.162),.514)
    rose((-22.311,COVE,20.182),.493)


def bouquet():
    """Small ceramic posy vase with star-shaped, lilac evening flowers."""
    turn(O,[(0,.043),(.009,.049),(.074,.061),(.111,.037),
            (.124,.024),(.137,.032)],'326867',POT,12)
    turn(O,[(.126,.032),(.133,.033),(.136,.031)],BRASS,ALLOY,12,False)
    for i in range(6):
        with place(O,yaw(i*tau/6)):
            p = (.062+.011*sin(i*3),.235+.033*cos(i*2),0)
            cyl((0,.118,0),p,.0028,'638347',LEAF,4)
            with place(p,roll(-.81)):
                for j in range(6):
                    with place(O,yaw(j*tau/6)):
                        ell((0,.004,.016),(.009,.006,.016),
                            'dcb3f4' if i%2 else 'ffe6bd',CANVAS,5,3)
                ell((0,.012,0),(.009,.007,.009),HONEY,LIT,5,3)


def score():
    """A folded part with stave bars, notes and a ribbon bookmark."""
    table((0,.004,0),(.259,.009,.176),PLUM,CANVAS,.008,.002,2)
    for side in (-1,1):
        with place((.066*side,.011,0),roll(side*.038)):
            box(O,(.121,.007,.167),IVORY,CANVAS,.002)
            for n in range(3):
                for j in range(5):
                    z = (n-1)*.046+(j-2)*.0045
                    box((0,.0038,z),(.096,.0007,.001),INK,CANVAS,0)
                for j in range(5):
                    x = (j-2)*.019
                    z = (n-1)*.046+.007*sin(j*2+n+side)
                    turn((x,0,z),[(.004,.0024),(.005,.0032)],INK,CANVAS,5)
                    box((x+.003,.0046,z-.004),(.001,.0008,.012),INK,CANVAS,0)
    table((.028,.014,.013),(.009,.004,.193),COPPER,CANVAS,.003,.001,1)


def metronome():
    """A mahogany practice metronome with a brass sliding weight."""
    table((0,.013,0),(.112,.026,.103),INK,ALLOY,.015,.005,2)
    with place(O,pitch(-pi*.5)):
        profile(O,[(.101,.096,.011,.024,1.,.18),(.041,.036,.009,.189,1.,.18)],
                '92432c',WOOD,2)
    table((0,.19,0),(.047,.009,.043),BRASS,ALLOY,.009,.002,2)
    with place((0,.045,.045),pitch(-.18)):
        box((0,.059,0),(.031,.133,.005),INK,ENAMEL,.002)
        for k in range(9):
            box((.008,k*.014,.003),(.014,.002,.002),IVORY,ENAMEL,0)
        with place((0,0,.007),roll(-.246)):
            box((0,.076,0),(.005,.153,.005),BRASS,ALLOY,.001)
            box((0,.094,.003),(.024,.024,.013),BRASS,ALLOY,.002)
        rivet((0,0,.008),.012)


def palm(x,z,height):
    """Two narrow corner palms. Compound leaves turn towards the windows."""
    m = meshes[LEAF]
    with place((x,0,z)):
        turn(O,[(.008,.148),(.052,.156),(.236,.177),(.32,.175)],
             '28615c',POT,16)
        for y,r in ((.032,.159),(.319,.182)):
            turn((0,y,0),[(-.019,r),(-.01,r+.008),(.018,r+.003),
                 (.021,r-.01)],BRASS,ALLOY,16,False)
        turn(O,[(.322,.164),(.328,.164)],'4d3429',WOOD,14)
        for i in range(11):
            with place(O,yaw(i*2.4)):
                h = height*(1.-i*.049)
                length = .114+.018*i
                fall = .15+.034*i
                def spine(t):
                    return 0,.319+h*(t-fall*t**3),length*t**1.73

                tube([spine(k/5) for k in range(6)],.004,'859549',LEAF,4)
                for k in range(6):
                    tint = ('699749','95ab54','46834b')[(i+k)%3]
                    t = .26+.115*k
                    p = spine(t)
                    span = .142*sin((k+1.)*pi/7)
                    for s in (-1.,1.):
                        u = (0,1,0)
                        v = norm((s*.4,1,-.2))
                        a = m.vertex(p,u,tint,0.,0.)
                        b = m.vertex(add(p,(span*s*.52,.041,.053)),v,tint,.5,0.)
                        c = m.vertex(add(p,(span*s,.008,.082)),v,tint,1.,.5)
                        d = m.vertex(spine(t+.074),u,shade(tint,1.12),0.,1.)
                        m.quad(a,b,c,d)


def piping(w):
    """Fine copper welting under the crown, one tack per upholstered roll."""
    half = w*.5-.058
    tube([(-half,.612,-.097),(-half,.668,-.107),(.032-half,.693,-.119),
          (half-.032,.693,-.119),(half,.668,-.107),(half,.612,-.097)],
         .009,'da9958',ALLOY,6)
    tube([(-half,.239,.264),(half,.239,.264)],.005,BRASS,ALLOY,6)
    count = round((w-.077)/.151)
    for k in range(count):
        x = (k-(count-1)*.5)*(w-.08)/count
        rivet((x,.538,-.091),.018,COPPER)
        rivet((x,.538,-.084),.012,'efbb72')


def stand(x,z,item):
    with place((x,0,z)):
        turn(O,[(.004,.201),(.031,.222),(.049,.187),(.059,.117),(.092,.063),
                (.124,.035),(.367,.028),(.422,.064),(.438,.135)],BRASS,ALLOY,16)
        turn(O,[(.124,.042),(.156,.05),(.221,.039),(.364,.035)],
             TEAL,ENAMEL,16,False)
        turn(O,[(.432,.208),(.447,.287),(.464,.29),(.486,.286)],
             COPPER,ALLOY,24)
        turn(O,[(.484,.275),(.504,.273),(.511,.266)],WALNUT,WOOD,24)
        hoop((0,.509,0),.236,.005,BRASS,ALLOY,24,5)
        with place((0,.511,0),yaw(.44 if item%2 else -.56)):
            if item in (1,3):
                bouquet()
            elif item==2:
                with place((.033,0,.07)):
                    score()
                with place((.116,0,-.116),yaw(.28)):
                    metronome()
                cup((-.107,0,-.108),'f1d39e')
            else:
                cup((.063,0,0),'eee0bc')


def recital():
    planks()
    marquetry()
    ceiling()
    portal()
    baggage()
    for i,(x,z,heading,w) in enumerate(SOFAS):
        with place((x,0,z),yaw(heading)):
            seat(w, PLUM if i<3 else VELVET)
            piping(w)
    for j,(x,z) in enumerate(((-20.435,21.641),(-18.14,21.641),
                              (-23.484,17.311),(-18.986,15.279))):
        stand(x,z,j)
    planter((-23.324,0,20.096),671,True)
    planter((-16.63,0,15.404),509,True)
    palm(-23.098,15.526,1.38)
    palm(-22.81,21.736,.975)
