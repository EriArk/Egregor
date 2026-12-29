# SPDX-License-Identifier: GPL-3.0-or-later
"""Structure, large transmission instruments and their inspection heads."""
from fittings import *

# All three halls share the pressure bulkheads. Each family carries the roof
# in a different way. Profiles run clockwise from the left springer.
def arch(points, z, section, colour, mat):
    """Sweep a rolled steel section over a planar line of thrust."""
    m = meshes[mat]
    prev = None
    for i,(x,y) in enumerate(points):
        a = points[max(i-1,0)]
        b = points[min(i+1,len(points)-1)]
        out = norm((b[1]-a[1],a[0]-b[0],0))
        row = []
        for shift,depth,n,k in section:
            pt = add(madd((x,y,z),out,shift),(0,0,depth))
            normal = norm(add(scale(out,n),scale(Z,k)))
            row.append(m.vertex(pt,normal,colour,i*.183,shift+depth))
        if prev:
            m.connect(prev,row)
        prev = row


def ribbon(points,z,width,d,colour,mat=ALLOY,off=0.):
    a,b = off-width/2,off+width/2
    f = min(.029,width*.2,d*.38)
    arch(points,z,[(b,-d+f,1,-.3),(b,d-f,1,.2),(b-f,d,.2,1),
                   (a+f,d,-.2,1),(a,d-f,-1,.2),(a,-d+f,-1,-.2),
                   (a+f,-d,-.2,-1),(b-f,-d,.2,-1),(b,-d+f,1,-.3)],colour,mat)


def crest(y,z,colour,depth=.136):
    """Static double-sided collar around the suspended instrument."""
    with place((0,y,z),pitch(pi*.5)):
        band(1.062,.0,.158,depth*2,colour,COAT,48)
        band(1.,depth,.039,.064,EDGE,ALLOY,48)
        band(1.127,depth,.054,.042,BRASS,ALLOY,48)
    for s in SIDES:
        beam((.68*s,y+.831,z),(.968*s,5.493,z),.132,.14,BRASS,ALLOY)
        for j in range(4):
            a = s*(.582+.493*j)
            lens((1.062*sin(a),y+1.062*cos(a),z+depth+.012),.036,MILK)


def face(x,y,z,w,c):
    with place((x,y,z),yaw(-pi/2)):
        slab(O,(w,2.258,.218),DARKWOOD,WOOD,.371,.025)
        plate((0,0,.147),(w-.115,2.142,.11),c,ENAMEL,.324,.031,5)
        strip((0,0,.21),w-.2,2.076,.282,.021,EDGE,ALLOY,7)


def pattern_sample(kind):
    """A bench reference for the port's craft, on the left of the docket."""
    with place((-.33,.779,-3.679),yaw(.251)):
        cuff((0,.006,0),.126,.012,NAVY,CANVAS,16)
        turn(O,[(.011,.121),(.023,.121),(.034,.104),(.037,.104)],BRASS,ALLOY)
        cuff((0,.039,0),.096,.008,OCEAN,ENAMEL)
        if kind=="prism":
            jewel((0,.136,0),.057,.191,PRISM,7)
            for j in range(3):
                with place(O,yaw(j*tau/3)):
                    beam((0,.029,.078),(0,.125,.052),.013,.017,EDGE,ALLOY,.002)
                    ell((0,.124,.052),(.014,.018,.014),MILK,ALLOY,6,4)
        elif kind=="cinder":
            band(.076,.071,.032,.058,PEWTER,ALLOY,20)
            band(.076,.091,.027,.016,EDGE,ALLOY,20)
            for j in range(12):
                with place(O,yaw(j*tau/12)):
                    box((0,.068,.092),(.023,.045,.027),BRASS,ALLOY,.003)
            cuff((0,.077,0),.031,.102,BRONZE,ALLOY,10)
            cuff((0,.129,0),.023,.011,CINDER,LIT,10)
        else:
            turn(O,[(.041,.074),(.071,.041),(.103,.041)],BRONZE,ALLOY,12)
            ell((0,.131,0),(.074,.083,.074),FOAM,ENAMEL,12,7)
            cuff((0,.129,0),.079,.044,WHITE,COAT,12)
            cuff((0,.135,0),.081,.014,AQUA,LIGHT,12)
            cuff((0,.212,0),.031,.029,BRASS,ALLOY,10)
            cuff((0,.228,0),.021,.007,AQUA,LIT,10)


def prism():
    pattern_sample("prism")
    # A pointed fan vault. Brass branches and violet glass converge on each
    # of the paired roof spines rather than blocking the through view.
    half = [(6.43,.02),(6.43,2.534),(6.34,3.051),(6.022,3.591),
            (5.476,3.976),(4.572,4.266),(3.552,4.391),(2.214,4.616),
            (.861,4.974),(0,5.362)]
    arc = [(-x,y) for x,y in half]+half[-2::-1]
    for z in (-5.92,-2.92,1.49,4.47):
        ribbon(arc,z,.304,.144,WHITE,COAT)
        ribbon(arc,z,.064,.17,EDGE,ALLOY,.105)
        ribbon(arc,z,.059,.081,OPAL,LIT,.175)
        for s in SIDES:
            for j in range(2):
                b = [.176,.34][j]
                rib = [(s*(x-.13*j),y+.094*j) for x,y in half[2:-2]]
                for r in SIDES:
                    last = None
                    for k,(x,y) in enumerate(rib):
                        q = (x,y,z+r*(.112+k*b*.78))
                        if last:
                            beam(last,q,.046,.059,BRASS,ALLOY,0)
                        last=q
                    cyl(last,(last[0],5.636,last[2]),.027,BRASS,ALLOY,7)
            # Light descends through small pendants at the two shoulders.
            for j in range(3):
                x = (5.24-j*.417)*s
                y = (3.392+j*.091)
                drop = .58-.092*j
                cyl((x,y+.24, z),(x,4.392,z),.014,GOLD,ALLOY,6)
                jewel((x,y,z),.114,drop,'cf9eff' if j%2 else MILK,6,LIGHT)
                cuff((x,y,z),.124,.028,BRASS,ALLOY,8)
    for s in SIDES:
        for x in (.841,1.147):
            box((s*x,5.251,0),(.144,.365,14.906),BRASS,ALLOY)
        box((s*.987,5.226,0),(.15,.189,14.899),OPAL,LIT)
    crest(3.685,-3.446,WHITE)
    for s in SIDES:
        for j in range(5):
            # Lacquered sun rays on a mirrored, tapered bracket.
            a=.46+j*.32
            d=(s*sin(a),cos(a),0)
            beam(madd((0,3.685,-3.449),d,1.08),
                 madd((0,3.685,-3.449),d,1.411+.45*sin(a)**4),.072,.079,
                 EDGE if j%2 else OPAL,ALLOY if j%2 else LIT)
    # Optical clock chart in the passenger recess.
    face(6.389,1.801,.18,4.401,'282048')
    with place((6.168,1.801,.18),yaw(-pi/2)):
        for j in range(3):
            crescent(O,.826-.159*j,.016,EDGE if j==1 else PRISM,LIT,n=48)
        spoke((0,0,.042),.396,MILK,BRASS)
        for s in SIDES:
            path=[(.806*s,.045), (1.151*s,-.247),(1.419*s,.27),(1.84*s,-.044)]
            stroke(path,.017,PRISM,LIT)
            for j,(x,y) in enumerate(path):
                spoke((x,y,.023),.143 if j%2 else .229,MILK,COPPER)
    # Prism bench on the far side of the observation walk.
    with place((5.464,0,-3.771)):
        turn(O,[(0,.704),(.167,.746),(.264,.549),(.633,.507),(.712,.736)],
             WHITE,COAT,20)
        cuff((0,.084,0),.749,.043,BRASS,ALLOY,24)
        cuff((0,.706,0),.784,.104,EDGE,ALLOY,24)
        cuff((0,.703,0),.789,.041,NAVY,ENAMEL,24)
        cuff((0,.752,0),.737,.024,OCEAN,ENAMEL,24)
        cuff((0,.829,0),.154,.151,BRASS,ALLOY,12)
        for j in range(12):
            with place(O,yaw(j*tau/12)):
                beam((0,.172,.709),(0,.311,.511),.044,.031,BRASS,ALLOY,.006)
                beam((0,.306,.516),(0,.597,.507),.026,.026,PRISM,LIT,.003)
                beam((0,.601,.502),(0,.682,.671),.054,.031,BRASS,ALLOY,.006)
        # Each ring pivots on a pair of slender, offset standards.
        for i in range(2):
            a = .376+.24*i
            x = (.806*cos(a))*(-1)**i
            y = 1.477+.806*sin(a)*(-1)**i
            cyl((x,.742,0),(x,y,0),.026,BRASS,ALLOY,8)
            ell((x,y,0),(.065,.065,.061),EDGE,ALLOY,9,5)
        for j in range(6):
            a = j*tau/6
            x,z = .524*sin(a),.524*cos(a)
            cuff((x,.837,z),.113,.172,NAVY)
            cuff((x,.839,z),.119,.022,EDGE,ALLOY,12)
            cuff((x,.921,z),.122,.031,BRASS,ALLOY,12)
            jewel((x,1.238,z),.128,.764,PRISM if j%2 else '79eeff')
        jewel((0,1.476,0),.291,1.426,'d299ff',7)
        for i in range(2):
            with place((0,1.477,0),roll(.376+.24*i)):
                band(.806,0,.042,.049,GOLD if i==0 else MILK,ALLOY if i==0 else LIT,32)


def optical():
    """Turning optical cage, rotating about its vertical axis."""
    jewel(O,.302,1.262,'bc9bff',9,LIGHT)
    for s in SIDES:
        cuff((0,s*.695,0),.126,.306,EDGE,ALLOY,12)
        ell((0,s*.554,0),(.14,.114,.14),MILK,LIGHT,10,5)
    for j in range(3):
        with place(O,yaw(j*pi/3)),place(O,pitch(pi/2-.132*j)):
            band(.835-.078*j,0,.049,.061,EDGE if j!=1 else PRISM,ALLOY if j!=1 else LIT,40)
    with place(O,roll(.359)):
        band(.909,.0,.067,.041,BRASS,ALLOY,40)
        for j in range(9):
            ell((.915*sin(j*tau/9),0,.915*cos(j*tau/9)),(.051,.061,.051),
                PRISM if j%3 else MILK,LIGHT,7,4)


def cinder():
    pattern_sample("cinder")
    # A low flat steel gantry with knee braces, gas lines and lifting chains.
    half = [(6.43,0),(6.43,2.944),(6.231,3.271),(5.067,4.103),(4.744,4.176)]
    bridge = [(-x,y) for x,y in half]+half[::-1]
    for z in (-5.92,1.49,4.47):
        ribbon(bridge,z,.377,.195,WHITE,COAT)
        for s in SIDES:
            ribbon(bridge,z,.055,.225,BLACK,ALLOY,.179*s)
        truss((-5.77,4.882,z),(5.77,4.882,z),.931,.069,11,BRONZE)
        for s in SIDES:
            slab((s*5.995,3.418,z+.166),(.728,.708,.193),BRASS,ALLOY,.091)
            for i in range(4):
                rivet((s*5.995+.233*(-1)**i,3.418+.213*(-1)**(i//2),z+.287),.042)
            for i in range(8):
                with place((s*(1.439+i*.371),4.176,z+.203),roll(-.58)):
                    box(O,(.159,.351,.036),BLACK if i%2 else MILK,ENAMEL,0)
            for x in (1.317,4.603):
                box((s*x,3.952,z),(.853,.13,.279),HONEY,LIGHT)
    for s in SIDES:
        for j in range(3):
            x = s*(3.298+.576*j)
            cyl((x,4.711,-7.362),(x,4.711,7.38),.249,BRASS if j==1 else RUSSET,ALLOY,12)
            for z in (-6.861,-4.516,-1.33,.497,3.224,6.435):
                cyl((x,4.711,z-.065),(x,4.711,z+.065),.289,PEWTER,ALLOY,12)
        box((s*.678,5.086,0),(.312,.439,14.946),TILE,ALLOY)
        box((s*.678,4.877,0),(.403,.163,14.946),EDGE,ALLOY)
    # Travelling hoist with its wheel tracks. The cradled flywheel is
    # permanently driven from above, away from the public route.
    crest(3.621,-3.446,WHITE,.217)
    for s in SIDES:
        box((s*.859,4.874,-3.44),(.561,.539,1.527),WHITE,COAT,.073)
        for j in range(4):
            disc((s*.859,4.856,-2.488-j*.036),.193-.026*j,BRONZE if j%2 else EDGE,ALLOY,.241,18)
        for x in (1.374,1.716):
            cyl((s*x,5.419,-3.446),(s*x,3.546,-3.446),.026,PEWTER,ALLOY,7)
        box((s*1.554,3.714,-3.446),(.597,.471,.67),BRONZE,ALLOY,.053)
        box((s*1.554,3.581,-3.081),(.471,.062,.069),CINDER,LIGHT)
        for j in range(5):
            box((s*(1.438+j*.059),3.8,-3.088),(.024,.217,.061),BLACK,ENAMEL,0)
    face(6.389,1.801,.18,4.401,'471e28')
    with place((6.168,1.801,.18),yaw(-pi/2)):
        # Sectioned heat sink and cooling manifold behind the diners.
        instrument((0,0,.027),.802,CINDER,-.734)
        for s in SIDES:
            for j in range(7):
                x = s*(.988+.145*j)
                h = 1.46-.083*j
                cyl((x,-h*.5,.056),(x,h*.5,.056),.044,CINDER,LIT,7)
                for end in SIDES:
                    cuff((x,end*h*.5,.056),.061,.143,EDGE,ALLOY,7)
            for y in (-.795,.795):
                box((1.281*s,y,0),(.979,.064,.132),EDGE,ALLOY)
    # Mobile compressor, insulated bottles, capillary pipes and lift points.
    with place((5.426,0,-3.704)):
        top((0,.102,0),(1.461,.204,1.716),TILE,ALLOY,.164)
        top((0,.135,0),(1.484,.052,1.738),BRASS,ALLOY,.169)
        for side in SIDES:
            with place((side*.701,.887,0),yaw(side*pi/2)):
                # A yoke clamps each pair to a single insulated return.
                slab((0,.0,-.037),(.293,1.398,.089),NAVY,ENAMEL,.068)
                for end in SIDES:
                    box((end*.098,0,.009),(.034,1.393,.061),EDGE,ALLOY,.009)
                    slab((0,.404*end,.012),(.161,.309,.026),PEWTER,ALLOY,.024)
                    for k in range(4):
                        box((0,.404*end+.061*(k-1.5),.03),(.111,.027,.023),HONEY,LIT,0)
                disc((0,0,.069),.198,BRONZE,ALLOY,.09,16)
                instrument((0,0,.076),.172,MILK,.615*side)
        for s in SIDES:
            x = s*.332
            for z in (-.404,.404):
                turn((x,.198,z),[(0,.263),(.074,.303),(1.189,.303),(1.319,.258),(1.36,.135)],
                     WHITE,COAT,14)
                for y in (.392,1.315):
                    cuff((x,y,z),.326,.113,BLACK,ALLOY)
                    cuff((x,y+.04,z),.329,.026,MILK,LIT)
                cuff((x,1.619,z),.081,.167,EDGE)
                cuff((x,.885,z),.312,.066,DARKWOOD,ENAMEL,14)
                for k in range(2):
                    cuff((x,.795+k*.18,z),.306,.016,EDGE,ALLOY,14)
                with place((x,1.082,z),yaw(0 if z>0 else pi)):
                    slab((0,0,.302),(.25,.194,.03),BLACK,ENAMEL,.042)
                    for k in range(3):
                        with place((.062*(k-1),0,.321),roll(-.433)):
                            box(O,(.034,.128,.015),HONEY,LIT,0)
            pipe([(x,1.609,-.404),(x,1.833,-.354),(x,1.883,-.24),
                  (x,1.883,.24),(x,1.833,.354),(x,1.609,.404)],.048)
            with place((x,1.619,.524)):
                instrument(O,.134,CINDER,.419*s)


def impeller():
    """An open wheel with swept blades. Axis along the gallery's length."""
    with place(O,pitch(pi/2)):
        band(.904,0,.063,.129,BLACK,ALLOY,48)
        band(.867,.071,.046,.054,HONEY,LIGHT,48)
        turn(O,[(-.369,.106),(-.283,.259),(.122,.243),(.218,.129)],
             BRASS,ALLOY,20)
        cuff((0,.222,0),.076,.049,CINDER,LIGHT)
    for j in range(12):
        with place(O,roll(j*tau/12)):
            beam((-.057,.182,.071),(.224,.881,-.103),.209,.074,
                 PEARL if j%2 else COPPER,ALLOY,.019)
            beam((.036,.201,.108),(.316,.839,-.067),.033,.021,CINDER,LIT,.005)


def sounding():
    pattern_sample("sounding")
    # Laminated shell ribs. The acoustic baffles form transverse waves of
    # different depths, with a turquoise light at every other front edge.
    for j in range(17):
        z = (j-8)*.847
        depth=.35+.233*sin(j*.881)
        points=[]
        for i in range(21):
            a = i*pi/20
            points.append((-6.37*cos(a),3.063+sin(a)*(1.621+depth+.42*cos(4*a+j*.271))))
        ribbon(points,z,.326,.064,FOAM if j%2 else WHITE,ENAMEL if j%2 else COAT)
        ribbon(points,z,.036,.068,AQUA if j%2 else EDGE,LIT if j%2 else ALLOY,.176)
    for s in SIDES:
        # Continuous bearing rail for the ends of the acoustic baffles.
        box((6.372*s,3.049,0),(.44,.229,14.591),WHITE,COAT,.028)
        box((6.359*s,2.972,0),(.449,.034,14.598),EDGE,ALLOY,.009)
        for z in (-5.92,-2.986,1.49,4.47):
            x=6.399*s
            turn((x,0,z),[(0,.236),(.51,.231),(1.344,.139),(2.497,.149),
                          (3.081,.314),(3.413,.299)],WHITE,COAT,12)
            for y in (.44,.782,2.481,2.899):
                cuff((x,y,z),.239 if y<1. else .261,.078,EDGE,ALLOY,12)
            cyl((6.255*s,1.014,z),(6.255*s,2.303,z),.068,AQUA,LIGHT,8)
    crest(3.69,-3.446,WHITE)
    for s in SIDES:
        for j in range(7):
            x = s*(1.307+j*.212)
            h = .591+.534*(1+sin(j*.862))
            cyl((x,5.47,-3.446),(x,3.648,-3.446),.018,BRASS,ALLOY,6)
            cuff((x,3.654,-3.446),.064,h,SOUNDING if j%2 else OPAL,LIT,9)
            for end in SIDES:
                cuff((x,3.654+end*h*.5,-3.446),.083,.098,EDGE,ALLOY,10)
    face(6.389,1.801,.18,4.401,'105364')
    with place((6.168,1.801,.18),yaw(-pi/2)):
        # Bathymetric curves on a chart of the local shoals.
        for i in range(9):
            path=[]
            for j in range(37):
                x=(j-18)*.104
                y=-.643+i*.149+.135*sin(x*3+i*.291)+.056*cos(x*6-i*.139)
                path.append((x,y))
            stroke(path,.031 if i%3==0 else .013,HONEY if i%3==0 else AQUA,LIT)
        for x,y in ((-.904,-.121),(.722,.34)):
            for r in (.204,.279):
                crescent((x,y,.008),r,.015,FOAM,LIT,n=24)
            disc((x,y,.012),.048,MILK,LIGHT)
    # Rack of recovered echo buoys with a luminous line trailing down each
    # keel. Different stem lengths in the three moorings.
    with place((5.471,0,-3.722)):
        top((0,.109,0),(1.558,.218,1.618),WHITE,COAT,.33)
        top((0,.058,0),(1.574,.034,1.632),BRASS,ALLOY,.333)
        top((0,.191,0),(1.571,.038,1.626),NAVY,ENAMEL,.332)
        for j in range(3):
            x,z = .49*sin(j*tau/3),.536*cos(j*tau/3)
            h = 1.343+.317*j
            turn((x,.207,z),[(0,.318),(.044,.321),(.127,.233),(.169,.172)],BRASS,ALLOY,14)
            cuff((x,.356,z),.211,.076,NAVY)
            cyl((x,.337,z),(x,h-.612,z),.094,PEWTER,ALLOY,12)
            cuff((x,h-.659,z),.172,.09,EDGE,ALLOY,12)
            for k in range(4):
                with place((x,0,z),yaw(k*pi/2)):
                    beam((0,.361,.096),(0,h-.642,.094),.032,.026,AQUA,LIT,.004)
                    beam((0,.212,.302),(0,.36,.184),.044,.033,NAVY,ALLOY,.006)
                    # Curved, ribbed pickup cage over the enamel float.
                    tube([(0,h-.657,.149),(0,h-.526,.319),(0,h-.325,.355),
                          (0,h-.141,.32),(0,h+.046,.172)],.016,BRASS,ALLOY,6)
            ell((x,h-.326,z),(.343,.427,.343),FOAM,ENAMEL,14,9)
            cuff((x,h-.324,z),.363,.159,WHITE,COAT)
            cuff((x,h-.366,z),.368,.052,AQUA,LIGHT)
            cuff((x,h+.033,z),.19,.047,WHITE,COAT,14)
            cuff((x,h+.071,z),.148,.038,EDGE,ALLOY,14)
            cuff((x,h+.119,z),.092,.067,BRONZE,ALLOY,10)
            cyl((x,h,z),(x,h+.294,z),.029,BRASS,ALLOY,7)
            cuff((x,h+.275,z),.078,.042,BLACK,ENAMEL,10)
            ell((x,h+.341,z),(.085,.096,.085),SOUNDING,LIGHT,9,5)


def sonar():
    """Collector fins and the calibrated acoustic sweep turn as one."""
    for i in range(3):
        with place(O,pitch(pi/2)):
            band(.47+.209*i,0,.032,.057,SOUNDING,LIT,32)
    for j in range(3):
        with place(O,roll(j*tau/3)):
            beam((0,.149,0),(0,.876,0),.051,.113,EDGE,ALLOY)
            for i in range(3):
                x=.496+i*.168
                ell((0,x,.064),(.146+.042*i,.046,.073),MILK if i%2 else AQUA,LIGHT,10,5)
    ell(O,(.301,.301,.178),AQUA,LIGHT,20,10)
    disc((0,0,.226),.104,BRASS,ALLOY,.071,16)
    disc((0,0,.238),.061,HONEY,LIGHT,.071,12)
