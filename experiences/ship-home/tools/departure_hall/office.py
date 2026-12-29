# SPDX-License-Identifier: GPL-3.0-or-later
"""The threshold and the check-in pavilion share a pressed leaf insignia."""
from frame import *
from hall.metalwork import ferry_icon


def frond(p,r,tone):
    with place(p):
        disc(O,r,BRASS,ALLOY,.286*r,28)
        disc((0,0,.037*r),.887*r,INK,ENAMEL,.159*r,28)
        dial_ring((0,0,.058*r),.796*r,.033*r,.08*r,tone,LIT,28)
        for j in range(5):
            a=(j-2)*.665
            with place((0,-.33*r,.092*r),roll(a)):
                h=(.937-.154*abs(j-2))*r
                blade(O,(0,h,0),X,(0,0,.065*r),.122*r,GOLD,CREAM,ALLOY)
        ell((0,-.341*r,.113*r),(.167*r,.167*r,.108*r),tone,LIGHT,8,5)


def lift(b):
    # The +X side of the pressure doors faces the visitor on the return.
    b.barrier((-14.537,2.29,0),(.554,4.76,4.15))
    for s in SIDES:
        b.barrier((-14.236,1.48,s*1.807),(.71,3.151,.636))
    with place((-14.45,0,0),yaw(pi*.5)):
        panel((0,2.018,-.127),(4.117,4.366,.329),GLAZE,COAT,.94,.039)
        panel((0,1.896,.042),(3.902,4.127,.176),INK,ENAMEL,.884,.037)
        plate((0,1.287,.151),(2.942,2.914,.103),MIDNIGHT,ENAMEL,(.679,.679,0,0))
        rim((0,1.287,.264),2.942,2.914,(.679,.679,0,0),.146,.384,GOLD,ALLOY,.019,5)
        rim((0,1.287,.271),3.253,3.185,(.809,.809,0,0),.041,.241,CREAM,LIGHT,.007,5)
        for s in SIDES:
            # Two closed pressure leaves. Their raised arrows point down.
            x=s*.693
            r=(.609,.032,.038,.038) if s>0 else (.032,.609,.038,.038)
            plate((x,1.236,.224),(1.353,2.806,.042),SLATE,ENAMEL,r,.009)
            panel((x,1.727,.279),(.839,.921,.078),BRONZE,ALLOY,.286)
            panel((x,1.727,.325),(.714,.796,.044),MIDNIGHT,ENAMEL,.284)
            for j in range(3):
                at=1.892-j*.169
                with place((0,0,.353)):
                    stroke([(x-.209,at),(x,at-.149),(x+.209,at)],.054,COOL,LIGHT)
            for j in range(4):
                box((x,.299+.091*j,.263),(.945,.034,.031),COPPER,ALLOY,0)
            box((s*.052,1.278,.271),(.049,2.726,.069),GOLD,ALLOY,0)
            x=s*1.792
            turn((x,0,.128),[(0,.336),(.295,.304),(.451,.244),
                  (2.218,.192),(2.556,.279),(2.815,.181)],GLAZE,COAT,12)
            for h in (.243,2.467):
                ribbon((x,h,.128),.291,.087,.083,GOLD,ALLOY,12)
            plate((x,1.32,.359),(.221,1.417,.101),INK,ENAMEL,.109,.015)
            plate((x,1.32,.431),(.127,1.212,.066),CREAM,LIGHT,.062,.015)
            b.glow((-13.977,1.32,-x),.791,.079)
            for j in range(3):
                u=s*(1.12+j*.288)
                box((u,3.273,.124),(.122,.265-j*.037,.054),CREAM,LIT,.011)
        frond((0,3.376,.21),.524,MINT)
        table((0,.008,.363),(3.471,.024,.933),BRASS,ALLOY,.184,.006)
        for j in range(4):
            box((0,.022,.316+j*.115),(2.811,.008,.051),INK,ENAMEL,0)


def kiosk(b):
    # Low curved counter, a standing tread, and two continuous hand rails.
    b.barrier((6.141,.417,0.),(1.117,.835,3.326))
    b.barrier((6.986,.128,0.),(.803,.256,2.556))
    b.drum((6.941,.871,.202),.289,1.34)
    b.barrier((7.356,1.021,0.),(.243,2.033,2.643))
    b.barrier((6.417,2.791,0.),(2.454,.731,3.948))
    b.barrier((5.973,3.443,0.),(.581,1.096,1.085))
    for side in SIDES:
        b.barrier((6.812,1.389,side*1.491),(.295,2.796,.287))
        b.barrier((6.936,.546,side*1.208),(1.161,1.094,.327))
    with place((6.142,0,0),yaw(-pi*.5)):
        table((0,.126,-.743),(2.567,.25,1.026),BRONZE,ALLOY,.12)
        # A quiet field behind the clerk against the low, bright star.
        # The back of this screen faces the binoculars on the return.
        panel((0,1.041,-1.233),(2.64,1.983,.122),GLAZE,COAT,.342,.018)
        panel((0,1.061,-1.166),(2.559,1.837,.041),BRASS,ALLOY,.321,.009)
        panel((0,1.095,-1.132),(2.463,1.676,.037),"152740",ENAMEL,.276,.008)
        panel((0,1.086,-1.301),(2.331,1.568,.036),INK,ENAMEL,.253,.006)
        for s in SIDES:
            for j in range(3):
                x=s*(1.089-.09*j)
                h=1.092-.172*j
                box((x,1.184,-1.097),(.044,h,.031),GOLD if j else MINT,
                    ALLOY if j else LIT,0)
                box((x*.841,1.109,-1.332),(.052,h,.031),COPPER,ALLOY,0)
        with place((0,1.161,-1.321),yaw(pi)):
            frond((0,0,.109),.378,COOL)
        b.barrier((7.544,1.16,0),(.182,.754,.754))
        table((0,.055,0),(3.263,.11,1.029),BRASS,ALLOY,.349,.024)
        table((0,.394,0),(3.144,.679,.983),GLAZE,COAT,.351,.019)
        table((0,.183,0),(3.161,.047,1.012),CREAM,LIT,.339,.012)
        table((0,.724,0),(3.29,.154,1.098),GOLD,ALLOY,.371,.026)
        table((0,.809,0),(3.316,.058,1.112),TEA,WOOD,.378,.014)
        table((.131,.842,.0),(1.721,.021,.871),"195a60",CANVAS,.239,.007)
        panel((0,.435,.487),(2.313,.434,.063),GOLD,ALLOY,.208)
        panel((0,.435,.523),(2.208,.345,.022),NAVY,ENAMEL,.171)
        for s in SIDES:
            for j in range(3):
                box((s*(.526+.149*j),.445,.539),(.083,.143-j*.038,.04),MINT,LIT,0)
            u=s*1.491
            turn((u,0,-.67),[(0,.178),(.306,.216),(.738,.142),(2.121,.091),
                  (2.47,.179),(2.667,.218)],GLAZE,COAT,10)
            for h in (.831,2.203):
                ribbon((u,h,-.67),.143,.053,.064,GOLD,ALLOY,12)
            tie((u,1.92,-.671),(u,2.62,.598),.078,.072,GOLD)
            strip([(s*1.188,.774,-.427),(s*1.217,.919,-.714),
                   (s*1.217,.919,-1.217),(s*1.217,.159,-1.217)],.053)
            # Lamp and a working ticket punch on opposite sides.
            u=s*1.309
            turn((u,.838,0),[(0,.144),(.068,.147),(.099,.071),(.24,.074)],GOLD,ALLOY,12)
            ell((u,1.124,0),(.116,.141,.116),CREAM,LIGHT,10,6)
            ribbon((u,1.201,0),.092,.032,.029,BRASS,ALLOY,10)
        frond((0,.456,.621),.287,COOL)
        table((0,2.632,-.31),(3.757,.211,2.278),GOLD,ALLOY,.687,.041)
        table((0,2.731,-.31),(3.894,.123,2.407),GLAZE,COAT,.693,.031)
        table((0,2.846,-.31),(3.569,.144,2.113),GLAZE,COAT,.681,.041)
        table((0,2.928,-.31),(3.319,.079,1.924),CREAM,LIGHT,.686,.023)
        table((0,3.031,-.31),(3.146,.132,1.798),GOLD,ALLOY,.741,.031)
        # Louvered opal diffuser over the register.
        table((0,2.511,-.31),(2.721,.061,1.568),BRONZE,ALLOY,.613,.013)
        table((0,2.479,-.31),(2.588,.035,1.421),INK,ENAMEL,.548,.009)
        for j in range(-2,3):
            n=1.14-.109*abs(j)
            table((j*.457,2.456,-.31),(.363,.029,n),"ffdd94",LIGHT,.166,.007)
        panel((0,2.773,.842),(2.82,.611,.167),GOLD,ALLOY,.261,.032)
        panel((0,2.773,.92),(2.711,.507,.127),INK,ENAMEL,.242)
        # The unchanged service emblem brackets the live address on
        # the same enamel plate, outside the label's reserved aperture.
        for s in SIDES:
            ferry_icon((s*.982,2.767,.997),.373)
        # Raised leaves mark the desk even from a rear approach.
        for side in SIDES:
            with place((0,3.443,.169),yaw(.5*pi*(1-side))):
                frond((0,0,.152),.531,COOL)
        b.glow((5.974,2.364,.14),1.566,.168)
        b.glow((5.073,2.802,0.),.879,.047,False)
        with place((-.932,.843,.104),yaw(.286)):
            table((0,.028,0),(.384,.063,.406),BRONZE,ALLOY,.076)
            panel((0,.123,-.046),(.336,.148,.252),GLAZE,COAT,.048)
            panel((0,.131,.099),(.256,.067,.061),INK,ENAMEL,.022)
            box((0,.14,.136),(.151,.014,.026),PALE,LIGHT,0)
            cyl((0,.184,-.071),(0,.266,-.071),.042,GOLD,ALLOY,8)
            ell((0,.272,-.071),(.064,.038,.064),"b54130",ENAMEL,8,4)


def booth(b):
    # The guest stands on the boards in front of the open luggage bay.
    # The port side is clear for luggage. Keep the whole aperture at head level.
    b.barrier((5.439,.335,-2.428),(.753,.67,1.505))
    b.barrier((5.722,1.378,-2.428),(.181,2.762,1.633))
    b.barrier((5.404,2.506,-2.428),(.918,.341,1.739))
    with place((5.421,0,-2.428),yaw(-pi*.5)):
        # A brass-edged waiting mat at the foot of the luggage shelf.
        table((0,.001,1.177),(1.595,.003,1.733),BRASS,ALLOY,.355)
        table((0,.003,1.177),(1.541,.002,1.689),INK,ENAMEL,.334)
        table((0,.004,1.177),(1.418,.002,1.573),GLAZE,CORD,.291)
        for s in SIDES:
            for i in range(4):
                u=s*(.224+i*.117)
                box((u,.005,1.848),(.052,.002,.025),MINT,LIT,0)
        table((0,.281,0),(1.501,.569,.758),GLAZE,COAT,.113,.018)
        table((0,.578,0),(1.542,.064,.795),GOLD,ALLOY,.124,.016)
        table((0,.644,0),(1.497,.092,.737),GLAZE,CORD,.128,.026)
        panel((0,1.412,-.289),(1.557,2.273,.184),SLATE,ENAMEL,.392)
        panel((0,1.406,-.171),(1.391,1.431,.088),GLAZE,COAT,.199)
        for s in SIDES:
            box((s*.601,1.469,-.108),(.043,1.398,.077),GOLD,ALLOY,0)
            cyl((s*.724,.467,-.281),(s*.724,2.414,-.281),.086,GOLD,ALLOY,8)
            for j in range(3):
                u=s*(.248+j*.079)
                tie((.0,1.143+j*.223,-.083),(u,1.34+j*.223,-.083),.031,.024,MINT,LIT)
        table((0,2.443,0),(1.752,.158,.931),GLAZE,COAT,.192,.021)
        table((0,2.529,0),(1.762,.059,.963),BRASS,ALLOY,.184,.014)
        plate((0,2.418,.459),(1.396,.254,.083),NAVY,ENAMEL,.099)
        with place((0,0,.506)):
            stroke([(-.391,2.41),(-.241,2.41),(-.166,2.467),(.0,2.337),(.166,2.467),(.241,2.41),(.391,2.41)],
                   .034,IVORY,LIT)
        # A serving light above the traveller.
        table((0,2.359,.239),(.962,.028,.317),CREAM,LIGHT,.12,.006)


def build(b):
    lift(b)
    kiosk(b)
    booth(b)


def ledger(_b):
    # A hinged leather ledger, in the clerk's two hands.
    table((0,.012,0),(.334,.029,.243),"7c4139",WOOD,.034,.008)
    for side in SIDES:
        with place((side*.077,.032,0),roll(side*.11)):
            box(O,(.144,.027,.221),PAPER,ENAMEL,.005)
            for i in range(4):
                box((.0,.015,-.068+i*.032),(.079+.021*(i%2),.003,.007),INK,ENAMEL,0)
    box((.03,.044,.045),(.013,.006,.177),"e16638",CANVAS,0)
