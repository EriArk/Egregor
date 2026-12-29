# SPDX-License-Identifier: GPL-3.0-or-later
"""The lifting propagator, roller shades, capillary pump and insulated glass."""
from ware import *
from leafwork import blade

DIAL=(.312,1.086,.161)
AXLE=(.318,1.542,.02)
CISTERN=(.313,0.,-.238)


def root_bowl():
    # A turned ceramic basin with dark compost, brazed edge and scalloped feet.
    f.turn(f.O,[(.8,.387),(.821,.449),(.865,.465),(.921,.418),
                (.978,.414),(1.016,.441),(1.032,.392)],SALT,PAINT,24)
    for y,r,w,c in ((.829,.448,.018,COPPER),(.932,.422,.011,GOLD),(1.007,.434,.021,HONEY)):
        f.hoop((0,y,0),r,w,c,BRASS,24,5)
    f.turn(f.O,[(1.018,.336),(1.038,.305),(1.048,.243)],"623236",LOAM,20)
    f.hoop((0,1.033,0),.318,.018,COPPER,BRASS,18,5)
    for i in range(12):
        a=(i+.5)*tau/12.
        with f.place(f.O,f.yaw(a)):
            medallion((0,.889,.444),f.Z,.018,.038,HONEY,BRASS,7)
            pin((0,.889,.46),f.Z,.02,.011,ICE,SIGNAL,6)
            if i%2==0:
                pin((0,1.024,.263),f.Y,.021,.038,BIRCH,SEED,6)


def shutter(s):
    # Narrow louvres slide *around* the glass. Bilateral marquetry when
    # shut, slim edge profile when open. The runners sit outside the bell.
    group=WEST if s<0 else EAST
    def pos(a,h,r=.414):
        return s*sin(a)*r,h,r*cos(a)
    for i in range(7):
        a=.013+.209*i
        b=a+.203
        m=f.meshes[group+WOOD]
        prev=[]
        for j in range(4):
            t=a+(b-a)*j/3.
            r=.411 if j in (0,3) else .416
            k=.724 if j==0 else .911 if j==3 else 1.
            tone=f.shade((OAK,"c98145",BIRCH)[i%3],k)
            normal=pos(t,.0,1.)
            row=[m.vertex(pos(t,h,r),normal,tone,j/3.,h) for h in (1.058,1.61)]
            if prev:
                m.connect(prev,row)
            prev=row
    for h in (1.067,1.588):
        wire([pos(.016+j*.146,h,.415) for j in range(11)],.016,GOLD,group+BRASS,6)
    for a in (.034,1.454):
        wire([pos(a,1.046),pos(a,1.625)],.016,BRONZE,group+BRASS,6)
    # Enamel sprig; each section follows the curved tambour.
    wire([pos(.142+j*.109,1.118+j*.048,.421) for j in range(10)],.008,CREAM,group+GLAZE,4)
    for j in range(6):
        t=.205+j*.14
        h=1.155+j*.061
        a=t+(.021 if j%2==0 else .344)
        blade(pos(t,h,.426),pos(a,h+(.134 if j%2==0 else .017),.426),.034,
              MINT if j%2==0 else TEAL,"orchard",group,pos(t,0.,1.),.054,.038,False,GLAZE)


def hood():
    # A single piston moves the cap, heater, diffuser and two retaining ribs.
    f.hoop((0,1.041,0),.377,.016,COPPER,BELL+BRASS,24,6)
    f.hoop((0,1.073,0),.38,.008,GOLD,BELL+BRASS,24,4)
    for s in SIDES:
        a=2.029*s
        wire([(r*sin(a),h,r*cos(a)) for h,r in
              ((1.043,.38),(1.511,.385),(1.643,.358),(1.738,.291),(1.815,.154))],
             .012,COPPER,BELL+BRASS,6)
    f.turn(f.O,[(1.781,.097),(1.796,.178),(1.824,.19),(1.863,.122),
                (1.917,.088),(1.931,.063)],SALT,BELL+PAINT,18)
    f.hoop((0,1.811,0),.188,.016,GOLD,BELL+BRASS,20,5)
    f.turn(f.O,[(1.754,.128),(1.777,.14),(1.802,.095)],GOLD,BELL+BRASS,16)
    f.ell((0,1.756,0),(.106,.039,.106),ICE,BELL+SIGNAL,14,5)
    for i in range(6):
        a=tau*i/6.
        pin((.109*cos(a),1.731,.109*sin(a)),f.Y,.016,.033,BRONZE,BELL+BRASS,7)
    pin((0,1.893,0),f.Y,.054,.464,"ddd6bb",BELL+IRON,12)
    for y in (1.927,1.972):
        f.hoop((0,y,0),.061,.012,HONEY,BELL+BRASS,12,4)


def gantry():
    for s in SIDES:
        x=.505*s
        pin((x,.8,0),f.Y,.026,1.318,COPPER,BRASS,9)
        for y in (.8,1.965):
            f.turn((x,y,0),[(0,.044),(.052,.044),(.061,.037),(.123,.036),
                             (.151,.03)],GOLD,BRASS,9)
        wire([(x,2.076,0),(x*.917,2.203,0),(x*.474,2.332,0),(x*.101,2.358,0)],
             .042,COPPER,BRASS,7,3)
        # Inner return pipes feed the centre swivel.
        wire([(x,1.978,0),(x*.773,2.085,0),(x*.687,2.202,0),(.092*s,2.248,0)],
             .017,GOLD,BRASS,6,2)
        with f.place((x,2.119,0),f.roll(-s*.273)):
            droplet(f.O,(.062,.091,.063),MINT,SIGNAL,4,8)
    f.turn(f.O,[(2.199,.093),(2.237,.116),(2.286,.076),(2.357,.087),
                (2.409,.121),(2.457,.08),(2.497,.04)],LAGOON,GLAZE,14)
    pin((0,2.408,0),f.Y,.063,.297,COPPER,BRASS,10)
    for y,r in ((2.216,.108),(2.398,.113),(2.693,.062)):
        f.hoop((0,y,0),r,.016,GOLD,BRASS,14,5)
    # Opening bud at the hydraulic cylinder crown.
    droplet((0,2.769,0),(.085,.148,.079),HONEY,LIGHT,5,12)
    for s in SIDES:
        for side in SIDES:
            blade((0,2.493,side*.014),(s*.237,2.782,side*.087),.086,
                  JADE if side==1 else TEAL,"orchard",0,f.Z,.357,side*.738,False,GLAZE)
        wire([(s*.043,2.491,0),(s*.203,2.531,.021),(s*.301,2.662,.016),
              (s*.297,2.737,.0)],.015,GOLD,BRASS,5,2)


def sprinkler():
    # Counterweighted inspection halo with six lenses. Between the shutter
    # ribs and the guide rods; the actual mist falls *inside* the dome.
    f.hoop((0,1.646,0),.458,.014,GOLD,SPRAY+BRASS,28,5)
    f.hoop((0,1.674,0),.458,.009,COPPER,SPRAY+BRASS,28,4)
    for s in SIDES:
        x=.505*s
        pin((x,1.607,0),f.Y,.041,.105,LAGOON,SPRAY+GLAZE,10)
        for h in (1.619,1.701):
            f.hoop((x,h,0),.04,.008,GOLD,SPRAY+BRASS,10,4)
    for j in range(8):
        with f.place(f.O,f.yaw(tau*(j+.5)/8.)):
            medallion((0,1.654,.451),f.Z,.021,.038,COPPER,SPRAY+BRASS,8)
            f.ell((0,1.654,.471),(.026,.026,.019),MINT,SPRAY+SIGNAL,7,4)


def cistern():
    with f.place(CISTERN):
        f.turn(f.O,[(.8,.153),(.848,.171),(.994,.126),(1.043,.139)],
               LAGOON,GLAZE,14)
        f.turn(f.O,[(1.037,.104),(1.636,.104),(1.649,.096)],"11bace",WATER+TANK,14)
        f.turn(f.O,[(1.737,.125),(1.758,.13),(1.824,.067),(1.849,.037)],HONEY,BRASS,14)
        for y in (1.041,1.731):
            f.hoop((0,y,0),.124,.018,GOLD,BRASS,14,5)
        for s in SIDES:
            pin((.117*s,1.,0),f.Y,.015,.757,HONEY,BRASS,7)
        for j in range(8):
            length=.042 if j%3 else .076
            f.box((-.059,1.114+j*.074,.111),(length,.012,.026),CREAM,GLAZE,0.)
    wire([(.313,1.822,-.238),(.313,2.057,-.233),(.432,2.167,-.183),
          (.607,2.137,-.01)],.03,BRONZE,BRASS,7,3)
    wire([(.313,.94,-.098),(.312,.979,.083),(.312,1.108,.103)],.046,
         COPPER,BRASS,7,2)
    wire([(.342,.9,-.115),(.383,.895,.191),(.549,.882,.254),
          (.794,.896,.215)],.024,HONEY,BRASS,6,2)


def gauge():
    with f.place(DIAL):
        medallion((0,0,-.097),f.Z,.082,.154,BRONZE,BRASS,18)
        pin((0,0,-.031),f.Z,.134,.031,CREAM,GLAZE,22)
        collar((0,0,-.003),f.Z,.137,.016,GOLD,BRASS,22)
        for j in range(11):
            with f.place(f.O,f.roll((j-5)*.416)):
                f.box((0,.102,.003),(.013,.033 if j%2==0 else .022,.007),
                      BERRY if j>8 else TEAL if j<3 else INK,IRON,0.)
        f.box((0,.037,.011),(.014,.124,.013),BERRY,NEEDLE+GLAZE,.004)
        pin((0,0,.009),f.Z,.025,.02,BRONZE,BRASS,9)
    with f.place(AXLE):
        pin((0,0,-.247),f.Z,.039,.303,BRONZE,BRASS,10)
        collar(f.O,f.Z,.171,.021,COPPER,WHEEL+BRASS,18,6)
        for j in range(5):
            with f.place(f.O,f.roll(j*tau/5.)):
                f.box((0,.096,0),(.027,.161,.028),BIRCH,WHEEL+WOOD,.006)
                if j==0:
                    pin((0,.17,-.022),f.Z,.026,.107,GOLD,WHEEL+BRASS,9)
                    medallion((0,.17,.088),f.Z,.053,.034,POPPY,WHEEL+GLAZE,9)
        medallion((0,0,.016),f.Z,.05,.067,HONEY,BRASS,10)
        pin((0,0,.058),f.Z,.037,.023,ICE,SIGNAL,10)


def engine():
    cistern()
    gauge()
    with f.place(BULB):
        root_bowl()
        gantry()
        for s in SIDES:
            shutter(s)
        hood()
        sprinkler()


def glass():
    f.turn(BULB,[(1.04,.376),(1.171,.378),(1.507,.378),(1.599,.364),
                 (1.664,.339),(1.723,.302),(1.769,.239),(1.808,.164)],
           "afffe9",BELL+PANE,32,False)
    f.turn(CISTERN,[(1.038,.119),(1.731,.119)],"88def0",TANK+PANE,16,False)


def drops():
    rng=Random(1979)
    with f.place(BULB):
        # Each bead follows a parabolic trajectory from one of six jets.
        m=f.meshes[BELL+DRIP]
        for i in range(30):
            a=tau*(i%6)/6.
            p=(.109*cos(a),1.731,.109*sin(a))
            delay=(i+rng.uniform(.034,.958))/30.
            rows=[]
            for y,r in ((-.02,.0001),(-.008,.0074),(.007,.005),(.027,.0001)):
                row=[]
                for j in range(5):
                    n=(cos(j*pi/2.),0.,sin(j*pi/2.))
                    point=f.madd(f.add(p,(0,y,0)),n,r)
                    row.append(m.vertex(point,n,ICE,delay,.5+y*15.))
                if rows:
                    m.connect(rows,row)
                rows=row
        # Three mist flutes fall away under the leaves and fade before the soil.
        for i in range(3):
            with f.place(f.O,f.yaw(tau*i/3.)):
                f.turn((0,0,.092),[(1.066,.203),(1.512,.093),(1.728,.039)],
                       ("8dffef","fff2ab","9cfff0")[i],BELL+SHAFT,10,False)
        f.turn(f.O,[(1.031,.297),(1.125,.331),(1.207,.275)],MINT,HALO,20,False)
