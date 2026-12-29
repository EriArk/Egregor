# SPDX-License-Identifier: GPL-3.0-or-later
"""Four places, covered salver, flower cruet and a self-tipping tea cradle."""
from math import pi, tau, sin, cos
from pantry import preserve
from pottery import (f, PALETTES, band, cup, curved, ellipse, fluted, leaf, plate, flower,
                     whisk, SERVER, THREAD, BRASS, RUSH, CUP, GLAZE, LACQUER, PAINT, LINEN,
                     WOOD, LEAF, TEA, GOLD, BRONZE, HONEY, GREEN, MOSS, CREAM, MILK,
                     BLACK, BARK)

PIVOT = (-.589,.233,-.098)
BOWL = (-.589,.013,.208)


def weave(w):
    # The outer braid is a continuous curve, safely behind the hand space.
    f.turn(f.O,[(0,1.2,.62),(.004,1.217,.74),(.007,1.21,.96)],w.cloth,LINEN,
           54,sc=(1.,.515))
    for rad,d,color in ((1.197,.0065,w.thread),(1.152,.0035,CREAM),
                        (1.12,.005,w.lip)):
        ellipse((0,.009,0),rad,d,color,LINEN,56,.515,4)
    for j in range(56):
        a = tau*j/56
        if abs(sin(a))>.985:
            continue
        with f.place((1.172*cos(a),.009,1.172*.515*sin(a)),f.yaw(-a+.46)):
            f.ell(f.O,(.016,.003,.006),MILK,THREAD+LINEN,5,3)
    # A cross-runner catches a small square of the light in front of
    # each pair of spoons. The end threads are twisted in two colours.
    f.rounded((0,.01,0),(2.24,.009,.474),w.lip,LINEN,.083,.003,3)
    for s in (-1,1):
        for i in (0,1):
            x,z = 1.071-i*.026,.229-i*.018
            f.tube([(-x,.015,s*z),(x,.015,s*z)],.004,w.thread if i else CREAM,LINEN,4)
        for i in range(10):
            z = -.18+.04*i
            f.tube([(s*1.10,.013,z),(s*1.142,.011,z+.004),(s*1.166,.009,z-.003)],
                   [.005,.006,.002],MILK if i%2 else w.thread,RUSH,4)


def favour(w):
    # Fold the linen into an envelope. Two curved edges roll down over
    # the tucked corner. A pressed flower pins it.
    f.rounded((0,.007,0),(.134,.014,.137),w.cloth,LINEN,.011,.004,3)
    for s in (-1,1):
        x = .063*s
        f.tube([(x,.008,-.057),(x,.012,0),(x,.008,.058)],
               [.006,.006,.005],w.cloth,LINEN,5)
        f.tube([(.049*s,.014,-.057),(.049*s,.016,0),(.049*s,.014,.061)],
               .0026,w.thread,LINEN,5)
    hem = [(-.064,.014,-.056),(-.037,.021,-.016),(0,.019,.025),
           (.039,.018,-.009),(.064,.015,-.056)]
    m = f.meshes[LINEN]
    anchor = m.vertex((0,.015,-.063),(0,1.,-.04),w.cloth,.5,.0)
    last = None
    for i,p in enumerate(hem):
        k = m.vertex(p,(.18*sin(3*i),1.,-.04),f.shade(w.cloth,1.21),i*.25,1.)
        if last is not None:
            m.tri(anchor,last,k)
        last = k
    f.tube(hem,.0021,w.thread,LINEN,5)
    with f.place((0,.019,0),f.yaw(.72)):
        leaf((-.048,0,0),(.064,.027,.012),.021,GREEN,axis=f.Z,vein=True)
        flower((0,.017,0),.028,w.accent,HONEY,5)


def setting(w, radius):
    side = radius>.15
    # Leave the side rims for hands. Guests carry their own drinkware.
    ellipse((0,.002,0),radius*.965,.004,BRONZE,RUSH,22,.99,4)
    plate(f.O,radius,CREAM,w.body,1.,24)
    f.hoop((0,radius*.103,0),radius*.61,radius*.011,w.accent,PAINT,18,4)
    with f.place((0,.095*radius,0),f.yaw(.29)):
        favour(w)
    whisk((radius+.035,-.003,.0),pi-.06)
    if side:
        for d in (-.011,.011):
            a = (-radius-.036+d,.001,-.112)
            b = (-radius-.036+1.3*d,.004,.104)
            f.tube([a,b],[.0027,.0057],BARK,WOOD,6)
            f.cyl(f.mix(a,b,.79),f.mix(a,b,.9),.006,GOLD,BRASS,6)


def rocker(w):
    # The balance axle passes through two real fork uprights. Its spout
    # sweeps forward above the receiving bowl without entering the lip.
    x,y,z = PIVOT
    f.rounded((x,.025,z),(.297,.021,.261),BARK,WOOD,.043,.005,3)
    f.rounded((x,.036,z),(.283,.009,.247),w.lip,LACQUER,.039,.003,3)
    for s in (-1,1):
        cx = x+s*.128
        f.tube([(cx,.04,z-.098),(cx,.069,z-.022),(cx,y,z),
                (cx,.072,z+.037),(cx,.042,z+.098)],
               [.014,.016,.009,.016,.014],GOLD,BRASS,8)
        f.cyl((x+.083*s,y,z),(x+.147*s,y,z),.018,BRONZE,BRASS,12)
        f.ell((x+.147*s,y,z),(.008,.019,.019),GOLD,BRASS,10,4)
    with f.place(PIVOT):
        f.turn(f.O,[(-.1,.057,.43),(-.086,.079,.78),(-.031,.104,.97),
                    (.038,.111,1.),(.066,.097),(.078,.056)],w.body,SERVER+GLAZE,22)
        f.hoop((0,-.066,0),.091,.005,GOLD,SERVER+BRASS,20,5)
        f.hoop((0,.042,0),.109,.004,MILK,SERVER+PAINT,20,5)
        f.turn(f.O,[(.071,.067),(.081,.072),(.094,.047),(.098,.01)],
               w.lip,SERVER+GLAZE,16)
        f.ell((0,.104,0),(.018,.015,.018),GOLD,SERVER+BRASS,9,4)
        arc = curved([(0,.037,-.086),(0,.067,-.149),(0,-.006,-.163),
                      (0,-.066,-.077)],4)
        f.tube(arc,.011,w.lip,SERVER+GLAZE,8)
        spout = [(0,-.036,.069),(0,-.004,.118),(0,.049,.142),(0,.082,.178)]
        f.tube(spout,[.036,.029,.018,.02],w.body,SERVER+GLAZE,10)
        f.cyl((0,.075,.171),(0,.082,.178),.022,GOLD,SERVER+BRASS,12)
        f.cyl((0,.082,.178),(0,.083,.179),.015,BLACK,SERVER+LACQUER,10)
        for j in range(7):
            with f.place(f.O, f.yaw(j*tau/7)):
                f.ell((0,.007,.108),(.012,.018,.006),w.accent,SERVER+PAINT,7,4,.23)
    # A common pouring bowl belongs to the stand. No duplicate character cups.
    cup(BOWL,.098,.097,CREAM,w.body)
    band((x,.093,BOWL[2]),.084,.004,"a64b19",CUP+TEA,22)
    f.hoop((x,.096,BOWL[2]),.08,.002,MILK,CUP+TEA,24,4)


def cruet(w, kind):
    x = .611
    # A wildflower cuts the silhouette of three squat spice jars.
    f.turn((x,.016,-.117),[(0,.067),(.025,.083),(.116,.079),(.17,.041),(.193,.035)],
           w.lip,GLAZE,16)
    f.hoop((x,.208,-.117),.036,.005,GOLD,BRASS,16,4)
    for j in range(3):
        s = j-1
        p = (x+.063*s,.363-.062*abs(s),-.128+.044*sin(j*2.45))
        f.tube([(x,.192,-.117),(x+s*.012,.253,-.117),p],.003,MOSS,LEAF,5)
        with f.place(p,f.pitch(.58)):
            flower(f.O,.041 if s else .052,w.accent if s else CREAM,HONEY,6)
        leaf((x,.211,-.117),(x+s*.119,.303,-.055+.043*s),.032,GREEN,axis=f.Z)
    for j in range(2):
        x0,z = (.55,.063) if j==0 else (.661,.167)
        cup((x0,.016,z),.084,.075,CREAM,w.body,w.berry if j else w.fruit)
        for i in range(5):
            preserve(kind,j==1,(x0+.043*cos(i*2.4),.083,z+.043*sin(i*2.4)),i*2.4)
        f.tube([(x0,.064,z),(x0+.042,.107,z-.023),(x0+.079,.18,z-.051)],
               [.006,.004,.006],GOLD,BRASS,6)


def table(kind):
    w = PALETTES[kind]
    weave(w)
    for s in (-1,1):
        with f.place((s*.964,.016,0),f.yaw(s*pi/2)):
            setting(w,.165)
        with f.place((.092 if s<0 else 0,.008,s*.478),f.yaw(pi if s<0 else 0)):
            setting(w,.144)
    rocker(w)
    cruet(w,kind)
    # Communal dish stands well above the low place settings.
    f.turn((0,.015,0),[(0,.316,.46),(.019,.342,.78),(.04,.291,.97),
                      (.061,.258),(.082,.302)],w.lip,GLAZE,30,sc=(1.,.69))
    for r,y in ((.337,.036),(.276,.065),(.3,.095)):
        ellipse((0,y,0),r,.006,GOLD,BRASS,28,.69)
    plate((0,.097,0),.424,CREAM,w.body,.69,36)
    for s in (-1,1):
        ellipse((s*.421,.162,0),.048,.0088,GOLD,BRASS,12,1.62)


def cover(kind):
    w = PALETTES[kind]
    lobes = {"orchard":10,"prism":8,"fen":7,"autumn":12}.get(kind,9)
    fluted(f.O,[(.143,.006,.41),(.148,.354,.63),(.168,.395,.75),(.21,.368,.9),
                (.288,.29,.99),(.337,.17,1.1),(.349,.041,1.06),(.351,.004,1.)],
            w.body,GLAZE,lobes,.055,.14,4*lobes,.679)
    for y,r in ((.176,.391),(.203,.371),(.327,.181)):
        ellipse((0,y,0),r,.006,GOLD,BRASS,32,.679)
    band((0,.34,0),.063,.021,w.lip,GLAZE,16)
    for i in range(6):
        with f.place((0,.361,0),f.yaw(i*tau/6.)):
            leaf(f.O,(0,.048,.059),.021,w.accent,BRASS)
    f.ell((0,.386,0),(.043,.043,.043),GOLD,BRASS,12,6,.37)
