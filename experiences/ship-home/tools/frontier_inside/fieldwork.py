# SPDX-License-Identifier: GPL-3.0-or-later
"""Harvest, fishing and trail supply rooms."""
from joinery_mill import *
from craft import LEFT, RIGHT, shelves, display, grain_bin


def citrus(p,h):
    with place(p,village.uniform(h)):
        turn(O,[(0,.168),(.103,.194),(.237,.224),(.28,.226)],COPPER,POT,12)
        cuff((0,.254,0),.247,.046,TEAL,ENAMEL)
        cuff((0,.282,0),.211,.019,BARK,WOOD)
        tube([O,(.027,.384,0),(-.034,.587,.026),(.031,.807,-.018)],
             [.053,.036,.03,.022],OAK,WOOD,7)
        for j in range(8):
            a=2.41*j
            p=(-.034,.542+.041*j,.026)
            d=.304-.011*j
            q=(cos(a)*d,.647+j*.038,sin(a)*d)
            tube([p,mix(p,add(q,(0,-.116,0)),.49),q],[.027,.017,.009],OAK,WOOD,6)
            for i in range(11):
                with place(q,yaw(i*2.4)), place(B=roll(rr(.17,2.342))):
                    village.orchard.frond(rr(.114,.237),choose(['569840','95bd41','35944b','71ad3a']))
            for i in range(2):
                f=add(q,((i-.5)*.074,-.051-.063*i,.053))
                ell(f,(.052,.059,.051),'f1b326' if i%2 else 'ed732d',POT,9,5,.384)
                with place(add(f,(0,.049,0)),roll(.32)):
                    village.orchard.frond(.059,'95b337')


def nursery():
    with place(LEFT):
        citrus((-.19,0,-.041),2.007)
        for i,c in enumerate([RED,TEAL,CORAL,TEAL]):
            pottery((-.792+.514*i,0,.819),.153+.044*(i%2),c)
    with place(RIGHT):
        # Curved propagator, its sun lamp turning just above the seedlings.
        for s in SIDES:
            x=.953*s
            board((x,.092,0),(.277,.179,.742),TEAL,ENAMEL,.031)
            pts=[(x,.112,-.143),(x,1.219,-.143)]
            pts.extend([(x*cos(i*pi/20),1.219+.793*sin(i*pi/20),-.143) for i in range(1,11)])
            tube(pts,.066,TEAL,ENAMEL,8)
            tube([add(p,(0,0,.067)) for p in pts],.018,GOLD,ALLOY,6)
            dial((x,1.214,-.057),.148,.34*s)
        cyl((0,1.633,-.143),(0,2.033,-.143),.043,GOLD,ALLOY,8)
        for j in range(2):
            z=.554-.73*j
            if j:
                board((0,.261,z),(1.722,.521,.587),OAK,WOOD,.018)
            grain_bin((0,.52*j,z),1.683,.521)
            display("nursery",(0,.519*j+.212,z),1.183)
        pipe([(-.91,.166,-.279),(-.91,1.236,-.346),(-.761,1.351,-.348),
              (.761,1.351,-.348),(.91,1.236,-.346),(.91,.166,-.279)],.031)
    return add(RIGHT,(0,1.658,-.143))


def growlamp():
    cuff(O,.136,.181,BRASS,ALLOY,12)
    for j in range(6):
        with place(B=yaw(j*tau/6)):
            beam((.09,0,0),(.53,-.109,0),.038,.042,BRASS,ALLOY,.006)
            with place((.558,-.115,0),roll(-.38)):
                ell(O,(.159,.046,.089),TEAL,ENAMEL,10,4)
                ell((0,-.035,0),(.147,.032,.074),HONEY if j%2 else MINT,LIGHT,9,4)


def seedling():
    pottery((.059,0,0),.056,RED)
    ell((-.078,.049,0),(.068,.052,.063),'f8aa31',POT,10,6,.336)
    with place((-.078,.09,0),roll(-.682)):
        village.orchard.frond(.078,'90bc48')


def marlin(p,size):
    # Hung by the tail. Twin tapering gold-edged fins, a silver ventral
    # stripe and an upward hook on the dark side of each eye.
    with place(p,village.uniform(size)):
        turn(O,[(-1.347,.024),(-1.296,.127),(-1.161,.21),(-.862,.243),
                (-.591,.208),(-.38,.103),(-.272,.054),(-.167,.044)],'348aa1',ENAMEL,14,sc=(1.,.67))
        for s in SIDES:
            with place((s*.023,-.239,0),roll(-.98*s)):
                ell((0,.169,0),(.083,.263,.044),CORAL,POT,10,5)
            with place((s*.184,-.923,.006),roll(-.52*s)):
                ell((0,.131,0),(.07,.215,.04),OCHRE,POT,9,5)
            ell((s*.114,-1.153,.119),(.057,.062,.047),CREAM,PLAIN,9,5)
            ell((s*.114,-1.146,.153),(.039,.045,.028),INK,ENAMEL,9,5)
            ell((s*.118,-1.126,.174),(.014,.013,.01),WHITE,LIT,6,3)
        ell((.013,-.871,.119),(.125,.346,.053),'c7e0da',ENAMEL,10,6,.27)
        for j in range(4):
            with place((-.099,-.59-j*.116,.139),roll(-.464)):
                ell(O,(.081,.024,.019),'6af2c0',LIT,8,4)
        with place((0,-.221,0),pitch(.018)):
            cuff(O,.068,.061,HONEY,CANVAS,10)
        tube([(-.091,-1.277,.079),(0,-1.298,.084),(.091,-1.277,.079)],.013,INK,ENAMEL,5)


def fishery():
    with place(LEFT):
        # Drying gaff, reeved lines and a box of translucent ice chips.
        for s in SIDES:
            board((s*.922,1.007,-.236),(.143,2.041,.224),OAK,WOOD,.012)
            beam((s*.927,.092,.393),(s*.927,.907,-.204),.126,.154,TEAK)
            cuff((s*.922,1.942,-.236),.137,.179,GOLD,ALLOY,12)
        board((0,2.012,-.227),(2.112,.171,.228),TEAK,WOOD,.021)
        village.float_line((0,1.855,-.315),1.879,9,TEAL,True)
        grain_bin((0,0,.113),1.947,1.244,.391)
        # Five staggered rows sit on the false bottom. Leave clearance for
        # the corners of each turned chip inside the wooden slats.
        for row in range(5):
            for col in range(8):
                x = (col-3.5)*.223+.036*((row%2)-.5)+rr(-.009,.009)
                z = .113+(row-2)*.231+rr(-.008,.008)
                h = rr(.093,.146)
                w,d = rr(.144,.167),rr(.163,.184)
                with place((x,.324+h*.5,z),yaw(rr(-.179,.179))):
                    board(O,(w,h,d),choose(['9adffa','cefefb','8cd3ec']),ENAMEL,.027)
        cuff((0,1.987,.021),.137,.131,BRASS,ALLOY)
        board((0,2.022,-.031),(.189,.072,.462),BRASS,ALLOY,.011)
    with place(RIGHT):
        shelves([.241,1.138],OAK)
        for s in SIDES:
            x=s*.407
            with place((x,1.139,-.494)):
                grain_bin(O,.711,.379,.349)
                for i in range(3):
                    y=.37+.053*(i%2)
                    ell(((i-1)*.191,y,0),(.113,.129,.126),CORAL if i%2 else MINT,ENAMEL,9,5)
        for x in (-.841,.831):
            cyl((x,.233,-.41),(x,.999,-.41),.023,GOLD,ALLOY,8)
        display('fishery',(0,.249,-.391),1.171)
        with place((.141,-.018,.591),roll(pi*.5)):
            turn((.316,0,0),[(-.711,.264),(-.602,.231),(.603,.231),(.711,.264)],OAK,WOOD,14)
            for j in range(15):
                hoop((.316,(j-7)*.083,0),.238,.036,CREAM if j%3 else 'db8c38',CANVAS,14,5)
            for s in SIDES:
                cuff((.316,.723*s,0),.331,.098,TEAL,ENAMEL)
        with place((-.873,0,.232)):
            cuff((0,.381,0),.046,.778,BRASS,ALLOY,10)
            dial((0,.763,.041),.276,.13)
    return add(LEFT,(0,1.967,.002))


def catch():
    cyl((0,0,0),(0,-.12,0),.024,BRASS,ALLOY,8)
    cyl((-.68,-.119,0),(.68,-.119,0),.034,GOLD,ALLOY,10)
    for i,s in enumerate((-.516,.0,.516)):
        size=1. if i==1 else .762
        cyl((s,-.121,0),(s,-.181-.204*size,0),.012,CREAM,CANVAS,6)
        with place((s,-.159,0),yaw(.39*s)):
            marlin(O,size)


def silverfish():
    with place((-.128,.073,0),roll(pi/2)),place(B=pitch(pi*.053)):
        marlin(O,.188)


def lodge():
    with place(LEFT):
        shelves([.149,.931,1.672],OAK)
        for j in range(4):
            hue=[TEAL,RED,'6d8447',INDIGO][j]
            x=(j-1.5)*.411
            with place((x,.359,-.537),pitch(pi/2)):
                cyl((0,-.199,0),(0,.199,0),.189,hue,CANVAS,12)
                for i in range(3):
                    hoop((0,.193,0),.055+.052*i,.009,shade(hue,1.272),CANVAS,14,5)
                cuff((0,.116,0),.202,.054,TEAK,WOOD,14)
            board((x,1.167,-.564),(.342,.444,.324),hue,CANVAS,.07)
            for s in SIDES:
                board((x+s*.081,1.176,-.564),(.036,.46,.356),BRASS,ALLOY,.004)
        for s in SIDES:
            pottery((s*.591,1.672,-.542),.089,TEAL)
        display("lodge",(-.146,0,.506),1.366)
    with place(RIGHT):
        # Folded tent on a pine frame. The lamp hangs from its ridge pole.
        for s in SIDES:
            for z in (-.633,.428):
                beam((s*.913,.031,z),(-s*.094,2.097,z),.076,.076,TEAK)
            village.quad((s*.856,.017,-.699),(s*.856,.017,.402),(0,1.918,.402),(0,1.918,-.699),
                         norm((s,.43,0)), '73873c',CANVAS)
            m=meshes[CANVAS]
            m.tri(*[m.vertex(q,Z,shade('97a157',c),q[0],q[1]) for q,c in
                    (((0,1.911,.398),1.),((s*.847,.02,.413),.83),((s*.476,.679,.468),.63))])
            tube([(0,1.911,.403),(s*.46,.654,.468),(s*.835,.016,.481)],.018,HONEY,CANVAS,5)
            for j in range(3):
                a=(s*(.785-j*.14),.221+j*.29,.473)
                with place(a,roll(s*.48)):
                    board(O,(.091,.027,.022),CREAM,CANVAS,.004)
            for i in range(3):
                x=s*(.336+i*.217)
                h=.37+.069*i
                with place((x,0,.701),roll(-s*.228)):
                    turn(O,[(0,.043),(.114,.066),(h,.041)],TEAK,WOOD,8)
                    turn((0,.099,0),[(0,.167),(.176,.116),(.177,.141),(.306,.083),
                                     (.308,.101),(h,.002)],'446632' if i%2 else '749539',LEAF,8)
        cyl((0,1.912,-.742),(0,1.912,.699),.064,OAK,WOOD,8)
        for z in (-.614,.429,.654):
            with place((0,1.912,z),pitch(pi/2)):
                cuff(O,.094,.052,GOLD,ALLOY)
        village.float_line((0,1.289,.439),.602,4,JADE)
        board((0,.083,-.01),(1.322,.162,.607),BARK,WOOD,.047)
        board((0,.192,-.01),(1.215,.108,.562),RED,CANVAS,.041)
        with place((-.353,.284,0),pitch(pi/2)):
            cyl((0,-.254,0),(0,.254,0),.099,CORAL,CANVAS,12)
    return add(RIGHT,(0,1.896,.641))


def lantern():
    cyl((0,0,0),(0,-.454,0),.014,BRASS,ALLOY,6)
    with place((0,-.726,.014),village.uniform(1.716)):
        turn(O,[(-.165,.114),(-.079,.127),(.106,.117),(.151,.071)],HONEY,LIGHT,12)
        for s in SIDES:
            tube([(s*.074,-.131,0),(s*.146,-.097,0),(s*.163,.126,0),
                  (s*.09,.189,0),(0,.189,0)],.016,TEAL,ENAMEL,7)
        for y in (-.193,.113):
            cuff((0,y,0),.148,.061,COPPER,ALLOY)
            hoop((0,y+.026,0),.144,.012,GOLD,ALLOY,14,5)
        turn(O,[(.106,.143),(.163,.089),(.206,.066)],TEAL,ENAMEL,12)


def kit_roll():
    with place((0,.046,0),roll(pi/2)):
        cyl((0,-.116,0),(0,.116,0),.051,'829737',CANVAS,10)
        for s in SIDES:
            cuff((0,.073*s,0),.056,.021,DARK,WOOD,10)


RECIPES = {
    "nursery": (nursery, growlamp, seedling),
    "fishery": (fishery, catch, silverfish),
    "lodge": (lodge, lantern, kit_roll),
}
