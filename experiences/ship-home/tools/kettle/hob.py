# SPDX-License-Identifier: GPL-3.0-or-later
"""Kettles with a sprung petal valve and a mechanical thermometer."""
from math import pi, sin, cos, tau
from pottery import (f, PALETTES, fluted, curved, band, leaf, pin, LID, CRANK, PETAL, NEEDLE,
                     VALVE, LACQUER, SIGNATURE, WOOD, BRASS, GLAZE, CLAY, RUSH, LAMP, PAINT,
                     GOLD, HONEY, DARK, COPPER, BRONZE, BLACK, MILK, CREAM, INK)

# Body profile and stamped crease. The belly is closed by the raised
# lid seat. All heights are relative to the top of the hob.
SHAPE = {
    "orchard": ([(.046,.149),(.073,.191),(.154,.237),(.227,.238),
                 (.295,.205),(.328,.159)], 8,.041,.25),
    "autumn":  ([(.043,.157),(.072,.207),(.127,.245),(.226,.236),
                 (.291,.198),(.321,.153)], 10,.115,.0),
    "reed":    ([(.045,.14),(.09,.169),(.177,.209),(.252,.219),
                 (.284,.206),(.304,.163),(.334,.145)], 14,.032,.38),
    "prism":   ([(.04,.145),(.116,.237),(.229,.237),(.324,.151)], 8,.066,.0),
    "fen":     ([(.042,.15),(.069,.21),(.122,.241),(.176,.241),(.233,.211),
                 (.277,.179),(.321,.145)], 8,.067,.63),
    "steppe":  ([(.044,.157),(.079,.212),(.134,.236),(.197,.239),
                 (.286,.203),(.301,.154),(.327,.149)], 12,.025,.14),
    "ember":   ([(.043,.147),(.068,.219),(.108,.233),(.249,.229),
                 (.283,.211),(.32,.153)], 12,.046,.0),
}


def dial():
    # Stem, washer, shadowed inner dial, enamel scale and raised glass pin.
    pin((0,.198,.153),.071,BLACK,LACQUER,20,.086)
    pin((0,.198,.218),.092,BRONZE,BRASS,32,.039)
    pin((0,.198,.25),.084,GOLD,BRASS,32,.013)
    pin((0,.198,.261),.074,INK,LACQUER,32,.004)
    pin((0,.198,.265),.067,CREAM,CLAY,32,.003)
    with f.place((0,.198,.268)):
        for i in range(21):
            a = -2.14+4.28*i/20
            r = .044 if i%5==0 else .054
            f.cyl((r*sin(a),r*cos(a),.002),(.063*sin(a),.063*cos(a),.002),
                  .0035 if i%5==0 else .0018,INK,LACQUER,5)
        for t,c in ((.55,"309794"),(.72,"f4a32c"),(.9,"e04327")):
            a = -2.14+4.28*t
            pin((.058*sin(a),.058*cos(a),.002),.0074,c,PAINT,9)
        # The moving end points along +Y in the rest pose.
        f.tube([(0,-.021,.008),(0,.005,.008),(0,.057,.008)],
               [.0075,.0061,.0012],"b62232",NEEDLE+LACQUER,6)
        pin((0,0,.011),.011,BRONZE,BRASS,12,.007)
        pin((0,0,.018),.0063,GOLD,BRASS,10)
        for s in (-1,1):
            pin((s*.046,-.067,-.006),.006,DARK,BRASS,8)
    # Sight pipe. The colour follows the chosen fruit, leaf or berry.
    for s in (-1,1):
        with f.place(f.O,f.yaw(s*.61)):
            f.tube([(0,.082,.18),(0,.093,.241),(0,.121,.251),
                    (0,.241,.251),(0,.279,.225),(0,.289,.165)],
                   [.013,.014,.013,.013,.013,.012],GOLD,BRASS,8)
            f.cyl((0,.128,.251),(0,.235,.251),.0148,BLACK,LACQUER,10)
            f.cyl((0,.137,.251),(0,.225,.251),.0154,"ffd577",VALVE+SIGNATURE,10)
            for y in range(4):
                f.hoop((0,.137+y*.029,.251),.0153,.0026,GOLD,BRASS,10,4)


def spout(ware, kind):
    # The curved bore and gold lip have the same last three knots, even
    # on the shorter hammer-shaped caldera spout.
    root = (-.145,.146,.045)
    bend = {
        "orchard": [(-.238,.159,.05),(-.283,.214,.05),(-.317,.278,.049)],
        "autumn": [(-.224,.129,.047),(-.278,.156,.061),(-.307,.257,.056)],
        "reed": [(-.231,.211,.049),(-.252,.269,.068),(-.312,.298,.048)],
        "prism": [(-.238,.128,.05),(-.294,.197,.05),(-.294,.258,.046)],
        "fen": [(-.238,.125,.055),(-.295,.16,.059),(-.317,.232,.061)],
        "steppe": [(-.223,.17,.046),(-.283,.249,.064),(-.32,.268,.053)],
        "ember": [(-.243,.158,.067),(-.302,.169,.072),(-.325,.23,.057)],
    }[kind]
    path = [root]+bend+[(-.337,.304,.038),(-.353,.346,.038)]
    pts = path if kind in ("ember","prism") else curved(path,3)
    radii = [.027+.053*(1.-i/(len(pts)-1))**2 for i in range(len(pts))]
    f.tube(pts,radii,ware.lip if kind!="ember" else COPPER,GLAZE,14)
    for j in (0,2):
        a,b = path[j+1:j+3]
        r = .065 if j==0 else .035
        f.cyl(a,f.mix(a,b,.138),r,GOLD,BRASS,14)
        f.cyl(f.mix(a,b,.16),f.mix(a,b,.214),r*.953,COPPER,BRASS,14)
    with f.place((-.353,.346,.038),f.roll(.365)):
        f.turn(f.O,[(-.021,.029),(-.002,.041),(.008,.042),(.011,.035),
                    (.005,.029),(-.011,.025)],GOLD,BRASS,18)
        band((0,.001,0),.029,.002,BLACK,LACQUER,16)
        f.hoop((0,.004,0),.024,.002,ware.accent,VALVE+LAMP,16,4)


def handle(ware, kind):
    # A bent reed or forged bail sits behind the valve and the stirring grip.
    h = {"autumn":.649,"fen":.591,"reed":.635,"prism":.613}.get(kind,.604)
    z = -.078
    for s in (-1,1):
        with f.place((s*.19,.213,z), f.roll(-s*pi/2)):
            f.turn(f.O,[(-.052,.054),(.043,.053),(.074,.041),
                        (.082,.024)],COPPER,BRASS,15)
            f.hoop((0,.067,0),.043,.006,GOLD,BRASS,14,5)
        pin((s*.239,.244,z-.025),.039,ware.lip,GLAZE,14,.056)
        pin((s*.239,.244,z+.032),.023,GOLD,BRASS,14,.008)
    if kind in ("prism","ember"):
        arc = [(-.239,.239,z),(-.261,.419,z),(-.18,h-.055,z),(-.109,h,z),
               (.109,h,z),(.18,h-.055,z),(.261,.419,z),(.239,.239,z)]
    else:
        w = .214 if kind=="reed" else .25
        arc = curved([(-.239,.239,z),(-w,.43,z),(-w*.66,h-.042,z),(-.092,h,z),
                      (.092,h,z),(w*.66,h-.042,z),(w,.43,z),(.239,.239,z)])
    f.tube(arc,.023,ware.lip,LACQUER,12)
    for s in (-1,1):
        a = [(x+s*.012,y,z+.018) for x,y,z in arc]
        f.tube(a,.0036,GOLD,BRASS,5)
    f.cyl((-.114,h+.006,z),(.114,h+.006,z),.031,DARK,WOOD,14)
    for j in range(14):
        x = (j-6.5)*.0148
        with f.place((x,h+.006,z),f.roll(pi/2-.14)):
            f.hoop(f.O,.0306,.0069,"e6a350" if j%3 else ware.accent,
                   RUSH,12,5)
    for s in (-1,1):
        f.cyl((.098*s,h+.006,z),(.119*s,h+.006,z),.036,GOLD,BRASS,14)


def finial(ware, kind):
    """A tiny carving on the end of the eccentric arm. Clear the bail on
    a full turn even with the valve hot. These all move with the spindle.
    """
    enamel, metal = CRANK+GLAZE, CRANK+BRASS
    f.cyl((0,-.018,0),f.O,.009,COPPER,metal,8)
    f.hoop((0,-.008,0),.012,.003,GOLD,metal,10,4)
    if kind=="orchard":
        # A little pear with a dark stem and two leaves.
        f.turn(f.O,[(-.01,.009),(-.003,.021),(.011,.023),
                    (.023,.014),(.034,.008)],ware.body,enamel,12)
        f.cyl((0,.027,0),(.004,.043,0),.003,COPPER,metal,6)
        for s in (-1,1):
            leaf((s*.002,.031,0),(s*.03,.039,s*.011),.01,"6cbe4a",
                 enamel,axis=f.Z,vein=True)
    elif kind=="autumn":
        fluted(f.O,[(-.01,.008,.7),(-.003,.022,.89),(.01,.028,1.),
                    (.023,.019,1.),(.026,.004,.87)],ware.body,enamel,7,.19,sides=21)
        for s in (-1,0,1):
            leaf((0,.023,0),(.024*s,.048-.011*abs(s),0),.009,
                 "ffca45",metal,axis=f.X,vein=True)
    elif kind=="reed":
        f.ell(f.O,(.017,.016,.017),ware.body,enamel,9,5,.29)
        for s in (-1,0,1):
            a = (s*.018,.035-.013*abs(s),-.006)
            f.cyl(f.O,a,.0026,GOLD,metal,6)
            with f.place(a,f.roll(-s*.69)):
                f.ell(f.O,(.006,.015,.006),ware.accent if s else CREAM,enamel,7,4)
    elif kind=="prism":
        for s in (-1,0,1):
            with f.place((s*.011,-.006,0),f.roll(-s*.54)):
                f.turn(f.O,[(-.008,.006),(.011,.013),(.031-.013*abs(s),.011),
                            (.054-.018*abs(s),.001)],ware.body if s else ware.accent,enamel,5)
                f.hoop((0,.011,0),.012,.002,GOLD,metal,6,4)
    elif kind=="fen":
        f.ell((0,.012,0),(.013,.022,.013),CREAM,enamel,9,5,.31)
        for i in range(7):
            with f.place(f.O,f.yaw(i*tau/7)):
                leaf((0,-.007,0),(0,.028,.031),.014,"f499be" if i%2 else MILK,
                     enamel,arch=-.28,vein=True)
    elif kind=="steppe":
        f.cyl((0,-.009,0),(0,.044,0),.004,BRONZE,metal,6)
        for j in range(4):
            for s in (-1,1):
                with f.place((.008*s,.004+j*.01,0),f.roll(-s*.77)):
                    f.ell(f.O,(.007,.015,.009),GOLD if j%2 else CREAM,metal,6,4,.31)
    else:
        f.tube([(0,-.009,0),(.001,.004,0),(-.006,.023,0),(.015,.048,0)],
               [.012,.025,.018,.001],ware.accent,enamel,10)
        for s in (-1,1):
            f.tube([(.01*s,0,0),(.022*s,.012,.006),(.029*s,.032,0)],
                   [.009,.011,.001],GOLD,metal,8)


def crown(ware, kind):
    # Spring-supported lid. The flower vents open about the base of
    # the stem while the separate eccentric arm turns the spindle.
    f.turn(f.O,[(.322,.149),(.331,.161),(.341,.161),(.349,.141),
                (.35,.117)],BRONZE,BRASS,32)
    f.hoop((0,.34,0),.158,.005,GOLD,BRASS,32,5)
    f.hoop((0,.352,0),.133,.009,BLACK,LACQUER,28,5)
    f.hoop((0,.350,0),.144,.0042,ware.accent,VALVE+LAMP,28,5)
    f.turn(f.O,[(.343,.119),(.356,.147),(.368,.148),(.391,.119),
                (.401,.062),(.403,.033)],ware.lip,LID+GLAZE,30)
    for y,r in ((.364,.148),(.393,.111),(.402,.071)):
        f.hoop((0,y,0),r,.004,GOLD,LID+BRASS,28,4)
    f.cyl((0,.39,0),(0,.483,0),.021,BRONZE,CRANK+BRASS,14)
    count = {"fen":8,"reed":5,"prism":6,"steppe":7}.get(kind,6)
    for j in range(count):
        with f.place(f.O,f.yaw(j*tau/count)):
            leaf((0,.406,.03),(0,.414,.117),.023,ware.accent,
                 PETAL+LACQUER,axis=f.X,arch=.175,vein=True)
    f.tube([(0,.467,0),(.043,.478,0),(.097,.484,0)],
           [.013,.009,.011],GOLD,CRANK+BRASS,8)
    with f.place((.097,.496,0)):
        finial(ware,kind)
    f.ell((0,.476,0),(.033,.026,.033),MILK,CRANK+SIGNATURE,16,6,.29)
    f.hoop((0,.47,0),.032,.004,GOLD,CRANK+BRASS,16,5)


def stamp(ware, kind):
    # Repeated stamped motifs interrupt the flutes. The broad unpainted
    # back remains readable up close when moving round the stove.
    f.turn(f.O,[(.291,.126),(.302,.17),(.321,.17),(.332,.152)],ware.lip,GLAZE,32)
    n = 12 if kind in ("steppe","ember") else 10
    for j in range(n):
        with f.place(f.O,f.yaw(tau*(j+.5)/n)):
            if kind in ("steppe","prism"):
                with f.place((0,.061,.187),f.roll(.785)):
                    f.box(f.O,(.025,.025,.015),ware.accent,PAINT,.003)
            else:
                pin((0,.059,.182),.009,ware.accent,PAINT,8,.012)
            if j not in (0,n-1):
                for k in range(3):
                    pin(((k-1)*.016,.318-abs(k-1)*.009,.165),
                        .0067 if k==1 else .0046,CREAM,CLAY,6,.008)
    # A hammered bell on a cotton tassel at the far handle pin.
    f.tube([(.239,.239,-.031),(.275,.226,-.006),(.281,.174,.001)],
           .0041,ware.accent,RUSH,6)
    f.turn((.281,.132,.001),[(0,.031),(.017,.02),(.036,.016),(.042,.004)],
           GOLD,BRASS,13)
    f.ell((.281,.129,.001),(.013,)*3,COPPER,BRASS,9,4)


def kettle(kind):
    w = PALETTES[kind]
    f.turn(f.O,[(0,.154,.62),(.01,.178,.67),(.033,.184,.94),(.063,.175)],
           w.lip,LACQUER,32)
    f.hoop((0,.011,0),.176,.006,COPPER,BRASS,32,5)
    f.hoop((0,.031,0),.184,.004,HONEY,VALVE+LAMP,32,5)
    f.hoop((0,.046,0),.184,.008,GOLD,BRASS,32,6)
    rows, count, depth, spiral = SHAPE[kind]
    profile = [(0.04,.01,.45)]+[(h,r,.76+.37*(h/.32)) for h,r in rows]+[(.329,.01,1.)]
    fluted(f.O, profile, w.body, GLAZE, count, depth, spiral, 4*count)
    # A narrow continuous band through which the coal glow is visible.
    f.turn(f.O,[(.041,.178),(.049,.189),(.068,.19),(.076,.181)],COPPER,BRASS,32)
    f.hoop((0,.074,0),.19,.0044,GOLD,BRASS,32,5)
    spout(w,kind)
    handle(w,kind)
    stamp(w,kind)
    dial()
    crown(w,kind)
