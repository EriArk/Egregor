# SPDX-License-Identifier: GPL-3.0-or-later
"""Bridge furniture built at working size. All joints in pilot_seat space."""
from joinery import *

STEEL = '617583'
BLUE = '274950'
LEATHER = 'a65e35'
SADDLE = '713622'
THREAD = 'd0a875'


def base():
    rounded((0,.03,.32),(.846,.059,1.003),DEEP,ENAMEL,.214,.018,7)
    cord((0,.054,.32),.796,.948,.19,.008,EDGE)
    for side in [-1,1]:
        x=side*.275
        rounded((x,.061,.32),(.123,.032,.797),STEEL,ALLOY,.056,.006)
        rounded((x,.081,.32),(.084,.023,.762),SEAL,PLAIN)
        rounded((x,.089,.32),(.039,.018,.744),NICKEL,ALLOY)
        for i in range(14):
            box((x,.099,.015+i*.045),(.03,.002,.004),INK,ENAMEL,0)
        for z in [.038,.661]:
            with place((side*.17,.062,z),pitch(-pi/2)):
                stud(0,0,0,.015,EDGE)
        rounded((x,.074,.002),(.124,.023,.011),WARM,LIT)
    # Forward edge of the swivel is kept free of the two fixed grips.
    rounded((0,.065,.033),(.248,.026,.063),PETROL)
    rounded((0,.083,.033),(.172,.01,.016),WARM,LIT)


def runner():
    for s in [-1,1]:
        rounded((.268*s,.129,.38),(.105,.086,.516),BLUE)
        for z in [.232,.525]:
            with place((s*.322,.125,z),yaw(s*pi/2)):
                stud(0,0,0,.022,EDGE)
    rounded((0,.144,.38),(.62,.083,.489),PETROL,ENAMEL,.138)
    cord((0,.169,.38),.62,.49,.138,.008,EDGE)
    with place((0,0,.38)):
        turn(O,[(.171,.216),(.205,.207),(.225,.184),(.234,.181)],INK,ENAMEL,36)
        for j in range(4):
            y=.224+.025*j
            turn(O,[(y,.167),(y+.007,.19),(y+.016,.19),(y+.023,.16)],'2b2826',PLAIN,32)
        turn(O,[(.306,.166),(.314,.193),(.33,.193),(.34,.202),(.346,.231),(.381,.234)],STEEL,ALLOY,36)
        for y,r in [(.214,.201),(.337,.20),(.355,.232)]:hoop((0,y,0),r,.006,EDGE,N=42)


def seat():
    # Deep lip, forward leg support and molded mineral blue shell.
    rounded((0,.392,.401),(.688,.087,.636),DEEP,ENAMEL,.157,.026,6)
    cord((0,.38,.401),.68,.628,.154,.006,NICKEL)
    rounded((0,.419,.401),(.685,.066,.626),PETROL,ENAMEL,.153,.025,6)
    pad((0,.472,.35),(.55,.138,.474),LEATHER)
    cord((0,.473,.35),.55,.471,.094,.004,SADDLE,CANVAS,8)
    for s in [-1,1]:
        with place((s*.275,.491,.37),roll(s*.247)):
            pad(O,(.127,.149,.504),SADDLE,width=8,rows=10)
            tube([(0,.07,.155),(0,.074,.115),(0,.074,-.166),(0,.062,-.201)],.0025,TAN,FLOOR)
        with place((s*.278,.402,.54),yaw(s*.5*pi)):
            turn((0,0,.005),[(-.015,.068),(.017,.065)],BLUE,ENAMEL,14)
        beam((s*.27,.427,.572),(s*.25,.66,.65),.068,.091,BLUE,ENAMEL)
    with place((0,.47,.5),pitch(.16)):
        # A removable rear leather roll and the twin stays of the head restraint.
        face((0,.357,.089),(.667,.694,.165),DEEP,ENAMEL,.145,.052,8)
        face((0,.372,.136),(.66,.644,.136),PETROL,ENAMEL,.126,.047,8)
        bead((0,.364,.193),.588,.58,.103,.007,INK,ENAMEL,8)
        face((0,.364,.191),(.572,.566,.029),'1e484e',ENAMEL,.099,.012,6)
        bead((0,.364,.208),.565,.562,.094,.0035,EDGE)
        grille((0,.544,.202),.359,.054,2)
        for x in (-.24,.24):
            for y in (.152,.593):stud(x,y,.208,.009,EDGE)
        badge((0,.304,.209),.091,.103)
        for x in (-.138,.138):
            box((x,.707,.124),(.042,.215,.031),EDGE,ALLOY,.011)
            face((x,.646,.189),(.049,.126,.05),COPPER,ALLOY,.024,.005)
            for y in (.607,.686):stud(x,y,.215,.012,EDGE)
        # Leave room for the hand riding the real transfer handle.
        tube([(-.167,.656,.158),(-.174,.693,.196),(-.154,.71,.226),
              (.154,.71,.226),(.174,.693,.196),(.167,.656,.158)],.016,EDGE,ALLOY,10)
        cyl((-.11,.71,.226),(.11,.71,.226),.021,SADDLE,FLOOR,12)
        # Headrest in a separately piped oxhide bag.
        with place((0,.833,.078),pitch(-.12)):
            pad(O,(.511,.219,.206),SADDLE,soft=.64)
            for x in [-.198,.198]:
                with place((x,0,0),yaw(pi/2)):
                    bead(O,.207,.211,.068,.0045,TAN,FLOOR)
                    stitch((0,0,.012),.204,.211,.071,THREAD,.00162,.014)
        for i in range(4):
            pad((0,.121+i*.141,-.021),(.389+i*.023,.156,.113),LEATHER,width=8,rows=8)
        for s in (-1,1):
            with place((s*.257,.389,-.013),roll(-s*.149)):
                pad(O,(.117,.472,.163),HIDE,width=9,rows=10)
                tube([(0,-.201,-.072),(.005,-.136,-.077),(0,.145,-.08),(0,.201,-.061)],.003,TAN,FLOOR)
            beam((s*.166,.635,-.09),(s*.096,.083,-.09),.036,.014,'323232',CANVAS,.004)
            box((s*.109,.168,-.1),(.048,.075,.019),EDGE,ALLOY,.005)
            box((s*.109,.169,-.114),(.027,.025,.008),'873621',ENAMEL,.002)
            beam((s*.244,.047,.07),(s*.301,.403,.098),.038,.122,BLUE,ALLOY)
            with place((s*.328,.356,.094),yaw(s*pi/2)):
                for yy in (.029,-.129):stud(0,yy,.004,.017,EDGE)


def arm(s):
    with place((s*.323,.42,.57),yaw(s*pi/2)):
        with place(O,pitch(pi/2)):
            turn(O,[(-.034,.101),(.031,.101),(.055,.094),(.059,.081)],PETROL,ENAMEL,28)
            turn(O,[(.059,.073),(.068,.069)],EDGE,ALLOY,28)
            turn(O,[(.068,.048),(.072,.045)],STEEL,ALLOY,26)
            hoop((0,.07,0),.047,.004,NICKEL,N=25)
    beam((s*.373,.442,.529),(s*.376,.674,.395),.083,.093,DEEP,ENAMEL)
    beam((s*.408,.45,.525),(s*.414,.634,.41),.028,.039,EDGE,ALLOY,.009)
    rounded((s*.379,.656,.311),(.139,.061,.416),PETROL,ENAMEL,.061,.014)
    cord((s*.379,.674,.311),.135,.41,.06,.007,EDGE)
    pad((s*.379,.717,.311),(.143,.078,.416),HIDE,width=7,rows=10)
    cord((s*.379,.716,.311),.143,.413,.047,.004,TAN,FLOOR)
    with place((s*.379,.75,.311),pitch(pi/2)):
        stitch(O,.116,.363,.036,THREAD,.0012,.019)


def control(s):
    if s>0:
        cyl(O,(-.018,.102,0),.016,STEEL,N=12)
        with place((-.018,.108,-.002),pitch(-.12)):
            turn(O,[(-.064,.024),(-.057,.031),(-.032,.026),(.031,.027),(.051,.034),
                    (.061,.034),(.066,.023)],INK,FLOOR,18)
            hoop((0,-.057,0),.029,.003,EDGE,N=18)
            hoop((0,.047,0),.034,.003,EDGE,N=18)
            turn(O,[(.065,.016),(.071,.014)],'a34022',ENAMEL,16)
            for k in range(3):hoop((0,-.029+k*.017,0),.027,.0028,SEAL,ENAMEL,16)
            box((-.02,.035,-.019),(.023,.024,.032),COPPER,ALLOY,.006)
    else:
        beam(O,(.018,.084,0),.03,.022,STEEL,ALLOY)
        with place((.018,.09,0)):
            rounded(O,(.101,.048,.065),INK,FLOOR,.017,.013)
            for x in (-.031,0,.031):
                box((x,.024,0),(.008,.006,.04),EDGE,ALLOY,.002)


def grip_pods():
    for s in [-1,1]:
        x=s*.265
        # Narrow column below the lever pivot, clear of the folding arm.
        rounded((x,.361,-.024),(.175,.531,.278),DEEP,ENAMEL,.052,.018)
        rounded((x,.638,.076),(.171,.126,.351),PETROL,ENAMEL,.057,.019)
        cord((x,.657,.076),.17,.35,.057,.005,EDGE)
        with place((x,.695,.18)):
            turn(O,[(0,.061),(.013,.064),(.023,.059)],EDGE,ALLOY,20)
            turn(O,[(.021,.055),(.028,.046),(.049,.024)],SEAL,PLAIN,20)
            for j in range(3):hoop((0,.027+.007*j,0),.05-.008*j,.003,STEEL,ALLOY,16)
        with place((x,.708,.027),pitch(-pi/2)):
            grille(O,.109,.112,5)
        with place((s*.131,.184,-.038),pitch(.27)):
            rounded(O,(.129,.045,.202),STEEL,ALLOY,.024)
            for i in range(5):box((0,.023,(i-2)*.039),(.11,.008,.013),SEAL,PLAIN,.003)
            for off in (-.042,.042):
                beam((off,0,-.025),(off,-.146,.095),.02,.02,STEEL,ALLOY)


def sweep(x,y,z):
    return (x,y,z+.156*x*x)


def fender(left,right,path,ink,material,steps=48):
    """Glass-facing hood extruded along the sweep of the bow. The stepped
    profile keeps the two retractable display slots clear on the pilot side."""
    v=meshes[material]
    last=[]
    for j in range(steps+1):
        x=left+(right-left)*j/steps
        line=[]
        for k,(y,z) in enumerate(path):
            a=path[max(0,k-1)]
            b=path[min(k+1,len(path)-1)]
            n=norm(cross((0,b[0]-a[0],b[1]-a[1]),(1,0,.312*x)))
            line.append(v.vertex(sweep(x,y,z-.171*smooth(1.38,1.69,abs(x))),n,ink,x*.39,(y+z)*2))
        if last:v.connect(last,line)
        last=line


def arc_rail(left,right,y,z,r,col,mat=ALLOY,count=40):
    tube([sweep(x,y,z-.171*smooth(1.38,1.69,abs(x))) for x in [left+(right-left)*j/count for j in range(count+1)]],r,col,mat,8)


def repeater(s):
    # Instruments on the fixed bridge still use the game's own four
    # glass surfaces. These dimensions follow ShipInterior.flight_deck.
    with place((s*.294,.903,-.052),yaw(-s*.14)):
        with place(O,pitch(-.52)):
            with place(O,pitch(pi/2)):
                turn(O,[(-.156,.126),(-.126,.138),(-.03,.138),(-.008,.134),(0,.132)],PETROL,ENAMEL,40)
                turn(O,[(-.011,.134),(.006,.133),(.013,.125),(.012,.118),(.004,.112),
                        (-.002,.112)],EDGE,ALLOY,44,False)
                turn(O,[(-.008,.113),(.001,.113)],'09191c',PLAIN,44)
                hoop((0,.006,0),.113,.003,TEAL,ENAMEL,50)
            for j in range(32):
                with place(O,roll(tau*j/32)):
                    box((0,.124,.013),(.0023,.008 if j%4==0 else .004,.0007),INK,PLAIN,0)
    with place((s*.629,.927,-.025),yaw(-s*.32)):
        with place(O,pitch(-.56)):
            face((0,0,-.106),(.504,.263,.207),DEEP,ENAMEL,.052,.026,6)
            face((0,0,-.021),(.483,.241,.043),TEAL,ENAMEL,.047,.014)
            bead((0,0,.002),.467,.224,.036,.0048,EDGE)
            face((0,0,.0005),(.449,.196,.008),SEAL,PLAIN,.022)
            bead((0,0,.003),.449,.196,.022,.0031,NICKEL)
            for i in (-1,1):
                for j in (-1,1):
                    stud(i*.223,j*.099,.004,.0057,NICKEL,False)
    # Small grouped warm marker lights, reading vents and a storage locker
    # outboard. These do not introduce any additional controls.
    with place(sweep(s*1.265,.909,-.138),yaw(-s*.38)):
        with place(O,pitch(-.48)):
            face((0,0,-.03),(.832,.301,.145),DEEP,ENAMEL,.069,.032)
            face((0,0,.025),(.801,.272,.058),PETROL,ENAMEL,.06,.017)
            bead((0,0,.05),.763,.23,.056,.005,EDGE)
            grille((s*.158,.002,.056),.338,.121,6,STEEL)
            face((-s*.171,.001,.057),(.238,.179,.023),INK,ENAMEL,.033)
            # Insulated fuses under three engraved, sprung retaining clips.
            for i in [-1,0,1]:
                x=-s*.17+i*.066
                with place((x,.027,.077),pitch(pi/2)):
                    turn(O,[(-.009,.026),(.012,.027),(.021,.022)],NICKEL,ALLOY,16)
                    turn(O,[(.019,.019),(.024,.018),(.032,.013)],CANE if i else CYAN,LIT,14)
                for offset in [-.018,.018]:stud(x+offset,-.043,.069,.005,NICKEL,False)
                box((x,-.043,.072),(.019,.009,.006),EDGE,ALLOY,.003)
            for x in (-.346,.346):
                for y in (-.077,.077):stud(x,y,.057,.008)
    with place(sweep(s*2.045,.833,-.155),yaw(-s*.55)):
        with place(O,pitch(-.46)):
            face((0,0,-.068),(.931,.322,.262),DEEP,ENAMEL,.108,.071)
            face((0,0,.031),(.859,.271,.082),PETROL,ENAMEL,.083,.032)
            face((0,0,.068),(.714,.196,.027),WOODGRAIN,WOOD,.054,.012)
            bead((0,0,.078),.749,.211,.068,.0035,EDGE)
            grille((0,.041,.081),.266,.058,2,INK)
            for x in (-.309,.309):
                for y in (-.049,.049):stud(x,y,.082,.01)
            # A varnished wood handle on a pair of nickel cheeks.
            for x in (-.18,.18):cyl((x,-.036,.083),(x,-.036,.128),.021,NICKEL)
            cyl((-.186,-.036,.128),(.186,-.036,.128),.016,BURL,WOOD,16)
            for x in (-.164,.164):cyl((x-.009,-.036,.128),(x+.009,-.036,.128),.017,EDGE)
    # The lip and its rear supports die away under the sill.
    for x in [1.061,2.474]:
        p=sweep(s*x,.76,-.319)
        with place(p,yaw(-s*atan2(.312*x,1))):
            face((0,-.399,-.044),(.101,.816,.152),TEAL,ENAMEL,.039,.016)
            face((0,-.4,.026),(.069,.687,.035),SEAL,ENAMEL,.023)
            for y in [-.193,-.604]:stud(0,y,.046,.016,EDGE)
    with place(sweep(s*1.819,.521,-.233),yaw(-s*.498)):
        face(O,(1.528,.412,.119),PETROL,ENAMEL,.066,.018)
        # One long fascia with a recessed latch and a short air return.
        face((0,-.016,.059),(1.363,.298,.021),DEEP,ENAMEL,.061)
        face((s*.309,-.016,.072),(.634,.256,.016),BLUE,ENAMEL,.043,.005)
        bead((s*.309,-.016,.080),.603,.225,.037,.003,EDGE)
        face((s*.31,.037,.084),(.21,.061,.019),INK,PLAIN,.026)
        cyl((s*.229,.037,.096),(s*.389,.037,.096),.009,EDGE,N=9)
        for x in [-.566,.566]:
            for y in [-.122,.089]:stud(x,y,.081,.009,EDGE)
        grille((-s*.339,-.026,.073),.386,.097,3,STEEL)
        face((0,.161,.067),(1.13,.014,.017),BURL,WOOD,.007)
        for i in [-1,1]:
            face((i*.495,.159,.078),(.109,.007,.006),WARM,LIT,.003)
    with place(sweep(s*1.954,.19,-.27),yaw(-s*.533)):
        rounded(O,(1.22,.295,.18),DEEP,ENAMEL)


def coaming():
    # Local origin at dash, z -4.59 in the cabin.
    fender(-2.306,2.306,[(.69,-.292),(.721,-.263),(.75,-.166),(.766,-.072),
                          (.785,-.061),(.802,-.048),(.817,-.046),(.825,-.061),(.833,-.273),
                          (.838,-.332),(.825,-.359),(.802,-.367),(.727,-.366),(.69,-.292)],DEEP,ENAMEL)
    fender(-2.311,2.311,[(.762,-.109),(.779,-.057),(.783,-.05),(.81,-.041),
                          (.833,-.047),(.841,-.062),(.835,-.119),(.813,-.145)],WOODGRAIN,WOOD)
    arc_rail(-2.26,2.26,.783,-.051,.006,EDGE)
    arc_rail(-2.24,2.24,.741,-.165,.004,WARM,LIT)
    for xa,xb in [(-2.32,-.932),(-.913,.913),(.932,2.32)]:
        fender(xa,xb,[(.787,-.36),(.871,-.34),(.937,-.282),(.98,-.243),(.991,-.214),
                     (1.0,-.199),(.985,-.159),(.921,-.121),(.866,-.078),(.789,-.069)],PETROL,ENAMEL,24)
        arc_rail(xa,xb,.979,-.239,.009,STEEL)
    # Retaining rails follow the canopy instead of a shelf across the view.
    for s in [-1,1]:
        repeater(s)
        with place((s*.416,.411,-.174)):
            face(O,(.114,.829,.193),DEEP,ENAMEL,.058,.025)
            grille((0,-.055,.097),.088,.373,12)
            face((0,.209,.099),(.047,.018,.008),CYAN,LIT,.008)
            for y in (-.311,.262):stud(0,y,.099,.014,EDGE)
        # Curved wrap behind the end cap, where the dash meets the sill.
        with place(sweep(s*2.385,.765,-.328),yaw(-s*.622)):
            face(O,(.244,.419,.241),PETROL,ENAMEL,.105,.075,7)
            for y in [-.123,.105]:stud(.015*s,y,.128,.014,EDGE)
            face((0,-.009,.125),(.088,.011,.014),WARM,LIT,.018)
        # Two strips of dark anti-glare felt between screen and glass.
        fender(s*.06,s*2.338,[(.703,-.31),(.754,-.48),(.696,-.649),
                               (.656,-.672),(.621,-.686),(.602,-.666)],'19292d',CANVAS)
    with place((0,.897,-.016),pitch(.24)):
        turn(O,[(-.103,.136),(-.058,.13),(-.041,.124),(-.018,.106),(.013,.102)],DEEP,ENAMEL,44)
        hoop((0,.009,0),.103,.006,EDGE,N=46)
        turn(O,[(.009,.096),(.014,.095)],SEAL,PLAIN,40)
        for r in [.046,.077,.092]:hoop((0,.015,0),r,.0014,CYAN,LIT,32,4)
        for i in range(12):
            with place(O,yaw(tau*i/12)):
                box((0,.015,.066),(.002,.001,.028 if i%3==0 else .012),CYAN,LIT,0)
        turn(O,[(.015,.029),(.02,.027),(.026,.019)],CYAN,LIT,24)


def rack():
    # Equipment locker behind a retractable auxiliary display.
    rounded((0,.024,-.072),(.69,.085,.831),INK,ENAMEL,.094,.019,6)
    cord((0,.041,-.072),.687,.829,.094,.004,EDGE)
    rounded((0,.322,0),(.689,.641,.664),PETROL,ENAMEL,.101,.044,8)
    rounded((0,.589,0),(.695,.077,.675),WOODGRAIN,WOOD,.097,.016,7)
    rounded((0,.634,0),(.637,.043,.639),DEEP,ENAMEL,.078,.018,6)
    cord((0,.653,0),.57,.582,.065,.004,EDGE)
    for j in range(3):
        y=.156+.153*j
        face((0,y,.329),(.586,.142,.032),INK,ENAMEL,.028,.009)
        face((0,y,.336),(.562,.12,.038),BLUE,ENAMEL,.022,.008)
        if j==0:
            grille((-.092,y,.354),.24,.066,3)
        else:
            face((-.084,y,.354),(.277,.071,.007),SEAL,PLAIN,.024,.002)
            cyl((-.187,y,.359),(.017,y,.359),.012,EDGE,N=9)
            for x in (-.181,.011):stud(x,y,.368,.009,EDGE)
        for x in (-.253,.253):stud(x,y,.354,.011,EDGE)
        for idx in range(2):
            with place((.109+.04*idx,y,.355),pitch(pi/2)):
                turn(O,[(0,.017),(.013,.015),(.017,.011)],NICKEL,ALLOY,12)
                cyl((0,.017,0),(0,.019,0),.01,WARM if j==0 else STEEL,LIT if j==0 else ALLOY,10)
    for s in (-1,1):
        with place((s*.34,.317,0),yaw(s*pi/2)):
            face(O,(.422,.386,.023),TEAL,ENAMEL,.045)
            bead((0,-.016,.011),.377,.306,.037,.005,COPPER)
            badge((0,-.061,.015),.094,.089,EDGE)
            for x in (-.164,.164):stud(x,.151,.012,.011,EDGE)
            handle=[(-.13,.096,.016),(-.13,.095,.038),(-.118,.095,.054),
                    (.118,.095,.054),(.13,.095,.038),(.13,.095,.016)]
            tube(handle,.012,NICKEL)


def cassette():
    # Front lip of a folding display. The operating glass travels behind it.
    face((0,-.265,.061),(.695,.529,.047),TEAL,ENAMEL,.064,.015)
    face((0,-.265,.084),(.658,.468,.033),INK,ENAMEL,.04,.013)
    face((0,-.266,.104),(.606,.409,.018),PETROL,ENAMEL,.039,.006)
    bead((0,-.266,.11),.617,.422,.043,.0036,NICKEL)
    box((0,-.004,.06),(.681,.012,.041),WOODGRAIN,WOOD,.004)
    face((0,-.365,.108),(.497,.163,.015),BLUE,ENAMEL,.039)
    badge((0,-.355,.118),.091,.089,EDGE)
    for x in (-.181,.181):stud(x,-.366,.118,.01)
    for x in [-.249,.249]:
        for y in [-.106,-.431]:stud(x,y,.114,.011,EDGE)
    face((0,-.134,.124),(.257,.083,.019),DEEP,ENAMEL,.033)
    face((0,-.134,.136),(.206,.016,.008),CYAN,LIT,.007)
    for x in [-.131,.131]:stud(x,-.134,.122,.01)
