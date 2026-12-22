# SPDX-License-Identifier: GPL-3.0-or-later
"""Shared desk. The screen, radio spectrum, receivers and plate slots are
live Godot fixtures on either side of the same desk coordinate system."""
from joinery import *
STEEL = "71868d"

# Single-line legends for the molded double-shot keys. Left to right by row.
LEGENDS = {
    'A':'06803066 1545','B':'0600405112234354654606 0333','C':'510130060456',
    'D':'06003051553606','E':'50000656 0343','F':'500006 0343',
    'G':'411001051646554333','H':'0006 0353 5056','I':'1050 3036 1656',
    'J':'2050 5055461504','K':'0006 0350 0356','L':'000656',
    'M':'0600235056','N':'06005650','O':'104051554616050110',
    'P':'06004051524303','Q':'104051554616050110 3356','R':'06004051524303 2356',
    'S':'50100102134354554606','T':'0050 3036','U':'000516465550',
    'V':'002650','W':'0016234650','X':'0056 0650','Y':'002350 2326',
    'Z':'00500656','<':'500356 0353','>':'053650 3033','^':'032053 2026',
}
KEYS = ['QWERTYUIOP<','ASDFGHJKL^>','ZXC    VBNM']


def letter(p,code):
    with place(p):
        if code==' ':
            box(O,(.137,.001,.002),EDGE,ENAMEL,0)
            return
        for stroke in LEGENDS[code].split():
            points=[((int(i)-2.5)*.003,0,(int(j)-3)*.003) for i,j in zip(stroke[::2],stroke[1::2])]
            for a,b in zip(points,points[1:]):
                if a!=b:beam(a,b,.00234,.001,DEEP,PLAIN,0)


def keyboard():
    for side in [-1,1]:
        x=side*.454
        rounded((x,.723,.203),(.808,.015,.222),INK,ENAMEL,.051,.005)
        cord((x,.73,.203),.823,.231,.057,.005,EDGE)
    for j,keys in enumerate(KEYS):
        for i,symbol in enumerate(keys):
            if j==2 and i in [4,5,6]:continue
            wide=j==2 and i==3
            at=(-.776+(i+(1.5 if wide else 0))*.064,.732,.145+j*.055)
            with place(at,pitch(-.077)):
                k=.246 if wide else .055
                rounded(O,(k,.014,.044),DEEP,ENAMEL,.009,.003,2)
                rounded((0,.009,0),(k-.002,.015,.043),IVORY if j!=2 else CANE,ENAMEL,.009,.005,3)
                rounded((0,.016,0),(k-.015,.007,.035),CHALK if j!=2 else 'cdae86',ENAMEL,.007,.003,2)
                letter((0,.0204,.001),symbol)
    for j in range(6):
        x=.284+j*.06
        with place((x,.738,.191),pitch(-.096)):
            rounded(O,(.054,.024,.088),NICKEL,ALLOY,.011,.005)
            rounded((0,.008,0),(.047,.021,.078),IVORY if j!=5 else COPPER,ENAMEL,.009,.006)
            for dx in [-1,0,1]:box((dx*.009,.0188,.018),(.003,.001,.015),CANE,ENAMEL,0)
        rounded((x,.732,.254),(.033,.004,.006),CYAN if j==0 else '38867e',LIT if not j else ENAMEL,.002)
    for x in [.163,.738]:
        with place((x,.729,.199)):
            turn(O,[(0,.086),(.008,.084),(.011,.067)],'19292b',PLAIN,32)
            hoop((0,.008,0),.082,.003,EDGE,N=34)
            turn(O,[(.011,.062),(.018,.056),(.023,.053),(.058,.052),(.064,.05),(.066,.047)],COPPER,ALLOY,40)
            turn(O,[(.066,.043),(.069,.042)],EDGE,ALLOY,36)
            for j in range(28):
                with place(O,yaw(j*tau/28)):
                    box((0,.04,.052),(.004,.031,.003),'6e4532',ALLOY,0)
            for j in range(15):
                with place(O,yaw(2.32-j*4.64/14)):
                    box((0,.012,-.07),(.004,.002,.012 if j%3==1 else .006),IVORY,LIT if j%3==1 else ENAMEL,0)
            box((0,.07,-.031),(.005,.002,.023),INK,PLAIN,0)
            cyl((0,.07,-.031),(0,.071,-.031),.0024,MILK,LIT,8)


def headset():
    # A double steel spring inside a padded leather band. The arc rests
    # over the peg, with both pads turned slightly toward the listener.
    with place((-.73,.47,.319),yaw(.47)):
        for side in (-1,1):
            hoop_path=[(.128*cos(a),.016+.124*sin(a),.012*side)
                       for a in [(j/38*1.10-.05)*pi for j in range(39)]]
            tube(hoop_path,.0042,NICKEL,ALLOY,6)
        for radius,y,w,r,k in [(.126,.014,.046,.018,HIDE),(.139,.019,.044,.009,'49392d')]:
            for j in range(18):
                a,b=pi*(.137+.726*j/18),pi*(.137+.726*(j+1)/18)
                with place((radius*cos((a+b)/2),y+radius*sin((a+b)/2),0),roll((a+b)/2)):
                    box(O,(r,.021,w),k,FLOOR,.004)
        for s in (-1,1):
            with place((s*.125,.016,0),roll(s*.22)):
                rounded(O,(.027,.052,.048),INK,ENAMEL,.012)
                stud(0,0,.024,.008,EDGE)
            with place((s*.094,-.061,0),roll(s*.26)):
                with place(O,yaw(s*pi/2)):
                    with place(O,pitch(pi/2)):
                        turn(O,[(-.024,.064),(.021,.069),(.029,.066),(.033,.051),(.043,.039),(.047,.026)],CHALK,ENAMEL,28)
                        turn(O,[(.044,.029),(.05,.028)],PETROL,ENAMEL,22)
                        hoop((0,.025,0),.066,.005,EDGE,N=30)
                        hoop((0,.008,0),.068,.004,STEEL,N=32)
                        hoop((0,-.032,0),.055,.018,'49372f',FLOOR,36,10)
                        for j in range(15):
                            with place(O,yaw(j*tau/15)):
                                cyl((0,.035,.048),(0,.037,.048),.0026,SEAL,PLAIN,6)
                    badge((0,0,.051),.042,.042)
                tube([(s*.054,.001,-.032),(s*.067,.004,-.029),(s*.06,.054,-.023),
                      (s*.045,.078,-.01),(s*.045,.078,.01),
                      (s*.06,.054,.023),(s*.067,.004,.029),(s*.054,.001,.032)],.005,EDGE)
                stud(s*.052,0,.036,.009)
    # The contact and the cable terminate in a keyed jack above floor level.
    cyl((-.744,.615,.195),(-.744,.582,.197),.015,EDGE)
    tube([(-.744,.584,.198),(-.744,.582,.307),(-.744,.587,.342),(-.744,.607,.35)],.01,STEEL)
    tube([(-.68,.359,.288),(-.678,.315,.282),(-.66,.266,.265),(-.636,.232,.255)],.005,INK,PLAIN,7)
    wire=[]
    for i in range(132):
        t=i/131
        x=-.636+.221*t
        y=.232-.116*sin(t*pi*.86)+.046*t
        wire.append((x-.012*cos(t*26*pi)*sin(pi*t),y+.012*cos(t*26*pi),.255-.088*t+.013*sin(t*26*pi)))
    tube(wire,.0045,'2e2625',PLAIN,6)
    tube([wire[-1],(-.403,.262,.165),(-.405,.343,.149),(-.426,.407,.158),
          (-.459,.435,.165),(-.473,.493,.178)],.006,INK,PLAIN,7)
    cyl((-.473,.476,.178),(-.473,.537,.178),.016,EDGE,ALLOY,14)


def column():
    # A continuous flared pedestal. Open space under the corners for bags
    # and the hanging headset, matching the collision column.
    rounded((0,.044,-.019),(1.16,.086,.631),DEEP,ENAMEL,.206,.028,8)
    rounded((0,.087,-.019),(1.061,.039,.574),TEAL,ENAMEL,.155,.013,7)
    cord((0,.096,-.019),1.041,.557,.169,.006,EDGE)
    mesh=meshes[ENAMEL]
    last=[]
    edges=[]
    shape=[(.103,.936,.49),(.13,.882,.46),(.184,.823,.419),(.243,.739,.367),
           (.32,.717,.35),(.382,.765,.369),(.41,.846,.389),(.43,.929,.403),
           (.48,1.27,.438),(.525,1.493,.461),(.573,1.587,.513),(.628,1.671,.572)]
    for j,(y,w,d) in enumerate(shape):
        outline_row=outline(w,d,.095,n=8)
        row=[]
        for k,(x,z,_) in enumerate(outline_row):
            a=(k//9+k%9/8)*pi/2
            p=shape[max(0,j-1)]
            q=shape[min(j+1,len(shape)-1)]
            n=norm((cos(a),-.5*((q[1]-p[1])*abs(cos(a))+(q[2]-p[2])*abs(sin(a)))/(q[0]-p[0]),sin(a)))
            row.append(mesh.vertex((x,y,z-.033),n,PETROL,x,z+y))
        row.append(row[0])
        if last:mesh.connect(last,row)
        last=row
        edges.append((w*.5-.075,y,d*.5-.033))
    for s in (-1,1):
        tube([(s*x,y,z) for x,y,z in edges],.008,EDGE)
        with place((0,0,-.033),yaw(0 if s>0 else pi)):
            face((0,.303,.177),(.52,.207,.046),INK,ENAMEL,.047,.013)
            bead((0,.303,.20),.504,.19,.041,.006,COPPER)
            grille((0,.303,.211),.401,.117,4)
            for x in [-.224,.224]:stud(x,.305,.201,.011)
            for x in [-.364,.364]:
                rounded((x,.073,.309),(.124,.009,.012),WARM,LIT,.005)
    # Fixed sockets have their own real contacts and lit cards.
    rounded((0,.621,-.005),(1.804,.075,.614),DEEP,ENAMEL,.153,.018,7)
    for x in (-.454,.454):
        face((x,.59,.294),(.368,.114,.047),PETROL,ENAMEL,.027,.005)
        for dx in (-.158,.158):stud(x+dx,.584,.319,.008,EDGE)


def body():
    column()
    rounded((0,.68,0),(1.98,.084,.794),WOODGRAIN,WOOD,.179,.02,8)
    cord((0,.689,0),1.979,.793,.178,.005,EDGE)
    rounded((0,.717,0),(1.923,.027,.734),TEAL,ENAMEL,.142,.008,7)
    cord((0,.726,0),1.928,.739,.154,.006,EDGE)
    # Recess both keypads a little below the rolled edge.
    keyboard()
    with place((0,.928,-.082),pitch(-.56)):
        face((0,0,-.071),(1.925,.553,.139),WOODGRAIN,WOOD,.134,.027,9)
        bead((0,0,-.026),1.925,.552,.134,.004,EDGE)
        face((0,0,-.02),(1.903,.528,.049),DEEP,ENAMEL,.122,.009,8)
        bead((0,0,.001),1.885,.514,.12,.007,EDGE)
        face((0,0,.003),(1.852,.478,.013),PETROL,ENAMEL,.109,.004,8)
        for side in [-1,1]:
            x=side*.441
            face((x,0,.009),(.849,.415,.011),SEAL,PLAIN,.077,.004,7)
            bead((x,0,.013),.855,.418,.079,.005,EDGE)
            face((x,0,.014),(.816,.381,.006),'081d20',PLAIN,.063,.002,8)
            box((x-.31*side,.17,.019),(.071,.009,.003),CYAN,LIT,.001)
            for xx in (-.395,.395):
                for y in (-.193,.193):stud(x+xx,y,.015,.0068,EDGE,False)
            for y in (-.112,.112):stud(side*.891,y,.011,.012)
        for y in (-.164,.164):stud(0,y,.012,.01)
        # A continuous rear instrument grille, clear of the identification tab.
        with place((0,0,-.128),yaw(pi)):
            face((0,0,-.004),(1.887,.514,.037),PETROL,ENAMEL,.116,.008,7)
            bead((0,0,.015),1.831,.463,.097,.005,EDGE)
            for s in (-1,1):
                grille((s*.49,.013,.009),.64,.178,5,TEAL)
                for y in (-.171,.171):stud(s*.813,y,.016,.009,EDGE)
                for y in (-.143,.155):box((s*.486,y,.018),(.366,.005,.002),COPPER,ALLOY,0)
            badge((0,.103,.016),.085,.091)
    # Fixed clip with a vacuum flask, outside the typing area.
    with place((-.868,.731,.022)):
        turn(O,[(0,.077),(.015,.078),(.022,.068)],INK,ENAMEL,28)
        turn(O,[(.019,.058),(.039,.058),(.05,.052),(.197,.052),(.21,.045)],'799391',ALLOY,32)
        turn(O,[(.048,.054),(.063,.055),(.146,.055),(.161,.053)],BURL,FLOOR,28)
        for y in [.046,.157,.197,.208]:hoop((0,y,0),.053,.003,EDGE,N=28)
        turn(O,[(.205,.046),(.213,.053),(.232,.051),(.237,.047)],INK,ENAMEL,28)
        rounded((0,.239,.011),(.028,.009,.061),TEAL,ENAMEL,.009,.003)
        badge((0,.104,.055),.061,.065)
    headset()
