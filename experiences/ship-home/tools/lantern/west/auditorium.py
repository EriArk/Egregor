# SPDX-License-Identifier: GPL-3.0-or-later
"""The recital room's load-bearing nose, continuous lights and bowed glazing."""
from math import atan2, cos, pi, sin, sqrt, tau

from foundry import (ALLOY, ENAMEL, FLOOR, GLASS, LIGHT, O, WOOD, Y, add, beam,
                     box, cyl, meshes, norm, place, shade, tube, turn, yaw)
from .fittings import BRASS, COPPER, HONEY, NAVY, TEAL, rivet
from .profiles import plate, table

SEA, INK, GUN = '24696c', '13282e', '485d68'
PLATE = '224e57'
CROWN = 2.389
COVE = 2.746
R = 2.32
STEM = -21.98
BOW = -24.3
FORWARD, AFT = 16.87, 20.04
ROOF = [(2.514,.123,-1.3), (2.545,.204,-.61), (2.596,.241,-.25),
        (2.667,.242,.064), (2.737,.225,.26), (2.823,.193,.53),
        (2.941,.102,.931), (3.019,.009,1.53), (3.091,-.124,2.26),
        (3.155,-.329,3.98), (3.191,-.575,11.), (3.203,-.892,42.)]


def outline():
    # Tangent to the original curved corner. A shallow reverse curve then
    # brings the glass out to the new forward sight line behind the piano.
    for j in range(17):
        a = j*pi/16
        u = .4*pi/2.36*sin(a)
        f = 1/sqrt(1+u*u)
        yield -14.68-2.36*j/16, 14.95+.4*cos(a), u*f, -f
    yield -19.046,14.55,0.,-1.
    for z, start in ((FORWARD,-pi*.5), (AFT,-pi)):
        for j in range(21):
            a = start-j*pi/40
            u,v = cos(a),sin(a)
            yield STEM+R*u,z+R*v,u,v
    yield -19.046,22.36,0.,1.
    yield -15.8,22.36,0.,1.


CURVE = tuple(outline())


def sweep(section, c, mat=ENAMEL, inside=False):
    """Each row is (height, outward distance, normal slope[, tint])."""
    m = meshes[mat]
    old = []
    side = -1 if inside else 1
    for y,d,t,*value in section:
        row = []
        color = shade(c, value[0]) if value else c
        for x,z,u,v in CURVE:
            p = x+d*u,y,z+d*v
            n = norm((side*u,t,side*v))
            row.append(m.vertex(p,n,color,(x-z)*.6, y+d))
        if old:
            m.connect(old,row)
        old = row


def lid(y, d, c, mat, up, extension):
    """Continue into the neighbouring pressure shell, closing the curved seam."""
    m = meshes[mat]
    outline = [(x+d*u,z+d*v) for x,z,u,v in CURVE]
    outline.extend([(extension,22.36+d),(extension,16.44),(-14.64,15.507-d)])
    n = (0,1 if up else -1,0)
    center = m.vertex((-20.3,y,18.46),n,c,0,0)
    row = [m.vertex((x,y,z),n,c,x,z) for x,z in outline]
    for i in range(len(row)):
        m.tri(center,row[i-1],row[i])


def curtain():
    # A shallow outward bow, comfortable sill and clear sight lines across
    # both turns of the bow. No duplicate planar glazing behind the curves.
    sweep([(.394,-.012,.13),(.636,.018,.089),(1.145,.042,.014),
           (1.526,.042,-.018),(2.05,.017,-.082),(2.406,-.014,-.126)],
          'b9d5dc',GLASS,True)
    sweep([(-.607,-.448,-9.),(-.584,-.272,-3.78),(-.49,-.064,-1.63),
           (-.382,.071,-.943),(-.25,.163,-.466),(-.123,.193,-.085),
           (.028,.188,.081),(.223,.148,.29),(.302,.108,.664)],SEA)
    sweep([(-.228,.17,-.44),(-.207,.19,-.1),(-.16,.201,.003),
           (-.147,.188,.98)],COPPER,ALLOY)
    sweep([(.178,.157,-.2),(.208,.179,0),(.264,.157,.23),(.322,.134,.48)],INK)
    sweep([(.27,.14,-.65),(.304,.172,-.226),(.333,.168,.224),
           (.365,.108,1.3),(.382,.043,4.)],BRASS,ALLOY)
    sweep([(.368,.078,-.38),(.39,.098,.15),(.415,.064,.66),(.416,-.091,8.)],INK)
    sweep([(.0,-.119,0),(.369,-.119,.15)],PLATE,inside=True)
    sweep([(.0,-.139,0),(.122,-.139,0),(.146,-.12,1.1)],INK,inside=True)
    sweep([(.127,-.14,0),(.146,-.146,.26),(.162,-.123,1.)],BRASS,ALLOY,True)
    sweep([(.304,-.122,-1),(.352,-.165,-.29),(.389,-.162,.37),
           (.41,-.129,2.),(.415,-.081,5.)],COPPER,ALLOY,True)
    sweep([(.374,-.165,-.8),(.397,-.197,-.519),(.415,-.198,.27),
           (.43,-.164,2.31),(.43,-.078,9.)],'915c39',WOOD,True)
    # Dark gasket around the glazing and a gold line below the soffit.
    sweep([(CROWN,.081,.64),(2.431,.124,.18),(2.503,.138,.02),
           (2.544,.158,.66)],INK)
    sweep([(2.399,.106,-.71),(2.428,.153,-.19),(2.461,.158,.07),
           (2.478,.129,1.1)],BRASS,ALLOY)
    sweep([(CROWN,.084,-12.),(CROWN,-.088,-12.),(2.414,-.139,-.45),
           (2.523,-.161,-.16),(COVE,-.342,-.73)],TEAL,inside=True)
    sweep([(2.424,-.141,-.46),(2.434,-.158,-.365),(2.471,-.16,.18),
           (2.489,-.147,.61)],BRASS,ALLOY,True)
    sweep([(2.594,-.216,-.63),(2.645,-.259,-.47)],'ffe3b4',LIGHT,True)
    sweep([(2.706,-.303,-.8),(2.733,-.341,-.66),
           (COVE,-.397,-3.)],COPPER,ALLOY,True)
    lid(-.607,-.448,INK,ALLOY,False,-15.334)
    lid(-.003,.106,'372c31',FLOOR,True,-15.739)
    lid(COVE,.096,'e9d3ad',ENAMEL,False,-15.735)
    # The original departure board is retained on the opposite side of this wall.
    box((-15.847,2.632,19.417),(.136,.269,5.896),TEAL,ENAMEL,.016)
    box((-15.927,2.526,19.417),(.094,.077,5.896),BRASS,ALLOY,.016)


def stile(x,z,a,small=False):
    """Tapered, branching window post, local +Z facing the audience."""
    with place((x,0,z),yaw(a)):
        width = .046 if small else .083
        curve = [(.342,.009,1.73),(.487,.001,1.16),(.661,-.021,1),
                 (1.185,-.043,1),(1.53,-.042,1),(1.988,-.019,1),
                 (2.235,.001,1.16),(2.416,.023,2.11)]
        tube([(0,y,d) for y,d,_ in curve],[f*width for _,_,f in curve],TEAL,ENAMEL,10)
        for s in (-1,1):
            tube([(0,y,d+f*(width-.002)*s) for y,d,f in curve],
                 .011 if small else .018,COPPER,ALLOY,6)
        if small:
            return
        for s in (-1,1):
            for h,t in ((.403,1), (2.401,-1)):
                points = [(s*x,h+t*y,z) for x,y,z in
                          ((.038,.328,-.012),(.054,.193,.002),(.077,.119,.009),
                           (.116,.069,.024),(.191,.027,.031),(.309,0,.037))]
                tube(points,[.038,.061,.069,.077,.07,.059],TEAL,ENAMEL,8)
                tube([(x,y,z-.06) for x,y,z in points[1:]],.009,BRASS,ALLOY,5)
            for h in (.51,2.269):
                rivet((s*.093,h,.089),.021)
        for y in (.878,1.949):
            with place((0,y,-.029)):
                turn(O,[(-.048,.084),(-.039,.092),(.039,.092),
                        (.048,.084)],COPPER,ALLOY,12,False)
                turn(O,[(-.018,.094),(.018,.094)],BRASS,ALLOY,12,False)
        # Uprights land on the rolled underside of the sill.
        plate((0,.223,-.165),(.191,.278,.096),PLATE,ENAMEL,.057,.012)
        for h in (.128,.229):
            rivet((0,h,-.218),.022,BRASS,(0,0,-1))


def ribs():
    for j in (0,9,16,17,18,28,38,39,49,59,60,61):
        x,z,u,v = CURVE[j]
        stile(x,z,atan2(-u,-v),j in (9,28,49))
    # The face of the old board meets the new room through a turned return.
    with place((-14.683,1.439,15.35)):
        table(O,(.191,2.883,.314),TEAL,ENAMEL,.074)
        table((0,1.543,0),(.212,.284,.459),COPPER,ALLOY,.084)


def beacon(x,z,u,v):
    with place((x,2.665,z),yaw(atan2(u,v))):
        plate((0,0,.239),(.813,.136,.055),INK,ALLOY,.065,.012)
        plate((0,0,.265),(.642,.086,.042),COPPER,ALLOY,.042,.009)
        plate((0,0,.286),(.539,.044,.022),HONEY,LIGHT,.022,.005)
        for s in (-1,1):
            rivet((s*.358,0,.269),.017)


def roof():
    sweep(ROOF,SEA)
    sweep([(2.482,.138,-.83),(2.501,.215,-.362),
           (2.532,.231,.14),(2.555,.193,.71)],COPPER,ALLOY)
    sweep([(2.51,.221,-.47),(2.528,.24,-.058),
           (2.548,.217,.63)],BRASS,ALLOY)
    sweep([(2.724,.227,-.36),(2.741,.238,.055),
           (2.767,.227,.491),(2.779,.209,.71)],INK,ALLOY)
    sweep([(3.083,-.098,1.818),(3.098,-.119,2.157),
           (3.113,-.161,2.547)],COPPER,ALLOY)
    lid(3.203,-.892,'286c6f',ENAMEL,True,-15.554)
    # Dorsal bridge over the joint to the lower lounge roof.
    box((-15.632,3.035,18.629),(.529,.37,6.297),SEA,ENAMEL,.099)
    box((-15.467,3.104,18.609),(.118,.207,6.171),COPPER,ALLOY,.032)
    for j in (3,9,16,17,18,23,28,33,38,39,44,49,54,59,60,61):
        x,z,u,v = CURVE[j]
        tube([(x+d*u,y+.004,z+d*v) for y,d,_ in ROOF[1:]],
             .012,PLATE,ALLOY,6)
        for y,d in ((2.657,.246),(2.978,.066)):
            rivet((x+u*d,y,z+d*v),.026,COPPER,(u,y-2.6,v))
    for a,b in ((16,17),(17,18),(38,39),(59,60),(60,61)):
        x,z,u,v = CURVE[a]
        x1,z1,_,_ = CURVE[b]
        beacon((x+x1)/2,(z+z1)/2,u,v)
        for j in range(1,8):
            rivet((x+(x1-x)*j/8+.237*u,2.713,z+(z1-z)*j/8+.237*v),
                  .015,BRASS,(u,.194,v))
    for j in (9,28,49):
        beacon(*CURVE[j])
    # Copper seams are the actual boundaries of the slim armour plates.
    for x,w in ((-17.036,2.298),(-19.511,2.614),(-21.85,1.983)):
        for s in (-1,1):
            table((x,3.205,18.46+1.28*s),(w,.025,2.546),SEA,ENAMEL,.105,.008)
    for x,z in ((-21.848,17.434),(-17.654,19.177)):
        with place((x,3.217,z)):
            turn(O,[(0,.674),(.041,.707),(.067,.681),(.093,.628)],
                 PLATE,ENAMEL,32)
            turn(O,[(.052,.699),(.073,.689),(.077,.662)],COPPER,ALLOY,32,False)
            turn(O,[(.093,.579),(.106,.554)],INK,ALLOY,32)
            for k in range(-5,6):
                depth = sqrt(.573**2-(k*.092)**2)
                box((.092*k,.108,0),(.054,.031,depth*2),GUN,ALLOY,.008)
            for j in range(12):
                a = j*tau/12
                rivet((.609*cos(a),.094,.609*sin(a)),.024,BRASS,Y)
    for z in (16.173,20.811):
        for j in range(6):
            x = -19.484+(j-2.5)*.137
            table((x,3.225,z),(.103,.082,.817),PLATE,ALLOY,.034,.012)


def suspend():
    """Two tapered open webs attach to the existing lounge stringers."""
    for k,z in enumerate((15.94,21.61)):
        a = 15.954 if not k else 21.213
        points = [(-23.266,-.552,a),(-20.86,-1.183,z),(-18.77,-1.572,z),
                  (-16.33,-1.889,z),(-14.097,-1.806,z),(-12.384,-1.584,z)]
        step = 1 if k else -1
        for j,(p,q) in enumerate(zip(points,points[1:])):
            beam(p,q,.194,.251,GUN,ALLOY,.024)
            off = (0,.019,step*.126)
            beam(add(p,off),add(q,off),.068,.029,COPPER,ALLOY,.008)
            if j:
                middle = ((p[0]+q[0])*.5,-.536,z)
                for i,foot in enumerate((p,q)):
                    beam(foot,middle,.139,.153,PLATE if i else GUN,ALLOY,.023)
                box(middle,(.317,.188,.322),INK,ALLOY,.033)
            if 0<j<4:
                box(p,(.369,.355,.322),NAVY,ALLOY,.046)
                cyl(add(p,(0,0,step*.132)),add(p,(0,0,step*.18)),
                    .131,COPPER,ALLOY,12)
                rivet(add(p,(0,0,step*.18)),.071,BRASS,(0,0,step),8)
        # Slim cable casing follows the outline rather than cutting through the ribs.
        tube([(x,y+.204,v) for x,y,v in points],.046,PLATE,ALLOY,8)
    for x,y in ((-20.86,-1.183),(-18.77,-1.572),(-16.33,-1.889)):
        beam((x,y,15.94),(x,y,21.61),.151,.165,NAVY,ALLOY,.023)
        for s in (-1,1):
            beam((x,y,18.774),(x-.341,-.512,18.774+2.085*s),.137,.151,GUN,ALLOY,.019)
            beam((x,y,18.774),(x+.776,-.512,18.774+1.684*s),.126,.143,PLATE,ALLOY,.018)
        with place((x,y,18.774)):
            turn(O,[(-.13,.241),(-.069,.308),(.041,.351),(.224,.262)],INK,ALLOY,16)
            turn(O,[(-.106,.287),(-.047,.324)],COPPER,ALLOY,16,False)


def auditorium():
    curtain()
    ribs()
    roof()
    suspend()
