# SPDX-License-Identifier: GPL-3.0-or-later
"""The galley shares its work surface with both cooking and cabin service."""
from sewing import *

GREEN, MINT, STEEL = "85957c", "709b95", "a8b9b5"
BAIZE, BLUE = "253e40", "20494b"
BLACKTOP = "17262e"


def joinery():
    # Seam between the cream wall cupboards and the sage floor cabinets.
    box((0,1.405,-.523),(2.017,2.81,.383),NAVY,ENAMEL,.024)
    for s in (-1,1):
        with place((s*.944,0,-.10)):
            facing((0,1.405,0),(.104,2.806,.655),WALNUT,WOOD,.041,.018,4)
            facing((s*.021,1.402,.165),(.071,2.794,.204),PETROL,ENAMEL,.034,.013,4)
            cyl((.01*s,.097,.267),(.01*s,2.796,.267),.009,BRASS,ALLOY,8)
            for y in [.167,1.06,2.129,2.691]:
                cyl((.01*s,y,.259),(.01*s,y,.28),.016,NICKEL,ALLOY,10)
    facing((0,1.284,-.303),(1.797,.782,.106),BAIZE,ENAMEL,.069,.015)
    frame((0,1.281,-.246),(1.753,.754),.067,.009,BRASS)
    rounded((0,2.24,-.091),(2.036,.134,.842),WALNUT,WOOD,.061,.018,5)
    frame((0,2.265,-.091),(2.03,.842),.063,.008,BRASS,ALLOY,5,Y)
    facing((0,2.517,-.102),(1.823,.459,.477),BLUE,ENAMEL,.037,.014)
    facing((0,2.519,.151),(1.229,.169,.031),RUBBER,ENAMEL,.061,.01)
    frame((0,2.519,.164),(1.219,.168),.059,.006,BRASS)
    for y in [-.031,.0,.031]:
        facing((0,2.519+y,.169),(1.109,.014,.009),NICKEL,ALLOY,.006,.003,2)
    for side in [-1,1]:
        cyl((side*.779,2.519,.131),(side*.779,2.519,.155),.018,GOLD,ALLOY,10)
    rounded((0,1.918,-.128),(1.814,.532,.429),NAVY,ENAMEL,.036,.014)
    for i in range(4):
        x=(i-1.5)*.441
        drawer((x,1.921,.103),(.432,.469,.086),IVORY,ENAMEL,.047,.013)
        frame((x,1.922,.145),(.396,.431),.039,.003,"c9b492",ENAMEL,4)
        facing((x,1.798,.149),(.061,.086,.026),STEEL,ALLOY,.024,.006,3)
        cyl((x,1.81,.159),(x,1.81,.184),.012,BRASS,ALLOY,8)
        with place((x,1.78,.179),pitch(pi/2)):
            hoop(O,.024,.0055,NICKEL,ALLOY,12,5)
    rounded((0,1.647,-.118),(1.783,.054,.523),PETROL,ENAMEL,.024,.008,4)
    for x in [-.494,.494]:
        rounded((x,1.614,-.062),(.607,.029,.145),BRASS,ALLOY,.041,.009)
        rounded((x,1.597,-.059),(.561,.01,.109),SOFT,LIGHT,.036,.004)
    # The potted vine hangs beyond the cupboard overhang, well away
    # from the knives and the hotplate. Its base is retained on the cap.
    ivy((-.846,2.309,.219),.810,1,1.226,True)
    hoop((-.846,2.327,.219),.087,.006,BRASS,ALLOY,16,6)
    # Recessed toe-kick, five eased door leaves and a continuous footrail.
    rounded((0,.049,0),(1.701,.097,.618),NAVY,ENAMEL,.057,.012,4)
    rounded((0,.451,0),(1.728,.777,.651),GREEN,ENAMEL,.058,.019,5)
    facing((0,.451,.324),(1.696,.733,.041),BAIZE,ENAMEL,.046,.008)
    for i in (-1,0,1):
        x=i*.556
        panels=[(.454,.701)] if i==0 else [(.697,.222),(.332,.456)]
        for y,h in panels:
            drawer((x,y,.352),(.54,h,.049),SAGE,ENAMEL,.032,.012)
            frame((x,y,.369),(.537,h-.004),.034,.004,"5c714f",ENAMEL,4)
        knob(x,.697,.375,.828)
    tube([(-.63,.24,.371),(-.63,.24,.453),(-.612,.24,.48),(.612,.24,.48),
          (.63,.24,.453),(.63,.24,.371)],.018,BRASS,ALLOY,10)
    for x in [-.63,.63]:
        cyl((x,.24,.368),(x,.24,.39),.039,NICKEL,ALLOY,14)


def sink():
    # Actual cut-out, bowl and strainer. A short draining rack catches the
    # passenger's cup at (-.52,.96,.10), directly beneath the spout.
    with place((0,.88,.085),pitch(-pi/2)):
        casting(O,(1.74,.87,.08),(.408,.296,.053),.076,.016,WALNUT,WOOD,7,(-.41,-.015),True)
    with place((-.41,.931,.10),pitch(-pi/2)):
        casting(O,(.445,.338,.044),(.369,.268,.046),.066,.007,STEEL,ALLOY)
    with place((-.41,.852,.10),pitch(-pi/2)):
        casting(O,(.393,.294,.128),(.364,.263,.044),.047,.004,STEEL,ALLOY)
    rounded((-.41,.798,.10),(.373,.024,.276),STEEL,ALLOY,.039,.007)
    cyl((-.365,.812,.099),(-.365,.816,.099),.039,NAVY,ENAMEL,16)
    hoop((-.365,.816,.099),.041,.0044,NICKEL,ALLOY,16,6)
    for j in [-1,0,1]:
        cyl((-.395,.816,.099+.013*j),(-.335,.816,.099+.013*j),.003,STEEL,ALLOY,6)
    for j in [-2,-1,0,1,2]:
        x=-.518+j*.024
        cyl((x,.956,-.047),(x,.956,.247),.004,NICKEL,ALLOY,7)
    # The tap and its lever sit just below the spice rack.
    turn((-.58,.92,-.08),[(0,.041),(.018,.044),(.024,.03),(.138,.029),
                            (.145,.034),(.157,.034),(.168,.021)],NICKEL,ALLOY,17)
    tube([(-.58,1.068,-.08),(-.58,1.16,-.08),(-.575,1.204,-.067),
          (-.56,1.229,-.035),(-.54,1.231,.018),(-.526,1.213,.052),
          (-.52,1.18,.085),(-.52,1.157,.078)],.016,NICKEL,ALLOY,12)
    cyl((-.52,1.171,.082),(-.52,1.153,.078),.022,BRASS,ALLOY,12)
    cyl((-.58,1.018,-.08),(-.492,1.018,-.08),.021,BRASS,ALLOY,14)
    tube([(-.496,1.018,-.08),(-.495,1.064,-.081),(-.481,1.116,-.091)],
         .008,STEEL,ALLOY,8)


def stove():
    # Same two hobs, same hot surface as GalleyCounter.RING (y=.960).
    rounded((.29,.931,0),(.569,.024,.399),BLACKTOP,ENAMEL,.034,.007)
    frame((.29,.943,0),(.555,.376),.031,.004,NICKEL,ALLOY,5,Y)
    for x in [.15,.43]:
        turn((x,.942,0),[(0,.117),(.006,.119),(.011,.113),(.014,.089)],MINT,ALLOY,30)
        cyl((x,.953,0),(x,.958,0),.106,BLACKTOP,POT,30)
        for r in [.092,.106]:
            hoop((x,.958,0),r,.0027,STEEL,ALLOY,28,5)
    # End-grain board under the existing removable knife.
    with place((.06,.922,.347)):
        rounded((0,.019,0),(.49,.038,.215),OAK,WOOD,.019,.006)
        for i in range(7):
            c=("c59a69","ae7046","ce945a")[i%3]
            box(((i-3)*.068,.039,0),(.0675,.007,.209),c,WOOD,.0012)
        cyl((.205,.042,-.078),(.205,.044,-.078),.013,EARTH,PLAIN,12)
        hoop((.205,.044,-.078),.014,.002,BRASS,ALLOY,14,5)


def towel():
    # The cloth is tucked under a rail at the sink and folded over the lip.
    def fall(u,v):
        crease=.007*sin(9*pi*u+v*3)+.004*sin(15*u-v)
        x=-.398+.201*u+.018*sin(v*5)
        if v<.39:
            return x,.937+crease*.38,.283+.527*v
        if v<.51:
            a=(v-.39)/.12*pi/2
            return x,.886+(.051+crease)*cos(a),.489+(.079+crease)*sin(a)
        return x,.886-(v-.51)*.689+.006*cos(u*13),.568+crease+.008*sin(v*8)
    quilt(21,26,fall,LINEN,CANVAS,False,lining=True)
    closed_edge(fall,24,.0037,IVORY)
    for x,col,r in [(.137,"466f84",.0047),(.191,"678097",.002),
                    (.802,"466f84",.0039),(.847,"526c79",.0021)]:
        tube([fall(x,j/28) for j in range(29)],r,col,CANVAS,6)
    for v in [.91,.94]:
        tube([fall(i/24,v) for i in range(25)],.0034,"456077",CANVAS,5)
    cyl((-.515,.943,.288),(-.259,.943,.288),.006,BRASS,ALLOY,8)


def rail():
    # Keep the four original utensils in their old order. The hangers sit
    # behind the swing of the removable ladle used during a passenger meal.
    for x in [-.752,.743]:
        cyl((x,1.506,-.252),(x,1.506,-.145),.013,NICKEL,ALLOY,10)
    cyl((-.771,1.506,-.151),(.767,1.506,-.151),.012,BRASS,ALLOY,12)
    for i,x in enumerate([-.155,.065,.228,.392]):
        with place((x,1.506,-.151),roll([-.121,.023,-.025,.049][i])):
            tube([(0,-.035,-.021),(0,.009,-.021),(0,.015,-.013),(0,.015,.012),
                  (0,.008,.022),(0,-.054,.022)],.005,GOLD,ALLOY,6)
            facing((0,-.114,.019),(.034,.152,.023),EARTH,WOOD,.013,.006,3)
            for y in [-.058,-.155]:
                cyl((0,y,.026),(0,y,.034),.0035,STEEL,ALLOY,7)
            cyl((0,-.179,.019),(0,-.263,.019),.009,NICKEL,ALLOY,10)
            if i==0:
                with place((0,-.349,.019),pitch(pi/2)):
                    turn(O,[(-.025,.087),(-.019,.109),(.008,.128),(.019,.129),
                            (.019,.122),(.013,.121),(-.011,.099)],COPPER,ALLOY,23)
                    hoop((0,.016,0),.127,.004,GOLD,ALLOY,23,6)
                    cyl((0,-.017,0),(0,-.008,0),.105,NAVY,ENAMEL,24)
                    for side in (-1,1):
                        cyl((side*.017,-.002,-.087),(side*.017,.008,-.087),.006,STEEL,ALLOY,7)
            elif i==1:
                with place((0,-.314,.018),pitch(pi/2)):
                    turn(O,[(-.024,.018),(-.016,.034),(0,.051),(.019,.061),(.019,.055),
                            (-.003,.041),(-.011,.028)],STEEL,ALLOY,16)
            elif i==2:
                facing((0,-.312,.015),(.092,.132,.009),NICKEL,ALLOY,.016,.004,3)
                for j in [-1,0,1]:
                    facing((j*.021,-.317,.021),(.01,.081,.003),NAVY,ENAMEL,.005,.001,3)
            else:
                for j in range(4):
                    with place((0,-.327,.023),yaw(j*pi/4)):
                        tube([(.043*sin(k*pi/9),.092*cos(k*pi/9),0) for k in range(19)],
                             .003,STEEL,ALLOY,5,closed=True)


def spice(p,c,k):
    with place(p):
        turn(O,[(0,.046),(.013,.057),(.106,.057),(.114,.051)],c,POT,15)
        for y in [.016,.101]:hoop((0,y,0),.057,.0024,GOLD,ALLOY,15,4)
        turn(O,[(.112,.06),(.129,.06),(.133,.046),(.137,.044)],BRASS,ALLOY,16)
        facing((0,.062,.055),(.072,.045,.005),IVORY,PLAIN,.008,.002,2)
        for j in range(k+1):
            x=(j-k*.5)*.016
            cyl((x,.062,.058),(x,.062,.063),.0048,NAVY,PLAIN,7)


def shelves():
    # Short condiment shelf, held by two brackets.
    rounded((-.557,1.288,-.17),(.458,.025,.174),WALNUT,WOOD,.024,.006)
    for j,x in enumerate([-.69,-.553,-.416]):
        spice((x,1.302,-.162),["b98139",PETROL,TILE][j],j)
    for s in [-1,1]:
        x=-.553+s*.207
        tube([(x,1.262,-.247),(x,1.262,-.086),(x,1.356,-.086)],.006,BRASS,ALLOY,6)
    cyl((-.765,1.337,-.085),(-.341,1.337,-.085),.005,BRASS,ALLOY,8)
    for j in range(2):
        y=1.405-j*.221
        x=.678
        rounded((x,y,-.152),(.362,.026,.207),WALNUT,WOOD,.029,.007)
        tube([(x-.163,y,-.067),(x-.163,y+.061,-.038),(x+.163,y+.061,-.038),
              (x+.163,y,-.067)],.0065,BRASS,ALLOY,6)
        for k in range(3):
            with place((x,y+.015+k*.027,-.151)):
                turn(O,[(0,.056),(.011,.071),(.046,.102),(.059,.103),(.059,.097),
                        (.051,.094),(.024,.066)],BONE if j else "669080",POT,17)
                hoop((0,.055,0),.103,.0035,BRASS,ALLOY,17,5)


def kettle():
    with place((.727,.92,.088),yaw(-.255)):
        turn(O,[(0,.083),(.011,.087),(.018,.095),(.034,.093),(.136,.082),
                (.153,.066),(.161,.061)],BONE,POT,20)
        for y,r in [(.015,.091),(.149,.074),(.168,.064)]:
            hoop((0,y,0),r,.004,NICKEL,ALLOY,17,5)
        turn(O,[(.157,.062),(.169,.063),(.184,.032),(.187,.015)],BRASS,ALLOY,16)
        cyl((0,.182,0),(0,.206,0),.013,RUBBER,ENAMEL,10)
        path=[(-.088*cos(i*pi/10),.144+.14*sin(i*pi/10),0) for i in range(11)]
        tube(path,.008,NICKEL,ALLOY,8)
        tube(path[2:9],.012,RUBBER,CANVAS,9)
        with place((-.061,.067,0),roll(.693)):
            turn(O,[(0,.032),(.074,.023),(.11,.019),(.116,.021)],BONE,POT,14)
            hoop((0,.116,0),.02,.003,NICKEL,ALLOY,12,6)
            cyl((0,.116,0),(0,.118,0),.015,RUBBER,PLAIN,10)


def breakfast():
    # Drinking cups in a retainer. No static water or food on the two hobs.
    for i,x in enumerate([.57,.72]):
        with place((x,.92,.33)):
            turn(O,[(0,.052),(.011,.054),(.105,.063),(.112,.062)],IVORY,POT,16)
            for y in [.029,.081]:hoop((0,y,0),.06,.003,PETROL,ENAMEL,16,5)
            cyl((0,.112,0),(0,.125,0),.062,PETROL,ENAMEL,16)
            cyl((0,.125,0),(0,.132,0),.026,BRASS,ALLOY,12)
    frame((.645,.944,.33),(.319,.165),.046,.006,BRASS,ALLOY,4,Y)
    for x in [.487,.803]:
        for z in [.308,.352]:
            cyl((x,.921,z),(x,.943,z),.007,NICKEL,ALLOY,7)
    # Salad herbs and berries in small fitted pots beside the sink.
    with place((-.747,.919,.049)):
        turn(O,[(0,.057),(.013,.064),(.102,.082),(.109,.086),(.118,.086)],IVORY,POT,17)
        hoop((0,.018,0),.065,.004,PETROL,ENAMEL,16,5)
        cyl((0,.118,0),(0,.122,0),.079,"39251a",PLAIN,15)
        for j in range(9):
            a=j*2.399
            top=(.123*cos(a),rr(.195,.314),.109*sin(a))
            p=(.032*cos(a),.118,.019*sin(a))
            cyl(p,top,.003,"718233",LEAF,5)
            for k in range(5):
                q=mix(p,top,k/5.)
                tip=add(q,(((-1)**k)*.047,.036,.018*cos(a)))
                leaf(q,tip,.012,choose(("699244","8d9d35","498445")),rr(-.8,.9),False)
    with place((-.689,.919,.356)):
        turn(O,[(0,.061),(.022,.083),(.074,.11),(.084,.109),(.087,.103),
                (.042,.081)],LINEN,POT,18)
        hoop((0,.08,0),.108,.0035,BRASS,ALLOY,17,5)
        cyl((0,.063,0),(0,.074,0),.091,"643845",PLAIN,16)
        for j in range(27):
            r=.0157*j**.5
            p=(r*cos(2.4*j),.108-.0011*j,r*sin(2.4*j))
            ell(p,(.018,.017,.018),choose(("a72433","395877","b64346","86405c")),POT,7,4)


@fixed_seed(31307)
def build():
    joinery()
    sink()
    stove()
    towel()
    rail()
    shelves()
    kettle()
    breakfast()
