# SPDX-License-Identifier: GPL-3.0-or-later
"""Kite patrol craft. The two thrust axes, folded span and cradle match MissionDeck."""
from math import cos, pi, sin, tau
from foundry import (
    ALLOY, CANVAS, ENAMEL, GLASS, LIGHT, LIT, O, X, Y, add, box, cross, cyl,
    ell, madd, meshes, norm, pitch, place, roll, rounded, scale, sub, tube,
    turn, yaw,
)
from stock import (
    BAND, BLUE, BRONZE, DARK, INK, IRON, IVORY, LIP, PAPER, SEAL, STEEL, TEAL,
    VERDE, face, polygon,
)

# (Z, waterline, half beam, vertical radius). The taper is deliberately
# continuous through joints so a paint stripe can cross the nose cone.
HULL = [
    (-1.257,.757,.012,.016), (-1.245,.758,.085,.063), (-1.196,.753,.178,.113),
    (-1.10,.752,.249,.146), (-.985,.754,.298,.182),(-.73,.752,.353,.209),
    (-.48,.748,.376,.225),(-.06,.737,.366,.254),(.17,.724,.332,.242),
    (.37,.711,.295,.221),(.59,.697,.242,.194),(.84,.683,.182,.152),
    (1.063,.663,.115,.112),(1.241,.637,.067,.071),(1.35,.624,.036,.039),
    (1.425,.613,.007,.007),(1.431,.613,0.,0.),
]
# Bubble rises above a narrow painted waist. Rails around the perimeter
# follow this same section rather than clipping through the windscreen.
COCKPIT = [
    (-.61,.912,.045,.037),(-.52,.917,.153,.115),(-.37,.92,.212,.195),
    (-.22,.923,.24,.251),(-.03,.924,.247,.275),(.146,.917,.231,.259),
    (.30,.908,.211,.212),(.45,.899,.174,.146),(.582,.882,.109,.073),
    (.67,.864,.005,.008),
]


def ring_point(row, a, lift=0.):
    z,y,w,h=row
    return ((w+lift)*cos(a),y+(h+lift)*sin(a),z)


def fuselage(profile, first, last, tint, mat=ENAMEL, arc=(0,tau), n=28):
    f=meshes[mat]
    prior=None
    for i in range(first,last+1):
        row=[]
        aft=profile[max(0,i-1)]
        bow=profile[min(i+1,len(profile)-1)]
        z,y,w,h=profile[i]
        for j in range(n+1):
            a=arc[0]+(arc[1]-arc[0])*j/n
            hoop=(-max(.01,w)*sin(a),max(.01,h)*cos(a),0.)
            stem=sub(ring_point(bow,a),ring_point(aft,a))
            normal=norm(cross(hoop,stem))
            row.append(f.vertex(ring_point(profile[i],a),normal,tint,z,j/n))
        if prior:f.connect(prior,row)
        prior=row


def hull():
    fuselage(HULL,0,3,DARK)
    fuselage(HULL,3,6,VERDE)
    fuselage(HULL,6,14,PAPER)
    fuselage(HULL,14,16,STEEL,ALLOY)
    for idx in (3,6,10,12,13,14):
        path=[ring_point(HULL[idx],tau*i/32,.0008) for i in range(33)]
        tube(path,.006 if idx in (6,14) else .0035,IRON,ALLOY,4,closed=True)
    for s in (-1,1):
        a=pi*.5+s*.79
        tube([ring_point(r,a,.001) for r in HULL[4:14]],.004,BRONZE,ALLOY,5)
        tube([ring_point(r,a+s*.23,.001) for r in HULL[5:10]],.010,TEAL,ENAMEL,5)
        for idx in (6,10,12):
            for offset in (.07,-.07):
                ell(ring_point(HULL[idx],a+offset,.002),(.007,.006,.008),IRON,ALLOY,6,4)
    # Bottom skids are part of the flight envelope; separate pads below
    # them belong to the sled and stay in the ship.
    for s in (-1,1):
        with place((s*.20,.54,-.16),pitch(.027)):
            rounded(O,(.123,.12,1.11),INK,ENAMEL,.057,.024,3)
            rounded((0,-.053,0),(.088,.057,1.04),IRON,ALLOY,.039,.013,3)
    # Seat shell, head rest and the lower opaque, polarised glass edge.
    ell((0,.91,.012),(.237,.098,.588),SEAL,ENAMEL,28,10)
    face((0,1.008,-.190),(.295,.236,.111),"6b3d29",CANVAS,.043,.026)
    face((0,1.090,-.149),(.187,.096,.063),"bd713d",CANVAS,.032,.019)
    face((0,.979,.285),(.297,.088,.12),SEAL,ENAMEL,.033,.018)
    for x in (-.066,0,.066):
        box((x,1.016,.231),(.036,.006,.008),BLUE,LIT,.001)
    fuselage(COCKPIT,0,9,SEAL,ENAMEL,(pi,tau),18)
    fuselage(COCKPIT,0,3,TEAL,ENAMEL,(0,pi),20)
    fuselage(COCKPIT,3,9,"183b51",GLASS,(0,pi),20)
    rail=[ring_point(row,0) for row in COCKPIT]
    rail+=[ring_point(row,pi) for row in COCKPIT[::-1]]
    tube(rail+[rail[0]],.011,INK,ALLOY,6,closed=True)
    for i in (3,6):
        arch=[ring_point(COCKPIT[i],j*pi/22,.002) for j in range(23)]
        tube(arch,.014 if i==3 else .008,LIP,ALLOY,6)
    with place((0,.881,.63),pitch(.22)):
        rounded(O,(.125,.014,.057),SEAL,ENAMEL,.026,.004,3)
        for k in (-1,0,1):
            box((k*.023,.007,0),(.015,.008,.024),STEEL,ALLOY,.002)


def wing(side):
    # Several airfoil sections from the root to the turned wingtip.
    rows=[(.235,.744,.555,-.838,.117),(.37,.75,.46,-.80,.096),
          (.72,.76,.198,-.772,.070),(1.05,.766,-.031,-.731,.058),
          (1.22,.771,-.160,-.686,.050),(1.275,.772,-.215,-.639,.043),
          (1.302,.773,-.291,-.561,.029),(1.304,.774,-.375,-.483,.008)]
    profile=[(0,0.),(.028,.63),(.108,.97),(.26,1.),(.59,.62),(.94,.25),
             (1.,.08),(1.,-.10),(.81,-.17),(.32,-.53),(.09,-.59),(.025,-.42),(0,0.)]
    def point(i,j):
        x,y,a,b,h=rows[i]
        u,d=profile[j]
        return (x*side,y+h*d,a+(b-a)*u)
    for i in range(len(rows)-1):
        for j in range(len(profile)-1):
            tint=TEAL
            if j in (4,5,6,7) and i>1:tint=PAPER
            if j==0:tint="81958e"
            if i==0:tint=INK
            f=meshes[ALLOY if j==0 else ENAMEL]
            ids=[]
            for u,v in ((i,j),(i+1,j),(i+1,j+1),(i,j+1)):
                tangent=sub(point(min(u+1,len(rows)-1),v), point(max(u-1,0),v))
                chord=sub(point(u,v+1 if v<12 else 1),point(u,v-1 if v>0 else 11))
                n=norm(scale(cross(tangent,chord),side))
                ids.append(f.vertex(point(u,v),n,tint,u*.3,v/12))
            f.quad(*ids)
    polygon([point(len(rows)-1,j) for j in range(12)],(side,0,0),TEAL)
    for j in (2,4):
        tube([madd(point(k,j),Y,.001) for k in range(1,7)],.0045,DARK,ENAMEL,4)
    for i in (1,3,5):
        tube([madd(point(i,j),Y,.0008) for j in range(1,6)],.0035,BRONZE,ALLOY,4)
    for i in (1,2,3,4):
        p=point(i,4)
        ell(madd(p,Y,.002),(.009,.003,.009),BAND,ALLOY,6,4)
    tube([add(point(i,0),(0,.003,.003)) for i in (3,4,5)],.013,IVORY,LIGHT,6)
    # Tall, tapered rudders. The dorsal edges face the rear chase camera.
    with place((side*.262,.842,-.615),roll(-.43*side)):
        outline=[(0,0,.227),(0,.15,.032),(0,.54,-.464),(0,.54,-.556),
                 (0,.48,-.55),(0,.07,-.48),(0,0,-.417)]
        near=[madd(p,X,.032-.022*p[1]) for p in outline]
        far=[madd(p,X,-.032+.022*p[1]) for p in outline]
        polygon(near,X,VERDE)
        polygon(far,(-1,0,0),TEAL)
        for i,a in enumerate(near):
            b=near[(i+1)%len(near)]
            v=norm(cross(sub(b,a),X))
            polygon([a,b,far[(i+1)%len(far)],far[i]],v,LIP if i in (0,1) else TEAL)
        tube(outline[:3],.016,LIP,ALLOY,6)
        tube(outline[2:4],.012,"e88240",LIT,6)
    with place((side*.47,.847,-.74),pitch(pi*.5-.167)):
        turn(O,[(-.473,.133),(-.445,.197),(-.34,.204),(-.145,.196),
                (.332,.18),(.431,.159),(.467,.123)],PAPER,ENAMEL,24)
        for u,r,h,c,mat in ((-.434,.201,.034,BAND,ALLOY),(-.311,.206,.10,DARK,ENAMEL),
                             (-.211,.207,.035,STEEL,ALLOY),(.02,.198,.038,INK,ENAMEL),
                             (.35,.182,.114,STEEL,ALLOY),(.436,.187,.043,BAND,ALLOY)):
            turn(O,[(u-h*.5,r-.004),(u-h*.34,r),(u+h*.34,r),(u+h*.5,r-.004)],c,mat,24)
        for s in (-1,1):
            y=.465*s
            cyl((0,.417*s,0),(0,.478*s,0),.149,SEAL,ALLOY,24)
            for i in range(14):
                with place(O,yaw(i*tau/14)):
                    with place((0,.481*s,.104),roll(.29)):
                        box(O,(.016,.025,.078),STEEL,ALLOY,.002)
            cyl((0,y,0),(0,.512*s,0),.081,INK,ENAMEL,20)
            cyl((0,.514*s,0),(0,.523*s,0),.056,
                BLUE if s<0 else IRON,LIT if s<0 else ALLOY,20)


def build():
    hull()
    for side in (-1,1):wing(side)
