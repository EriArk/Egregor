# SPDX-License-Identifier: GPL-3.0-or-later
"""The stock reserve, a striped shop awning and interchangeable pantries."""
from join import *


def flour():
    # Flat-bottom linen sack. The top is gathered with a small twist of cord.
    turn(O, [(0.,.174,.69),(.021,.246,.86),(.091,.281),(.203,.264),
             (.249,.226),(.309,.07,.89),(.326,.052,.83),(.367,.106),
             (.382,.089),(.365,.066,.71),(.342,0,.58)], MILK, CANVAS, 16, False, (1., .67))
    for i in range(8):
        with place(O,yaw(i*pi/4)):
            ell((0,.358,.058),(.036,.031,.02),SOFT,CLOTH,7,4,.17)
    for y in (.31,.326):
        hoop((0,y,0),.063,.011,CHERRY,WOOD,12,5)
    for s in SIDES:
        with place((s*.131,.261,.012), roll(-s*.84)):
            ell(O,(.045,.084,.045),SOFT,CLOTH,8,4,.18)
        tube([(0,.32,.052),(s*.109,.30,.051),(s*.141,.275,.048)],
             .009,APRON,CLOTH,5)
    for y,r in ((.047,.265),(.221,.254)):
        turn(O, [(y,r),(y+.012,r+.003 if y < .12 else r-.009)], GLAZED,TINT,16,False,(1,.68))
    ell((0,.137,.171),(.094,.081,.013),APRON,CLOTH,12,5,.14)
    sprig(0,.076,.185,.655,.17,MILK,CLOTH)


def pantry():
    box((-1.097,1.301,-2.306),(2.944,2.602,.118), WALNUT, WOOD, .017)
    box((-.617,.46,-1.988),(1.932,.92,.579),BARK,WOOD,.012)
    for ix in range(7):
        for iy in range(5):
            x,y = -1.45+ix*.279,1.03+iy*.243
            box((x, y, -2.231),(.276,.241,.053),
                shade("8da4aa" if iy!=1 else "779599",rr(.89,1.06)),LOCAL,.008)
            if iy==1:
                medallion((x,y,-2.202),.062,.083,"c8b591",ENAMEL)
    box((-.613,.913,-1.95),(1.992,.089,.651),MAPLE,WOOD,.012)
    plank((-.604,2.093,-2.19),(1.974,.077,.074),DULL,ALLOY)
    # Two tall supports, with an opaque drum housing for the tambour.
    box((BINS,.494,-1.442),(.976,.988,1.62),WALNUT,WOOD,.016)
    box((BINS,1.682,-1.726),(.957,1.446,.98),BARK,WOOD,.023)
    for s in SIDES:
        x = BINS+s*.447
        box((x,1.723,-.906),(.077,1.371,.621),CHERRY,WOOD,.013)
        box((x,1.69,-.565),(.058,1.445,.094),BARK,WOOD,.009)
        plank((x,1.7,-.513),(.018,1.408,.012),GILT,ALLOY)
    for i in range(4):
        y = 1.095+i*.425
        box((BINS,y-.027,-.901),(.864,.054,.585),MAPLE,WOOD,.009)
        box((BINS,y-.021,-.607),(.814,.022,.014),DULL,ALLOY,.003)
        medallion((BINS,y-.027,-.594),.053,.02,GILT)
    box((BINS,2.514,-.551),(1.024,.256,.081),GLAZED,LOCAL,.016)
    box((BINS,2.409,-.51),(1.038,.026,.037),GILT,ALLOY,.006)
    for i in range(-3,4):
        medallion((BINS+i*.119,2.487,-.508),.048,.036,GILT if i%2==0 else MILK)
    tambour(BINS, 1.021, 2.393, -.567, .861, 17, SHUTTER)
    awning()
    clerestory()


def awning():
    # Canvas stretched over a projecting iron frame. Rear is bolted to the wall.
    for x in (-2.492,.245):
        box((x,2.846,-2.174),(.093,.527,.166),MAPLE,WOOD,.014)
        beam((x,2.586,-2.183),(x,2.653,-.66),.051,.058,DULL,ALLOY,.006)
        beam((x,2.961,-2.182),(x,2.56,-1.358),.045,.048,DULL,ALLOY,.006)
    cyl((-2.545,2.631,-.624),(.302,2.631,-.624),.047,GILT,ALLOY,12)
    for x in (-2.537,.294):
        ell((x,2.631,-.624),(.042,.069,.067),GILT,ALLOY,10,6,.25)
    # Knitted scallops across the valance. Their bottom stays above the worker.
    m = 13
    step = 2.804/m
    for i in range(m):
        x = -2.525+(i+.5)*step
        mat,c = (TINT,GLAZED) if i%2==0 else (CANVAS,MILK)
        path = [(-2.24,3.121),(-2.07,3.082),(-1.58,2.83),(-1.11,2.722),
                (-.716,2.699),(-.599,2.666),(-.56,2.627),(-.56,2.543)]
        mesh = meshes[mat]
        last = []
        for j,(z,y) in enumerate(path):
            za,ya = path[max(j-1,0)]
            zb,yb = path[min(j+1,len(path)-1)]
            normal = norm((0.,zb-za,ya-yb))
            row = [mesh.vertex((x+s*step*.5, y, z), normal, shade(c, .86+.14*j/7), s*.25, z)
                   for s in SIDES]
            if last:
                mesh.connect(last,row)
            last = row
        # Two-sided fabric edge bends over the outer rod.
        coords = [(x+.5*step*cos(a),2.543+.104*sin(a),-.56)
                  for a in (pi+k*pi/10 for k in range(11))]
        mid = mesh.vertex((x,2.544,-.56), Z, c, 0., 0.)
        ids = [mesh.vertex(p,Z,shade(c,.92),p[0],p[1]) for p in coords]
        for j,k in zip(ids, ids[1:]):
            mesh.tri(mid, j, k)
        tube(coords,.007,GILT,CLOTH,5)
    tube([(-2.53,2.544,-.56),(.277,2.544,-.56)],.009,GILT,CLOTH,6)


def cup(x,y,z,r,c,mat=ENAMEL):
    turn((x,y,z),[(0.,r*.58,.78),(.25*r,r*.79,.9),(.57*r,r),(.7*r,r),
                  (.72*r,.935*r),(.27*r,.718*r,.76),(.21*r,0,.68)], c,mat,14,False)
    hoop((x,y+.694*r,z),r,.008,GILT,ALLOY,14,4)


def copper(x,y,r):
    # Used pans hang by their handles. Satin bases are darker in the recess.
    with facing((x,y,-2.057)):
        turn(O,[(-.077,.93*r),(-.053,r),(.023,r*.98),(.044,r*.8)],DULL,ALLOY,20)
        hoop((0,.041,0),.81*r,.012,GILT,ALLOY,20,5)
        turn(O,[(.044,.747*r),(.049,.71*r)],"a84e2c",ALLOY,18)
    beam((x,y+r-.024,-2.065),(x,2.214,-2.065),.045,.046,CHERRY,WOOD,.009)
    border((x,2.237,-2.065),.039,.008,DULL,ALLOY,10)
    cyl((x,2.265,-2.206),(x,2.265,-2.006),.013,GRAPHITE,ALLOY,7)


def tins(x,z):
    # Lidded jars for odds and ends. No loose measures in the pantry.
    for i in range(3):
        with place((x+.19*i,.958,z)):
            h = .125+.032*i
            turn(O,[(0,.065),(.021,.083),(h-.01,.083),(h,.067)],
                 MILK if i!=1 else GLAZED,TINT if i==1 else ENAMEL,12)
            turn((0,h,0),[(0,.084),(.016,.084),(.022,.019),(.042,.014)],DULL,ALLOY,12)


def hanging(x):
    # Fruitwood peels rest on the back bracket by their handles.
    for i in range(2):
        with place((x+i*.194,.958,-1.872-.147*i),roll(-.084+i*.149)):
            box((0,.267,0),(.244,.528,.054),CHERRY if i else MAPLE,WOOD,.024)
            box((0,.771,0),(.075,.547,.054),CHERRY if i else MAPLE,WOOD,.019)
            button((0,1.007,.026),.019,GILT)
            for s in SIDES:
                beam((.027*s,.55,0),(.104*s,.498,0),.041,.052,CHERRY if i else MAPLE,WOOD,.004)


def lamp(x, z):
    # A low round shop light hung off the frame, well clear of both ears.
    cyl((x,2.597,z),(x,2.776,z),.015,GRAPHITE,ALLOY,8)
    turn((x,2.605,z),[(-.178,.151),(-.146,.156),(-.063,.059),(0,.04)],
         GLAZED,LOCAL,16)
    hoop((x,2.433,z),.15,.012,GILT,ALLOY,16,5)
    ell((x,2.432,z),(.104,.089,.104),LAMP,LIGHT,14,6,.11)


def gallery():
    # The copper wall and neat nested bowls of an open kitchen.
    plank((-.627,2.27,-2.16),(1.832,.116,.098),CHERRY)
    for x,y,r in [(-1.302,1.8,.202),(-.885,1.68,.184),(-.449,1.84,.213),(-.036,1.694,.167)]:
        copper(x,y,r)
    tins(-1.345,-1.907)
    for i in range(3):
        cup(-.208,.958+.067*i,-1.919,.21,GLAZED if i%2 else MILK,TINT if i%2 else ENAMEL)
    lamp(-1.26,-1.51)


def elbow():
    # Staggered shelves with stacked bamboo steamers and the peel rest.
    for i in range(2):
        box((-1.049+i*.93,1.548+.47*i,-1.952),(.92,.058,.494),MAPLE,WOOD,.014)
    for x,y,m in [(-1.317,1.577,3),(-.903,1.577,2),(-1.281,.96,1)]:
        for i in range(m):
            y0 = y+.122*i
            turn((x,y0,-1.899),[(0,.179,.69),(.019,.186),(.12,.184)],"f3b875",WOOD,16)
            stripe((x,y0+.028,-1.899),.187,.017,CHERRY,WOOD,16)
        with place((x,y0+.119,-1.903), pitch(-pi/2)):
            loop(O,.073,.052,.012,GILT)
    hanging(-.328)
    for x in (-.36,.016):
        cup(x,2.047,-1.959,.176,GLAZED,TINT)
    lamp(-.137,-1.481)


def mews():
    # Round proofing baskets, pierced with woven radial bands, beside a
    # cupboard of cooling racks and the two wooden paddles for the peel.
    hanging(-1.239)
    plank((-.176,1.547,-2.191),(.763,1.19,.077),BARK)
    for i in range(2):
        box((-.544+.735*i,1.546,-1.972),(.044,1.179,.437),CHERRY,WOOD,.009)
    for i in range(7):
        box((-.173,1.037+i*.178,-1.936),(.68,.03,.364),DULL,ALLOY,.006)
        loop((-.173,1.037+i*.178,-1.756),.116,.042,.009,GILT)
    for x,y,r in [(-1.222,2.102,.179),(-.841,1.896,.156)]:
        with facing((x,y,-2.072)):
            turn(O,[(-.075,.82*r),(.032,r),(.04,.9*r),(-.026,.0)],MAPLE,WOOD,20,False)
            for i in range(3):
                hoop((0,.007+.016*i,0),r*(.61+.166*i),.013,SOFT,WOOD,18,5)
    lamp(-.809,-1.495)


def clerestory():
    # The back of the valance is a vented timber rack, continuous with the
    # pantry. The light hangs from a transverse batten under the stretched roof.
    box((-1.113,2.864,-2.292),(2.819,.589,.135),BARK,WOOD,.012)
    for i in range(12):
        x=-2.408+.234*i
        box((x,2.826,-2.216),(.22,.445,.052),shade(CHERRY,rr(.81,1.01)),WOOD,.011)
    for i in range(3):
        x=-2.025+.913*i
        box((x,2.812,-2.177),(.746,.304,.035),BARK,WOOD,.01)
        for j in range(4):
            with place((x,2.71+j*.067,-2.134),pitch(.46)):
                box(O,(.693,.038,.065),MAPLE,WOOD,.008)
        for s in SIDES:
            plank((x+.386*s,2.81,-2.152),(.035,.349,.076),DULL,ALLOY)
            button((x+.386*s,2.792,-2.111),.018,GILT)
    box((-1.11,2.582,-2.199),(2.779,.055,.144),DULL,ALLOY,.007)
    plank((-1.117,2.702,-1.496),(2.784,.071,.094),CHERRY)
    for x in (-2.464,.208):
        box((x,2.692,-1.496),(.066,.098,.151),GILT,ALLOY,.012)
    for x in (-1.543,-.277):
        bar((x,2.687,-1.451),(x,2.615,-.635),.027,DULL)
