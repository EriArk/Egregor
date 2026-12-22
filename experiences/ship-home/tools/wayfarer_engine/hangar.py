# SPDX-License-Identifier: GPL-3.0-or-later
"""Sliding pallets, slat doors and the air/electrical drops between berths."""
from math import cos, pi, sin, tau
from foundry import (
    ALLOY, CANVAS, CORD, ENAMEL, FLOOR, LIGHT, LIT, O, Y, Z, add, box, cyl,
    ell, hoop, pitch, place, roll, rounded, tube, turn, yaw,
)
from stock import (
    BAND, BRONZE, DARK, INK, IRON, IVORY, LIP, MINT, RUBBER, SEAL, STEEL, TEAL,
    bezel, button, face, ferrule, lamp, line, rim, screw,
)

TAN_HOSE = "ba632e"


def sled():
    """All geometry stays in the swept rectangular cutout through the deck."""
    rounded((0,.062,-.013),(2.617,.106,2.906),SEAL,ENAMEL,.147,.022)
    rounded((0,.112,-.013),(2.641,.101,2.923),DARK,ENAMEL,.136,.016)
    rounded((0,.152,-.013),(2.635,.030,2.921),IRON,ALLOY,.132,.009)
    rounded((0,.165,-.013),(2.581,.012,2.866),INK,FLOOR,.104,.005)
    for i in range(5):
        x=(i-2)*.389
        for s in (-1,1):
            z=.597*s
            rounded((x,.169,z),(.381,.008,1.183),SEAL if i==2 else INK,FLOOR,.036,.003,2)
            for u in (-1,1):
                cyl((x+u*.139,.173,s*1.143),(x+u*.139,.176,s*1.143),.011,IRON,ALLOY,6)
    for s in (-1,1):
        x=1.118*s
        rounded((x,.168,0),(.152,.028,2.609),IRON,ALLOY,.069,.012,3)
        rounded((x,.178,0),(.126,.018,2.589),SEAL,ENAMEL,.054,.007,3)
        for i in range(5):
            z=(i-2)*.464
            rounded((x,.187,z),(.113,.021,.371),BRONZE,ALLOY,.031,.006,2)
            rounded((x,.195,z),(.068,.012,.319),IVORY,LIGHT,.014,.004,1)
        for i in (-1,1):
            cyl((x,.176,i*1.204),(x,.19,i*1.204),.035,BAND,ALLOY,10)
            cyl((x,.19,i*1.204),(x,.193,i*1.204),.018,SEAL,ENAMEL,6)
            box((x,.195,i*1.204),(.027,.006,.008),BAND,ALLOY,.001)
        for i in range(7):
            z=(i-3)*.414
            cyl((s*1.243,.171,z),(s*1.243,.174,z),.015,BRONZE,ALLOY,6)
        for z in (-1.31,1.31):
            for u in range(5):
                box((s*(.121+.187*u),.173,z),(.124,.005,.013),STEEL,ALLOY,.001)
        for d in (-1,1):
            x=.795*d
            line([(x-.257,.032,s*1.434),(x-.257,.071,s*1.454),
                  (x+.257,.071,s*1.454),(x+.257,.032,s*1.434)],.014,STEEL,ALLOY,.019)


def jets():
    """Front and rear tie-downs and parallel supports beneath the Kite skids."""
    for s in (-1,1):
        x=s*.417
        rounded((x,.18,0),(.171,.023,2.503),IRON,ALLOY,.05,.009,2)
        rounded((x,.188,0),(.096,.012,2.439),SEAL,ENAMEL,.033,.005,2)
        for z in (-1.13,1.15):
            rounded((x,.199,z),(.246,.037,.331),SEAL,ENAMEL,.054,.011,2)
            face((x,.262,z),(.169,.173,.189),IRON,ALLOY,.048,.016,3)
            face((x,.262,z),(.134,.182,.210),STEEL,ALLOY,.047,.015,3)
            face((x,.264,z),(.107,.188,.222),INK,ENAMEL,.041,.013,3)
            for d in (-1,1):
                with place((x,.286,z+.113*d),yaw(pi if d<0 else 0)):
                    button(O,.031,.011,BAND,ALLOY,8)
                    button((0,0,.011),.017,.006,SEAL,ENAMEL,6)
        # A fixed load-bearing saddle lives on the pallet. No projection
        # above the lowest point of the jet once the pilot lifts clear.
        for z in (-.527,.21):
            for u in (-1,1):
                x=s*(.20+u*.038)
                cyl((x,.173,z),(x,.393,z),.031,STEEL,ALLOY,10)
                ferrule((x,.273,z),Y,.041,.172,DARK,10)
                ferrule((x,.352,z),Y,.045,.026,BAND,10)
            with place((s*.20,.419-.027*(z+.16),z),pitch(.027)):
                rounded(O,(.216,.070,.281),IRON,ALLOY,.056,.016,3)
                rounded((0,.027,0),(.188,.028,.231),RUBBER,CORD,.056,.013,2)


def guides():
    # Open channels: no obstruction in front of either driven axle.
    for s in (-1,1):
        for u in (-1,1):
            x=s*(.75+.204*u)
            rounded((x,.202,-.047),(.051,.067,2.518),IRON,ALLOY,.024,.018,2)
            for z in (-1.151,-.47,.47,1.062):
                cyl((x,.233,z),(x,.239,z),.016,BAND,ALLOY,6)
        for z in (-.78,.73):
            rounded((s*.75,.169,z),(.317,.010,.435),RUBBER,CORD,.051,.005,2)
        with place((s*.75,.194,-1.226),pitch(.4)):
            box(O,(.433,.108,.123),IRON,ALLOY,.02)


def door():
    # Rear shutter, gussets, socket lighting and a pair of counterweights.
    face((0,1.196,-1.658),(2.977,2.42,.151),SEAL,ENAMEL,.191,.041,5)
    bezel((0,1.189,-1.579),2.859,2.327,.173,.028,IRON,ALLOY,6)
    for i in range(13):
        y=.177+i*.15
        with place((0,y,-1.572),pitch(-.058)):
            face(O,(2.48,.146,.084),INK if i%3==0 else DARK,ENAMEL,.035,.013,2)
            box((0,-.056,.043),(2.364,.016,.013),INK,ALLOY,.005)
    for s in (-1,1):
        x=s*1.226
        face((x,1.099,-1.552),(.144,2.153,.128),DARK,ENAMEL,.055,.024,3)
        face((s*1.174,1.064,-1.483),(.044,2.047,.034),IRON,ALLOY,.021,.007,2)
        with place((x,1.128,-1.464),roll(-.035*s)):
            box((0,.339,0),(.031,1.184,.024),STEEL,ALLOY,.01)
            button((0,-.237,.005),.046,.031,IRON,ALLOY,12)
            screw((0,-.237,.038),.021,BAND)
        face((s*1.318,1.205,-1.562),(.095,2.376,.122),IRON,ALLOY,.039,.019,2)
        lamp((s*1.318,1.645,-1.499),.028,.517,"ffe4bc")
        for i in range(5):
            screw((s*1.318,.154+i*.397,-1.496),.015)
    face((0,2.212,-1.562),(2.465,.217,.094),TEAL,ENAMEL,.082,.025)
    lamp((0,2.168,-1.507),.658,.051,MINT)
    for s in (-1,1):
        line([(s*.347,2.227,-1.579),(s*.347,2.227,-1.488),
              (s*.347,2.126,-1.488),(s*.347,2.126,-1.562)],.013,BAND,ALLOY,.021)
        for n in range(3):
            screw((s*(.487+n*.297),2.199,-1.51),.014)
    rounded((0,.094,-1.531),(2.502,.097,.107),IRON,ALLOY,.042,.011,2)


def reel():
    # The two inter-bay columns carry air hose drums, the hose itself and
    # a pair of quick couplings. A third shutter is intentionally left bare.
    face((0,1.18,-1.562),(.345,2.35,.323),DARK,ENAMEL,.124,.048)
    for s in (-1,1):
        box((s*.151,1.184,-1.393),(.021,2.164,.023),IRON,ALLOY,.008)
    with place((0,1.848,-1.407),yaw(-.45)):
        button(O,.185,.190,TEAL,ENAMEL,24)
        for z in (.026,.162):
            button((0,0,z),.21,.024,TEAL,ENAMEL,24)
            rim((0,0,z+.021),.195,.009,IRON)
        for i in range(5):
            rim((0,0,.05+.023*i),.177,.012,TAN_HOSE,CORD,22,5)
        button((0,0,.194),.133,.021,DARK,ENAMEL,20)
        button((0,0,.214),.078,.021,BRONZE,ALLOY,14)
        button((0,0,.235),.043,.021,IRON,ALLOY,8)
        screw((0,0,.26),.023,BAND)
        for i in range(6):
            a=i*tau/6
            screw((.157*cos(a),.157*sin(a),.197),.012,BAND)
    path=[(-.229,1.85,-1.391),(-.251,1.69,-1.329),(-.2,1.457,-1.313),
          (-.157,1.216,-1.289),(-.144,1.066,-1.277),(-.161,.986,-1.27),
          (-.211,.952,-1.29),(-.247,.973,-1.295),(-.254,1.031,-1.294),
          (-.223,1.152,-1.294),(-.217,1.275,-1.31),(-.262,1.523,-1.362),
          (-.267,1.783,-1.411),(-.209,1.935,-1.411),(-.125,1.972,-1.403)]
    tube(path,.014,TAN_HOSE,CORD,7)
    with place((.013,1.282,-1.381)):
        face(O,(.217,.235,.07),TEAL,ENAMEL,.03,.013,2)
        lamp((0,0,.037),.123,.021,MINT)
        for s in (-1,1):
            for u in (-1,1):
                button((s*.062,u*.066,.037),.019,.019,BAND,ALLOY,8)
    for s in (-1,1):
        with place((s*.062,.978,-1.332)):
            cyl((0,.149,0),(0,-.128,0),.018,STEEL,ALLOY,8)
            for i in (-1,1):
                ferrule((0,i*.096,0),Y,.026,.054,BAND,10)
                ferrule((0,i*.058,0),Y,.023,.024,IRON,8)
            button((0,-.142,-.111),.035,.124,DARK,ENAMEL,10)
            screw((0,-.142,.017),.021,BRONZE)
    line([(.074,.865,-1.396),(.074,.646,-1.391),
          (.074,.334,-1.449),(.074,.046,-1.449)],.013,STEEL,CORD,.065)


def plate():
    """Low fixed threshold with a recessed label shelf and access catches."""
    rounded((0,.064,1.58),(2.536,.119,.175),DARK,ENAMEL,.068,.023,3)
    rounded((0,.127,1.58),(2.482,.023,.163),IRON,ALLOY,.06,.011,2)
    face((-.082,.083,1.668),(1.208,.129,.031),SEAL,ENAMEL,.034,.011,3)
    bezel((-.082,.083,1.685),1.187,.11,.026,.006,BAND,ALLOY,3,5)
    for s in (-1,1):
        x=.946*s
        lamp((x,.076,1.668),.288,.023,IVORY)
        screw((1.165*s,.077,1.669),.017)
        with place((x,.127,1.581)):
            line([(-.226,0,0),(-.226,.085,0),(.226,.085,0),(.226,0,0)],
                 .018,STEEL,ALLOY,.028,8)
            for u in (-1,1):
                ferrule((u*.226,.025,0),Y,.026,.031,BAND,8)


def socket():
    # The original powered cartridge slot is at (.51,.314,1.651).
    face((.51,.228,1.573),(.458,.324,.132),DARK,ENAMEL,.061,.021,3)
    bezel((.51,.31,1.645),.428,.159,.029,.009,STEEL,ALLOY,3)
    for s in (-1,1):
        screw((.51+s*.162,.203,1.64),.015,BAND)
    face((.51,.197,1.639),(.19,.032,.021),IRON,ALLOY,.015,.008,2)


def bollard():
    """Low call station outside the swept diameter of the passenger lift."""
    turn(O,[(0,.094),(.023,.105),(.044,.105),(.059,.08),(.216,.073),
            (.241,.106),(.253,.111)],DARK,ENAMEL,20)
    for y,r in ((.026,.102),(.221,.078)):
        hoop((0,y,0),r,.012,BAND,ALLOY,20,5)
    with place((0,.284,0),pitch(-.27)):
        face(O,(.413,.137,.172),TEAL,ENAMEL,.064,.026)
        face((0,0,.085),(.357,.106,.016),SEAL,ENAMEL,.033,.007)
        bezel((0,0,.089),.378,.124,.042,.006,STEEL)
        for s in (-1,1):
            button((s*.16,0,.097),.009,.005,IVORY,LIGHT,8)


def lift_collar():
    # Two thin open rings. Both centres remain clear of the operating lift.
    for x,z,r,col in ((.56,.59,.73,IVORY),(-1.6,3.10,.84,MINT)):
        with place((x,0,z)):
            turn(O,[(0,r+.115),(.004,r+.114),(.012,r+.108),
                    (.013,r+.023),(.009,r+.009),(0,r+.004)],IRON,ALLOY,64,False)
            hoop((0,.012,0),r+.038,.009,col,LIGHT,64,5)
            hoop((0,.010,0),r+.108,.006,STEEL,ALLOY,64,4)
            for i in range(16):
                with place(O,yaw(tau*i/16)):
                    button_pos=(0,.014,r+.079)
                    cyl(button_pos,add(button_pos,(0,.002,0)),.018,SEAL,ENAMEL,8)
                    cyl(button_pos,add(button_pos,(0,.005,0)),.012,LIP,ALLOY,6)


def deck_handles():
    for s in (-1,1):
        x=s*.56
        line([(x,.012,.20),(x,.780,.20),(x,.780,-.20),(x,.012,-.20)],
             .029,STEEL,ALLOY,.096,12)
        for u in (-1,1):
            z=.20*u
            ferrule((x,.032,z),Y,.055,.056,BRONZE,14)
            ferrule((x,.061,z),Y,.044,.036,IRON,14)
            ferrule((x,.074,z),Y,.035,.017,BAND,14)
            ferrule((x,.672,z),Y,.035,.018,IRON,14)
        axis=(x,.78,0)
        ferrule(axis,Z,.035,.266,IRON,14)
        for i in range(13):
            cyl((x,.78,-.121+.019*i),(x,.78,-.103+.019*i),.038,
                "7a3b29" if i%3 else "723728",CORD,10)
        for u in (-1,1):
            ferrule((x,.78,.128*u),Z,.039,.015,BAND,12)
    # A leather mitten draped over one handgrip. Tuck the fingers inside
    # the handrail as its outer edge is very close to the pressure sleeve.
    with place((.56,.777,.016),yaw(.11)):
        color="8f3c2c"
        rolled="a95436"
        for x in (-.04,.045):
            ell((x,-.041,0),(.042,.105,.091),color,CANVAS,12,7)
        ell((0,.028,0),(.082,.047,.097),color,CANVAS,12,7)
        for i in range(4):
            z=(i-1.5)*.042
            h=.085+(.014 if i in (1,2) else -.006)
            with place((.059,-.135,z),roll(.096)):
                ell(O,(.023,h,.024),color,CANVAS,10,6)
                tube([(.019,-h*.77,.002),(.023,-.025,0),(.021,.037,0),
                      (.008,.066,0)],.0028,rolled,CANVAS,5)
        with place((.073,-.069,.067),pitch(.42)):
            ell(O,(.029,.079,.029),color,CANVAS,10,6)
        for z in (-.072,.072):
            tube([(-.07,-.094,z),(-.065,.022,z),(-.024,.057,z),
                  (.044,.049,z),(.065,.009,z)],.004,rolled,CANVAS,6)


def hoist():
    """Drive plate under the lift. It moves with the original passenger car."""
    # Retain a clean sweep through a shaft of radius .84 m even in transit.
    turn(O,[(-.169,.754),(-.174,.776),(-.161,.812),(-.143,.817)],
         IRON,ALLOY,40,False)
    hoop((0,-.162,0),.804,.011,BAND,ALLOY,40,5)
    hoop((0,-.169,0),.743,.014,INK,ENAMEL,40,5)
    cyl((0,-.159,0),(0,-.138,0),.744,DARK,ENAMEL,44)
    for j in range(8):
        with place(O,yaw(tau*j/8)):
            # The cable carrier is recessed between the radial brackets.
            box((0,-.181,.509),(.064,.045,.474),IRON,ALLOY,.012)
            box((0,-.203,.504),(.033,.014,.374),STEEL,ALLOY,.005)
            for z in (.331,.675):
                cyl((0,-.218,z),(0,-.199,z),.016,BAND,ALLOY,6)
        with place(O,yaw(tau*(j+.5)/8)):
            for k in range(4):
                box((0,-.161,.397+.044*k),(.207,.013,.018),SEAL,ENAMEL,.006)
            rounded((0,-.16,.658),(.226,.021,.043),SEAL,ENAMEL,.018,.009,2)
            rounded((0,-.175,.658),(.176,.012,.017),
                    "b2e1d1" if j%2 else IVORY,LIT,.008,.005,2)
    turn(O,[(-.256,.162),(-.244,.189),(-.23,.202),(-.225,.243),
            (-.199,.277),(-.166,.304),(-.15,.311)],DARK,ENAMEL,28)
    hoop((0,-.209,0),.272,.009,STEEL,ALLOY,28,5)
    cyl((0,-.269,0),(0,-.25,0),.126,IRON,ALLOY,18)
    cyl((0,-.278,0),(0,-.26,0),.053,BRONZE,ALLOY,8)
    for j in range(10):
        with place(O,yaw(tau*j/10)):
            cyl((0,-.271,.146),(0,-.247,.146),.012,LIP,ALLOY,6)


def tread():
    """Egress pad skin with grip grooves, clear of the illuminated arrows."""
    turn(O,[(.002,.547),(.008,.547),(.01,.539),(.01,.392),
            (.007,.382),(.007,.00)],INK,FLOOR,40,False)
    hoop((0,.008,0),.555,.006,STEEL,ALLOY,40,5)
    hoop((0,.009,0),.512,.004,IRON,ALLOY,40,4)
    for i in range(12):
        with place(O,yaw(tau*i/12)):
            cyl((0,.009,.48),(0,.014,.48),.016,IRON,ALLOY,6)
            box((0,.013,.48),(.019,.003,.004),BAND,ALLOY,0)
    for side in (-1,1):
        for j in range(7):
            x=.376-.006*(j-3)**2
            box((side*x,.009,(j-3)*.069),(.087,.005,.021),SEAL,ENAMEL,.002)
    for z in (-.333,.398):
        for i in (-2,-1,0,1,2):
            box((i*.048,.009,z),(.019,.004,.059),SEAL,ENAMEL,.001)


def flush_screw(radius, height, size):
    """Counterbore with a slotted head. All surfaces remain below height."""
    cyl((0, height-.006, radius), (0, height-.002, radius), size, SEAL, ENAMEL, 12)
    cyl((0, height-.004, radius), (0, height-.001, radius), size*.73, LIP, ALLOY, 8)
    box((0, height-.0005, radius), (size*1.02, .001, .003), IRON, ALLOY, 0)


def upper_sill():
    """Fixed sealing ring at salon level, with an open 840 mm radius bore."""
    # Broad brushed foot set into the parquet, a turquoise return, then
    # an undercut towards the pressure doors. The safety rails fit inside.
    turn(O, [(-.003,1.012),(.004,1.009),(.007,.995),(.007,.963),
             (.004,.958),(.001,.948)], BRONZE, ALLOY, 80, False)
    turn(O, [(-.005,.965),(.008,.955),(.009,.897),(.004,.889),
             (.004,.862),(.001,.849),(-.011,.843),(-.064,.843)],
         "184a51", ENAMEL, 80, False)
    hoop((0,.006,0),.987,.0035,BAND,ALLOY,80,5)
    hoop((0,.008,0),.947,.003,SEAL,ENAMEL,80,5)
    hoop((0,.007,0),.895,.0035,IRON,ALLOY,80,5)
    hoop((0,.005,0),.877,.006,"8bddda",LIT,80,6)
    hoop((0,.004,0),.858,.005,BAND,ALLOY,80,5)
    for i in range(16):
        with place(O,yaw(tau*i/16)):
            flush_screw(.921,.0135,.014)
        if i%2==0:
            with place(O,yaw(tau*(i+.5)/16)):
                for h in (-1,0,1):
                    box((h*.019,.0095,.921),(.006,.003,.024-.008*abs(h)),
                        BRONZE,ALLOY,.001)


def upper_tread():
    """Moving deck skin, including the real cabin lift's nine tread bars."""
    turn(O, [(-.021,.832),(-.012,.835),(.003,.833),(.007,.828),
             (.007,.785),(.004,.781),(.004,.699),(.007,.685),
             (.007,0.)], "184a51", ENAMEL, 80, False)
    hoop((0,.006,0),.811,.004,BAND,ALLOY,80,5)
    hoop((0,.007,0),.784,.0035,STEEL,ALLOY,80,5)
    turn(O, [(.003,.772),(.008,.767),(.009,.716),(.003,.711)], SEAL, ENAMEL, 80, False)
    turn(O, [(.007,.752),(.011,.75),(.011,.728),(.007,.726)], "72e4ea", LIGHT, 80, False)
    hoop((0,.008,0),.761,.003,BRONZE,ALLOY,80,5)
    hoop((0,.008,0),.718,.003,BRONZE,ALLOY,80,5)
    hoop((0,.008,0),.676,.004,SEAL,ENAMEL,80,5)
    hoop((0,.008,0),.619,.0035,BAND,ALLOY,80,5)
    cyl((0,.004,0),(0,.009,0),.61,"223d40",FLOOR,64)
    for i in range(12):
        with place(O,yaw(tau*(i+.5)/12)):
            flush_screw(.649,.013,.014)
    for i in range(9):
        z=(i-4)*.114
        width=.801-abs(z)*.58
        rounded((0,.009,z),(width+.025,.005,.042),SEAL,ENAMEL,.020,.002,3)
        rounded((0,.011,z),(width,.005,.021),IRON,ALLOY,.009,.002,2)
    for s in (-1,1):
        x=.48*s
        rounded((x,.009,0),(.091,.005,.494),SEAL,ENAMEL,.037,.002,3)
        rounded((x,.011,0),(.047,.005,.452),BAND,ALLOY,.021,.002,3)
        for d in (-1,1):
            box((x,.013,d*.163),(.047,.0018,.009),BRONZE,ALLOY,0)
