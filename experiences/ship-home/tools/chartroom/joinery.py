# SPDX-License-Identifier: GPL-3.0-or-later
"""The sounding loft. Metres, +Y up, +Z towards the aisle.
On the inclined table +Y is up the paper, +Z is the spindle axis.
"""
from array import array
from math import cos, sin, pi, tau, sqrt
from pathlib import Path
from sys import argv

import forge as f

WOOD, BRASS, SOLID, PAINT, TRIM, WICK, PAPER, GLOBE, CLOTH, SKY = range(10)
SHEET, PROOF, BLIND, SEAL, INK, BANNER, PORT, ROLLER, CHALK, SILK = range(10, 20)
TEAK, OAK, CEDAR, PINE, DARK = "945032", "b57449", "703c2c", "d29b63", "392537"
BLACK, SLATE, GOLD, BRONZE, COPPER = "142433", "284854", "e1ae61", "976235", "b7673c"
CREAM, WHITE, IVORY, RED, BLUE = "f4d29b", "fff5d8", "fff0bf", "c53a2a", "29778a"
BOTH = (-1, 1)
FACE = f.pitch(pi/2)


def bake(name, builder, *args):
    f.rand.seed("chartroom/plate/" + name)
    groups = [f.Mesh() for _ in range(20)]
    with f.batch(groups):
        builder(*args)
    result = f.Mesh()
    for tag, part in enumerate(groups):
        if not part.idx:
            continue
        base = len(result.pos) // 3
        result.pos.extend(part.pos)
        result.nrm.extend(part.nrm)
        result.uv.extend(part.uv)
        part.col[3::4] = array("f", [tag/255.]) * (len(part.col)//4)
        result.col.extend(part.col)
        result.idx.extend(i+base for i in part.idx)
    assert result.idx and len(result.pos) == len(result.nrm)
    for i in range(0, len(result.nrm), 3):
        assert abs(f.length(result.nrm[i:i+3])-1) < .002, (name, i)
    print(name, end=" ")
    f.save(Path(argv[1])/("sounder_"+name+".bin"), [[result]])


def face(x, y, z, profile, color, tag=BRASS, n=20, caps=True):
    with f.place((x,y,z), FACE):
        f.turn(f.O, profile, color, tag, n, caps)


def boss(x, y, z, size=.021, color=GOLD):
    face(x,y,z,[(0,size),(.37*size,size),(.60*size,.67*size)],color,BRASS,8)


def plaque(p, w, h, d, r, c, tag=WOOD, corners=2):
    with f.place(p, FACE):
        f.rounded(f.O,(w,d,h),c,tag,r,min(d*.25,.009),corners)


def canvas(x, y, w, h, z, tag, c=WHITE):
    m = f.meshes[tag]
    m.quad(*(m.vertex((x+a*w,y+b*h,z), f.Z, c, a, b)
             for a,b in [(-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5)]))


def ring(x, y, z, r, t, color, n=28, tag=BRASS):
    with f.place((x,y,z), FACE):
        f.hoop(f.O,r,t,color,tag,n,6)


def annulus(x, y, z, r1, r2, color, tag=BRASS, n=28):
    face(x,y,z,[(0,r2),(.013,r2),(.018,r2-.005),(.018,r1),(.002,r1)],color,tag,n,False)


def rose(x, y, z, r, major):
    """Faceted eight-point wind rose. Unequal rays, a gold return and a glass centre."""
    with f.place((x,y,z)):
        for i in range(8):
            angle = i*pi/4
            with f.place(f.O,f.roll(angle)):
                d = r*(1 if i%2==0 else .63)
                a = (r*.06,0,r*.20)
                b = (d,0,.0)
                for sign in BOTH:
                    c = (r*.254,sign*r*.134,.0)
                    n = f.norm(f.cross(f.sub(b,a),f.sub(c,a)))
                    if n[2]<0:
                        n = f.scale(n,-1)
                    color = CREAM if sign==1 else (GOLD if i%2 else BRONZE)
                    if i==2 and sign<0:
                        color = RED
                    mesh = f.meshes[BRASS if color!=RED else SOLID]
                    mesh.tri(*(mesh.vertex(p,n,color,p[0],p[1]) for p in (a,b,c)))
        face(0,0,0,[(r*.07,r*.134),(r*.21,r*.106)],GOLD,BRASS,12)
        face(0,0,0,[(r*.211,r*.072),(r*.24,r*.053)],IVORY,WICK,10)
        if major:
            for i in range(32):
                with f.place(f.O,f.roll(tau*i/32)):
                    f.box((r*.835,0,-.004),(.046 if i%4==0 else .024,.010,.012),CREAM,BRASS,0)


def chart_chest():
    # A continuous writing counter, bowed at the corners like a boat's transom.
    f.rounded((0,.743,0),(5.142,.114,1.016),TEAK,WOOD,.137,.019,4)
    f.rounded((0,.704,0),(5.149,.018,1.022),GOLD,BRASS,.14,.004,4)
    f.rounded((0,.661,0),(5.023,.076,.924),CEDAR,WOOD,.111,.013,3)
    f.rounded((0,.407,0),(4.912,.471,.853),WHITE,PAINT,.125,.014,3)
    f.rounded((0,.162,0),(5.006,.089,.884),DARK,WOOD,.128,.012,3)
    f.rounded((0,.106,0),(4.953,.065,.872),COPPER,BRASS,.119,.007,3)
    f.box((0,.046,0),(4.736,.091,.762),BLACK,SOLID,.012)
    for s in BOTH:
        for a in (.648,2.289):
            f.box((s*a,.39,.436),(.119,.56,.08),OAK,WOOD,.016)
            for b in (.159,.617):
                f.box((s*a,b,.45),(.148,.065,.077),BRONZE,BRASS,.01)
                boss(s*a,b,.487,.019)
        for k in range(2):
            x = s*(1.083+.766*k)
            for y in (.305,.518):
                plaque((x,y,.433), .728,.195,.034,.029,CEDAR)
                plaque((x,y,.457), .688,.153,.025,.014,TEAK if k else OAK)
                plaque((x,y,.472), .207,.104,.013,.025,BRONZE,BRASS)
                f.box((x,y+.008,.506),(.157,.032,.038),GOLD,BRASS,.007)
                for e in BOTH:
                    f.cyl((x+.067*e,y+.008,.475),(x+.067*e,y+.008,.504),.016,GOLD,BRASS,7)
        f.cyl((s*.653,.212,.499),(s*2.314,.212,.499),.022,BRONZE,BRASS,9)
        for a in (.68,1.447,2.282):
            f.box((s*a,.212,.48),(.069,.068,.119),GOLD,BRASS,.016)
    plaque((0,.395,.446),1.143,.405,.048,.079,BRONZE,BRASS,3)
    plaque((0,.395,.469),1.092,.364,.023,.074,"b4b2a3",PAINT,3)
    for s in BOTH:
        for k in range(3):
            f.tube([(s*(.20+.032*k),.39+.032*k,.491),
                    (s*(.361+.025*k),.34+.041*k,.491),
                    (s*.504,.35+.045*k,.491)],.008,CREAM if k==1 else WHITE,BRASS if k==1 else TRIM,5)
    ring(0,.393,.49,.165,.011,GOLD,26)
    rose(0,.393,.496,.170,False)


def shelves():
    # Everything behind the worker lies against the back wall or outside the aisle.
    f.box((0,1.397,-2.315),(5.118,2.785,.103),CEDAR,WOOD,.025)
    f.box((0,.492,-2.119),(5.004,.949,.347),"b8b6a9",PAINT,.023)
    f.box((0,1.0,-2.095),(5.098,.113,.455),OAK,WOOD,.014)
    canvas(0,1.95,3.124,1.819,-2.247,SKY)
    for k in (-1,0,1):
        f.box((k*.954,2.42,-2.226),(.037,.83,.043),BRONZE,BRASS,.006)
    for s in BOTH:
        x = 2.003*s
        f.box((x,1.92,-2.214),(.862,1.763,.084),DARK,WOOD,.021)
        for i in (1.565,2.033,2.457):
            f.box((x,i,-2.016),(.976,.073,.452),TEAK,WOOD,.012)
            f.box((x,i,-1.781),(.912,.022,.024),GOLD,BRASS,.004)
        # Flat folios under the report boxes. Leather spines with two gilt bands.
        for j in range(6):
            xx = x + (j-2.5)*.126
            height = f.rr(.265,.401)
            f.box((xx,1.056+height*.5,-2.012),(.115,height,.346),
                  [BLUE,CEDAR,RED,TEAK,SLATE,PINE][j],SOLID,.014)
            for a in (.068,height-.046):
                f.box((xx,1.056+a,-1.834),(.108,.019,.014),GOLD,BRASS,0)
        for j in BOTH:
            xx = x+j*.181
            f.box((xx,1.74,-2.024),(.339,.276,.356),WHITE if j>0 else "c7c9cb",PAINT,.025)
            f.box((xx,1.87,-2.022),(.36,.042,.379),PINE,WOOD,.008)
            f.box((xx,1.739,-1.832),(.10,.066,.04),GOLD,BRASS,.009)
            f.box((xx,1.74,-1.809),(.047,.018,.012),DARK,SOLID,0)
        for k in range(4):
            with f.place((x-.292+k*.191,2.227,-1.99), FACE):
                f.turn(f.O,[(-.19,.083),(.146,.083),(.155,.071),(.155,.029),(.099,.024)],
                       CREAM if k%2 else PINE,PAPER,9,False)
                f.turn(f.O,[(.086,.026),(.094,.028)],DARK,SOLID,8)
        for xx in (s*1.593,s*2.487):
            f.box((xx,1.407,-1.955),(.098,2.807,.231),TEAK,WOOD,.02)
            for y in (.981,2.58):
                f.box((xx,y,-1.946),(.145,.11,.254),GOLD,BRASS,.015)
                boss(xx,y,-1.819)
        # Slim forward rails with forged knees. The nearest aisle edge stays open.
        f.turn((2.517*s,0,-.837),[(0,.082),(.13,.082),(.164,.065),
               (2.366,.058),(2.513,.078),(2.628,.084)],TEAK,WOOD,10)
        for y in (.19,1.01,2.347,2.539):
            f.turn((2.517*s,y,-.837),[(-.046,.084),(.029,.084),(.053,.066)],GOLD,BRASS,10)
        f.beam((s*2.516,2.179,-.837),(s*2.148,2.609,-.797),.095,.089,COPPER,BRASS,.014)
        f.beam((s*2.516,2.159,-.837),(s*2.49,2.595,-1.323),.09,.088,TEAK,WOOD,.012)


def lamp(x, y, z):
    with f.place((x,y,z)):
        f.turn(f.O,[(0,.03),(.062,.071),(.088,.151),(.116,.155)],GOLD,BRASS,10)
        f.turn(f.O,[(.113,.103),(.153,.146),(.305,.119),(.36,.075)],IVORY,WICK,10)
        f.turn(f.O,[(.326,.129),(.377,.117),(.416,.052),(.455,.029)],BRONZE,BRASS,10)
        for j in range(5):
            with f.place(f.O,f.yaw(j*tau/5)):
                f.tube([(.14,.089,0),(.151,.147,0),(.121,.335,0)],.011,GOLD,BRASS,5)
        f.cyl((0,.438,0),(0,2.665-y,0),.016,BLACK,SOLID,7)


def roof(family):
    """Three regional profiles. A folded gable, a radial dome, twin battened sails."""
    def peak(t):
        a = abs(t)
        if family=="basin":
            return 2.812+.651*sqrt(max(0,1-a*a))
        if family=="estuary":
            return 2.921+.464*a**2+.04*cos(2*pi*a)
        return 2.806+.603*(1-a)**1.9

    def edge(t, u):
        # Raised outer spans afford a clear view of the upper stock shelves.
        x = 2.546*t
        return (x, peak(t)+.057*sin(pi*u), -.761-1.559*u)

    for i in range(-8,8):
        a, b = i/8, (i+1)/8
        tag = CLOTH if i%3 else SILK
        color = "ece1c1" if i%2==0 else "c7b593"
        m = f.meshes[tag]
        for k in range(3):
            u,v = k/3,(k+1)/3
            quad = [edge(a,u),edge(b,u),edge(b,v),edge(a,v)]
            n = f.norm(f.cross(f.sub(quad[1],quad[0]),f.sub(quad[3],quad[0])))
            for s in BOTH:
                normal = f.scale(n,s)
                m.quad(*(m.vertex(p,normal,color if s>0 else "867364",p[0],p[2]) for p in quad))
        # Ribs, eaves, and the transom panes carrying the local dye.
        u,v = edge(a,0),edge(b,0)
        f.beam(u,v,.069,.072,GOLD,BRASS,.009)
        f.beam(edge(a,1),edge(b,1),.066,.056,CEDAR,WOOD,.006)
        for t in ([a,b] if i==7 else [a]):
            f.tube([edge(t,j/3) for j in range(4)],.024,BRONZE,BRASS,6)
        mesh = f.meshes[tag]
        pts = [u,v,(v[0],2.608,u[2]),(u[0],2.608,u[2])]
        mesh.quad(*(mesh.vertex(p,f.Z,color,p[0],p[1]) for p in pts))
        if i%2==0:
            x = (a+b)*.5
            f.beam((2.546*x,2.62,-.751),edge(x,0),.023,.043,COPPER,BRASS,.004)
        # Small scalloped edge. It ends above the clear worker height.
        flap = f.meshes[BANNER if (i+1)%3==0 else PAINT]
        corners = [(a*2.546,2.62),(b*2.546,2.62),(b*2.546-.021,2.505),
                   ((a+b)*1.273,2.441+(i%2)*.032),(a*2.546+.021,2.505)]
        rim = [flap.vertex((x,y,-.728),f.Z,WHITE,x,y) for x,y in corners]
        for k in range(2,5):
            flap.tri(rim[0],rim[k-1],rim[k])
        f.tube([(x,y,-.723) for x,y in corners[2:]],.009,GOLD,BRASS,5)
    f.box((0,2.668,-.808),(5.18,.165,.209),CEDAR,WOOD,.026)
    f.box((0,2.68,-.692),(5.17,.051,.044),GOLD,BRASS,.009)
    f.box((0,2.763,-.783),(5.17,.075,.153),WHITE,PAINT,.012)
    for s in BOTH:
        lamp(1.533*s,2.046,-.797)
        f.box((s*2.494,2.705,-1.518),(.159,.181,1.666),OAK,WOOD,.022)
        for j in range(3):
            f.beam((s*2.478,2.702,-.838-.687*j),
                   edge(s*.972,.061+.423*j),.071,.078,PINE,WOOD,.009)
        # A loose festoon behind the compass rose.
        f.tube([(s*(.418+1.925*t/16),2.733+.185*(t/8-1)**2,-.681)
                for t in range(17)],.018,CREAM,PAPER,6)
        if family=="estuary":
            for k in range(3):
                f.beam((s*1.70,2.789,-.726),(s*2.52,2.929+k*.187,-.721),.039,.038,IVORY,BRASS,.004)
        elif family=="basin":
            for k in range(4):
                x = s*(.56+k*.533)
                f.beam((s*.377,2.778,-.732),(x,peak(x/2.546),-.725),.047,.049,COPPER,BRASS,.008)
        else:
            for i in range(5):
                x = s*(.691+i*.353)
                with f.place((x,2.805+.089*(1-i/4),-.714),f.roll(pi/4)):
                    f.box(f.O,(.112,.112,.052),GOLD,BRASS,.012)
                    f.box((0,0,.031),(.071,.071,.031),WHITE,TRIM,.009)
    # Sight from across the hall. A caged wind rose and cardinal finials.
    with f.place((0,2.873,-.605)):
        face(0,0,0,[(-.158,.358),(-.081,.406),(-.025,.422)],COPPER,BRASS,40)
        face(0,0,0,[(-.026,.404),(.007,.403)],BLACK,SOLID,40)
        ring(0,0,.014,.415,.029,GOLD,40)
        ring(0,0,.017,.284,.012,WHITE,36,TRIM)
        rose(0,0,.039,.449,True)
        for s in BOTH:
            f.ell((s*.468,0,.033),(.042,.042,.049),IVORY,WICK,10,5)
        f.turn(f.O,[(.407,.052),(.462,.057),(.485,.021),(.601,.006)],GOLD,BRASS,9)
        f.ell((0,.527,0),(.044,.044,.044),GOLD,BRASS,9,5)


def armillary():
    # The local island is projected on the near hemisphere. Brass equator
    # and oblique latitude rings pivot inside a fork on a turned column.
    with f.place((-2.061,.8,-.305)):
        f.turn(f.O,[(0,.199),(.027,.216),(.056,.20),(.093,.139),(.141,.115),
               (.354,.072),(.435,.117),(.482,.098)],TEAK,WOOD,18)
        for y,r in ((.053,.209),(.118,.134),(.369,.099),(.433,.122)):
            f.turn(f.O,[(y,r),(y+.025,r)],GOLD,BRASS,18)
        with f.place((0,.928,0)):
            ring(0,0,0,.447,.028,GOLD,40)
            for s in BOTH:
                face(.451*s,0,-.035,[(0,.055),(.101,.051),(.118,.036)],BRONZE,BRASS,12)
                boss(.451*s,0,.083,.031,CREAM)
            with f.place(f.O,f.roll(-.39)):
                f.cyl((0,-.448,0),(0,.489,0),.023,BRONZE,BRASS,9)
                f.ell((0,.49,0),(.052,.053,.052),IVORY,WICK,10,6)
                f.hoop(f.O,.396,.017,GOLD,BRASS,36,6)
                with f.place(f.O,f.yaw(.78)):
                    ring(0,0,0,.368,.012,CREAM,32)
                f.ell(f.O,(.345,.345,.345),BLUE,GLOBE,32,18,.14)
                for s in BOTH:
                    f.turn(f.O,[(s*.341,.064),(s*.361,.036)],GOLD,BRASS,12)
                for k in range(16):
                    with f.place(f.O,f.yaw(k*tau/16)):
                        f.box((.398,0,0),(.034,.051,.017),CREAM,BRASS,.004)


def working_desk():
    # Low drawing mat, stretched vellum and a boxwood straightedge.
    f.rounded((-.63,.809,-.123),(1.19,.018,.75),SLATE,SOLID,.043,.004)
    f.box((-.63,.8195,-.131),(1.118,.005,.690),CREAM,PAPER,.001)
    with f.place((-.63,.822,-.131),f.pitch(-pi/2)):
        canvas(0,0,1.099,.675,.0005,PROOF)
    f.box((-.437,.834,-.344),(.439,.024,.079),PINE,WOOD,.004)
    f.box((-.437,.844,-.309),(.44,.005,.013),GOLD,BRASS,.001)
    for i in range(21):
        f.box((-.437+(i-10)*.02,.8464,-.333),(.004,.001,.038 if i%5==0 else .022),DARK,SOLID,0)
    for s in BOTH:
        for z in (-.446,.178):
            f.box((-.63+s*.531,.826,z),(.039,.009,.035),GOLD,BRASS,.004)
    # Worn pen tray, loose nib, sealing wax, stone inkwell and folded quill.
    for x in (-1.434,.073):
        for y,r,finish,color in ((0,.104,BRASS,GOLD),(.02,.09,INK,BLUE),(.136,.071,BRASS,GOLD)):
            f.turn((x,.8+y,-.187),[(0,r),(.023,r),(.037,r*.83)] if y!=.02 else
                   [(0,r),(.029,.086),(.082,.095),(.118,.056)],color,finish,12)
        f.turn((x,.963,-.187),[(0,.053),(.012,.052)],BLACK,SOLID,12)
    with f.place((-1.434,.956,-.187), f.roll(.374)):
        f.cyl(f.O,(0,.403,0),.008,CREAM,PAPER,8)
        for s in BOTH:
            for i in range(3):
                x = s*.066*(1-i*.206)
                y = .104+i*.075
                pts = [(0,y,.003),(x,y+.075,-.018),(x*.86,y+.147,-.023),(0,y+.087,.004)]
                for sign in BOTH:
                    m = f.meshes[SILK if s==1 else TRIM]
                    m.quad(*(m.vertex(p,f.scale(f.Z,sign),WHITE,p[0],p[1]) for p in pts))
    f.rounded((-.614,.811,.339),(.869,.021,.122),CEDAR,WOOD,.046,.004)
    with f.place((-.695,.848,.335),f.roll(-pi/2)):
        f.turn(f.O,[(-.288,.003),(-.224,.021),(-.195,.021)],GOLD,BRASS,9)
        f.turn(f.O,[(-.195,.019),(.148,.019),(.194,.013)],DARK,WOOD,9)
        f.turn(f.O,[(.12,.021),(.148,.021)],GOLD,BRASS,9)
        f.turn(f.O,[(.243,.025),(.379,.025)],RED,SOLID,9)
    # Stock tubes are on the right, tied output rolls in the left pigeonholes.
    f.rounded((2.299,.844,.236),(.513,.087,.369),TEAK,WOOD,.039,.012)
    for z in (.158,.315):
        f.box((2.299,.967,z),(.496,.094,.035),OAK,WOOD,.012)
        for x in (2.062,2.536):
            f.box((x,.921,z),(.043,.196,.054),BRONZE,BRASS,.009)
    for i in range(3):
        f.turn((2.299+.153*(i-1),.887,.236),[(0,.074),(.011,.073)],BLACK,SOLID,10)
    # Bronze supports make the empty slots countable from the front.
    f.box((-2.052,.844,.301),(.951,.083,.328),TEAK,WOOD,.017)
    for s in BOTH:
        x = -2.052+s*.452
        f.box((x,1.09,.295),(.054,.49,.262),WHITE,PAINT,.01)
        for y in (.903,1.052,1.201,1.35):
            f.box((-2.052+s*.347,y,.283),(.222,.026,.211),GOLD,BRASS,.005)
            boss(x,y,.424,.022)
    for i in range(3):
        plaque((-2.052,.973+.149*i,.194),.858,.128,.028,.034,BLACK,SOLID)
    plaque((-2.052,1.384,.308),.978,.052,.31,.022,OAK)
    # A tiny amber aperture shows when the tracing surface is awaiting stock.
    plaque((2.296,.967,.344),.319,.091,.031,.029,DARK,WOOD)
    canvas(2.296,.967,.266,.056,.362,PORT)


def dividers():
    # Axis at paper level. Grip cap at x=.048, y=.067, span .096.
    for s in BOTH:
        x = .048+.048*s
        f.cyl((x,.002,0),(x-.014*s,.021,0),.003,BLACK,SOLID,6)
        f.beam((x-.012*s,.018,0),(.048,.052,0),.014,.016,GOLD,BRASS,.002)
    f.turn((.048,0,0),[(.041,.014),(.061,.018),(.067,.014)],GOLD,BRASS,10)
    face(.048,.052,-.014,[(0,.012),(.031,.011)],BRONZE,BRASS,8)


def blank():
    # A hollow roll of unmarked paper. The curl is an open spiral in section.
    f.turn(f.O,[(0,.058),(.376,.058),(.38,.052),(.38,.032),(.274,.029)],CREAM,PAPER,16,False)
    f.turn(f.O,[(.266,.031),(.275,.031)],DARK,SOLID,12)
    f.turn(f.O,[(.159,.061),(.24,.061)],SLATE,SOLID,14)
    for j in (.155,.238):
        f.turn(f.O,[(j,.063),(j+.014,.063)],GOLD,BRASS,14)
    f.tube([((.034+.001*k)*cos(k*.48),.380,(.034+.001*k)*sin(k*.48)) for k in range(22)],
           .0025,PINE,PAPER,5)


def sealed():
    with f.place(f.O, f.roll(-pi/2)):
        f.turn(f.O,[(-.389,.055),(-.382,.06),(.382,.06),(.389,.055)],IVORY,PAPER,14)
        for s in BOTH:
            f.turn(f.O,[(s*.319,.061),(s*.334,.061)],GOLD,BRASS,12)
        f.turn(f.O,[(-.055,.062),(.055,.062)],WHITE,TRIM,12)
    for s in BOTH:
        f.beam((0,0,.073),(s*.042,-.066,.063),.008,.027,RED,SOLID,.001)
    face(0,0,.06,[(0,.049),(.016,.05),(.022,.039)],RED,SEAL,13)
    with f.place((0,0,.084),f.roll(pi/4)):
        f.box(f.O,(.033,.033,.009),GOLD,BRASS,.003)


def trestle():
    # Directly on the counter. Bearings support the inclined frame from behind.
    f.rounded((1.15,.831,-.023),(1.753,.062,.795),CEDAR,WOOD,.067,.012)
    f.rounded((1.15,.865,-.023),(1.725,.026,.752),WHITE,PAINT,.064,.008)
    for x in (.451,1.949):
        f.beam((x,.851,-.356),(x,1.779,-.289),.107,.109,TEAK,WOOD,.014)
        f.beam((x,.853,.212),(x,1.707,-.282),.112,.09,TEAK,WOOD,.014)
        for z in (-.352,.211):
            f.box((x,.90,z),(.143,.082,.131),BRONZE,BRASS,.014)
    f.cyl((.284,1.72,-.312),(2.116,1.72,-.312),.047,BRONZE,BRASS,10)


def table():
    # x and y live in the sloped frame. The surface of the chart is exactly n=0.
    plaque((0,0,-.065),1.762,1.309,.109,.116,TEAK,WOOD,4)
    plaque((0,0,-.021),1.716,1.266,.036,.079,GOLD,BRASS,3)
    plaque((0,0,-.011),1.69,1.238,.02,.069,WHITE,PAINT,3)
    f.box((0,0,-.0027),(1.196,1.092,.004),CREAM,PAPER,.0006)
    canvas(0,0,1.193,1.089,0,SHEET)
    for side in BOTH:
        for x in (.643,.808):
            boss(side*x,.54,.001,.02)
            boss(side*x,-.541,.001,.019)
        # Graduated brass scales on both cheeks and four mechanical clips.
        f.box((side*.613,0,.009),(.028,1.044,.024),GOLD,BRASS,.004)
        for j in range(-12,13):
            f.box((side*.613,j*.039,.0215),(.027 if j%4==0 else .014,.006,.003),BLACK,SOLID,0)
        with f.place((0,.588*side,.031), f.roll(-pi/2)):
            f.turn(f.O,[(-.695,.036),(-.611,.037),(-.575,.035),(.575,.035),
                        (.611,.037),(.695,.036)],PINE,WOOD,20)
            for j in BOTH:
                f.turn(f.O,[(j*.654,.044),(j*.715,.044),(j*.73,.029)],GOLD,BRASS,14)
                f.turn(f.O,[(j*.537,.036),(j*.555,.036)],BRONZE,BRASS,14)
    # Compass lock to port. Twin transmission bearings to starboard.
    face(-.725,.334,0,[(0,.109),(.043,.099),(.049,.093)],GOLD,BRASS,20)
    face(-.725,.334,.048,[(0,.083),(.006,.083)],BLACK,SOLID,20)
    rose(-.725,.334,.057,.078,False)
    for y in (.083,-.142):
        face(.699,y,0,[(0,.068),(.04,.064),(.061,.044)],BRONZE,BRASS,12)
    for i in range(4):
        plaque((-.722,-.174+.098*i,.017),.133,.059,.034,.021,BLACK,SOLID)
        f.box((-.722,-.174+.098*i,.034),(.095,.026,.012),WHITE,CHALK,.005)
    # The press slides from an outboard holster onto the registered corner.
    plaque((-.756,-.411,.078),.118,.162,.161,.034,COPPER,BRASS)
    for y in (-.456,-.366):
        f.cyl((-.752,y,.149),(-.462,y,.149),.013,GOLD,BRASS,9)
        boss(-.752,y,.159)
    plaque((.735,.399,.014),.149,.24,.028,.061,BLACK,SOLID,3)
    for y in (.343,.402,.461):
        f.box((.735,y,.036),(.107,.023,.027),GOLD,BRASS,.006)
    for k in range(3):
        f.box((.735,-.438+.053*k,.013),(.143,.026,.031),BRONZE,BRASS,.006)


def blind():
    # Opaque canvas closes inside the brass scales.
    canvas(0,0,1.192,1.092,.011,BLIND)
    f.cyl((-.541,-.521,.027),(.541,-.521,.027),.018,GOLD,ROLLER,10)


def wheel(teeth):
    """A pair of mating pitch circles, 24:16 with a common module."""
    r = .005625*teeth
    # The 8 mm addendum has a 9.5 mm root clearance on the other wheel.
    annulus(0,0,-.011,r-.039,r-.0095,GOLD,BRASS,teeth*2)
    for j in range(teeth):
        with f.place(f.O,f.roll(j*tau/teeth)):
            # Square at the root, chamfered at the tip.
            f.box((r-.002,0,0),(.020,.014,.018),GOLD,BRASS,.002)
    for j in range(6 if teeth==24 else 4):
        with f.place(f.O,f.roll(j*tau/(6 if teeth==24 else 4))):
            f.box((.5*r,0,-.002),(r-.031,.023,.016),COPPER,BRASS,.003)
            boss(r-.020,0,.008,.009,CREAM)
    face(0,0,-.022,[(0,.035),(.043,.034),(.051,.026)],GOLD,BRASS,12)
    face(0,0,.029,[(0,.018),(.012,.015)],BLACK,SOLID,8)


def link(length, high):
    # Open parallel rails are clear of the lamp behind the chart.
    for s in BOTH:
        f.box((length*.5,.022*s,0),(length-.044,.022,.027),GOLD,BRASS,.004)
        f.box((length*.5,.022*s,.014),(length-.111,.010,.006),
              RED if high else SLATE,SOLID,.0015)
    for x in (0,length):
        face(x,0,-.016,[(0,.046),(.026,.046),(.036,.039)],BRONZE,BRASS,14)
        face(x,0,.019,[(0,.034),(.009,.031)],GOLD,BRASS,14)
    if high:
        face(0,0,-.052,[(0,.025),(.094,.025),(.098,.02)],SLATE,SOLID,14)
        boss(0,0,.046,.013)
    else:
        face(0,0,-.059,[(0,.021),(.095,.021),(.107,.016)],BLACK,SOLID,10)
        boss(0,0,.047,.014)
    for k in (.23,.73):
        f.box((length*k,0,.007),(.026,.079,.036),PINE,WOOD,.005)
        boss(length*k,0,.025,.009)


def pen():
    # Tip at the origin. Its long tail can slide through the end bearing.
    face(0,0,0,[(0,.002),(.026,.012),(.047,.016)],BLACK,SOLID,10)
    face(0,0,.028,[(0,.015),(.035,.026),(.055,.018),(.181,.015)],GOLD,BRASS,14)
    face(0,0,.054,[(0,.022),(.043,.022)],RED,SEAL,14)
    face(0,0,.195,[(0,.026),(.018,.033),(.027,.027)],BLACK,SOLID,16)
    face(0,0,.219,[(0,.024),(.016,.022),(.019,.013)],CREAM,WICK,14)


def seal():
    # Flat die kisses the same paper plane as the nib.
    face(0,0,0,[(0,.062),(.021,.062),(.041,.041),(.064,.026)],GOLD,BRASS,18)
    face(0,0,.051,[(0,.024),(.138,.023)],BLACK,SOLID,10)
    face(0,0,.177,[(0,.041),(.038,.053),(.055,.041)],RED,SEAL,15)
    face(0,0,.23,[(0,.03),(.009,.024)],GOLD,BRASS,12)


def booth():
    chart_chest()
    shelves()


def desk():
    armillary()
    working_desk()
    trestle()


if __name__ == "__main__":
    for kind in ("terrace","estuary","basin"):
        bake(kind,roof,kind)
    for part in (booth, desk, dividers, blank, sealed, table, blind, pen, seal):
        bake(part.__name__, part)
    bake("driver",wheel,24)
    bake("pinion",wheel,16)
    bake("boom",link,.598,False)
    bake("wrist",link,.632,True)
