# SPDX-License-Identifier: GPL-3.0-or-later
"""The bentwood belt and the four reveals of the after cabin.

The path goes aft from the port settee to the starboard one. Its datum
is the exposed edge, in the same metres as the installed galley, berth,
dressing drum, tank and settees. Cross sections are (height, projection).
"""
from joinery import *

NAVY, BAIZE, GOLD, WALNUT = "162f36", "1c4346", "e0b571", "945535"
OAK, PINE, CLOTH = "a26341", "35594a", "dec8a9"


def point(xz):
    return xz[0], 0, xz[1]


def line(a,b,n=12):
    return [mix(point(a),point(b),j/n) for j in range(n+1)]


def fillet(a,b,c,d,n=15):
    a,b,c,d=map(point,(a,b,c,d))
    def curve(t):
        return mix(mix(mix(a,b,t),mix(b,c,t),t),mix(mix(b,c,t),mix(c,d,t),t),t)
    return [curve(j/n) for j in range(n+1)]


def link(*pieces):
    result=pieces[0].copy()
    for piece in pieces[1:]:
        assert length(sub(result[-1],piece[0])) < .0001
        result.extend(piece[1:])
    return result


class Belt:
    def __init__(self,points):
        self.p=points
        self.n=[norm(cross(Y,sub(points[min(i+1,len(points)-1)],points[max(i-1,0)])))
                for i in range(len(points))]
        self.u=[0.]
        for a,b in zip(points,points[1:]):
            self.u.append(self.u[-1]+length(sub(b,a)))

    def at(self,i,y,d=0.):
        return add(madd(self.p[i],self.n[i],d),(0,y,0))

    def rod(self,y,d,r,c=GOLD,mat=ALLOY,sides=7):
        tube([self.at(i,y,d) for i in range(len(self.p))],r,c,mat,sides)

    def profile(self,lo,hi,c,mat=ENAMEL,rows=1):
        # Give the light bake actual points under the lips and at the foot.
        v=meshes[mat]
        last=[]
        dy,dd=hi[0]-lo[0],hi[1]-lo[1]
        for k in range(rows+1):
            y,d=lo[0]+dy*k/rows,lo[1]+dd*k/rows
            row=[]
            for i,(n,u) in enumerate(zip(self.n,self.u)):
                normal=norm(madd(scale(n,dy),Y,-dd))
                row.append(v.vertex(self.at(i,y,d),normal,c,u*.47,y*1.52+d))
            if last:v.connect(last,row)
            last=row

    def rubrail(self,y,h,d,c=WALNUT,mat=WOOD,recess=.063):
        a,b=y-h*.5,y+h*.5
        r=min(.012,h*.34)
        section=[(a,-recess),(a,d-r),(a+.22*r,d-.34*r),(a+r,d),
                 (b-r,d),(b-.22*r,d-.34*r),(b,d-r),(b,-recess)]
        for lo,hi in zip(section,section[1:]):
            self.profile(lo,hi,c,mat)

    def lining(self,d=-.015,c=BAIZE,low=.05,high=2.165):
        self.profile((low,d),(high,d),c,ENAMEL,20)

    def toe(self):
        self.lining(-.033,SEAL,.001,.124)
        self.rubrail(.091,.101,.001,NAVY,ENAMEL)
        self.rod(.045,.003,.006)
        self.rod(.129,.002,.005,COPPER)

    def ceiling(self):
        # Scribe the upper edge to the varying height of the pressure dome.
        # The lower lip rolls back to meet both shallow and deep cupboards.
        self.profile((2.135,-.31),(2.135,.006),NAVY,ENAMEL,4)
        self.rubrail(2.179,.081,.029,WALNUT,WOOD,.22)
        self.rod(2.155,.029,.0055)
        v=meshes[ENAMEL]
        last=[]
        for k in range(8):
            row=[]
            for i,(n,u) in enumerate(zip(self.n,self.u)):
                t=k/7
                # Roll the tall dressing hood back into the roof, with a
                # much smaller return where the wall already meets a rib.
                h=2.968-.68*((self.p[i][0]/5.71)**2+((self.p[i][2]-.6)/5.86)**2)
                d=-.023-(.058+.249*smooth(2.426,2.694,h))*t*t
                x,_,z=self.at(i,0,d)
                high=3.016-.68*((x/5.71)**2+((z-.6)/5.86)**2)
                y=2.21+t*(high-2.21)
                normal=norm(madd(n,Y,-t*.81))
                row.append(v.vertex((x,y,z),normal,shade(BAIZE,.76+.24*sin(t*pi)),u,y))
            if last:v.connect(last,row)
            last=row
        self.rod(2.247,-.024,.011,NAVY,ENAMEL)
        self.rod(2.235,-.023,.004,COPPER)

    def ribs(self,samples,low=.153,high=2.12,c=WOODGRAIN):
        for j in samples:
            a=self.at(j,low,-.004)
            b=self.at(j,high,-.004)
            cyl(a,b,.016,c,WOOD,8)

    def seam(self,j,lo=.042,hi=2.181):
        with place(self.p[j],(cross(Y,self.n[j]),Y,self.n[j])):
            face((0,(hi+lo)*.5,0),(.069,hi-lo,.061),NAVY,ENAMEL,.026,.009)
            cyl((0,lo+.037,.032),(0,hi-.037,.032),.0065,EDGE,ALLOY,8)
            for y in [lo+.068,(hi+lo)*.52,hi-.068]:
                stud(0,y,.037,.011,NICKEL)


# Contiguous path. The shoulders of the plant niche reach behind its
# 64 cm movable jardiniere. The dressing booth and curtain rotate inside
# a separate unbroken drum, clear of the projecting dye reader.
PORT=(-3.4871,3.8213)
LEFT=(-1.837,5.136)
RIGHT=(1.837,5.136)
CHART_L=(-3.335,4.865)
CHART_R=(-2.261,5.099)
PLANTER=link(fillet(PORT,(-3.57,4.119),(-3.789,4.767),CHART_L),
             line(CHART_L,CHART_R,18),
             fillet(CHART_R,(-2.098,5.134),(-1.967,5.136),LEFT,8))
BERTH=line(LEFT,RIGHT,40)
DRUM=[(2.45+.74*cos(a),0,3.95-.74*sin(a))
      for a in (pi+.53-(pi+.53-.558)*i/38 for i in range(39))]
DOOR=fillet(RIGHT,(2.317,5.136),(2.146,4.728),(DRUM[0][0],DRUM[0][2]),23)
TANK_L=(4.017,2.915)
TANK_R=(4.727,.237)
ANGLE_L=(3.304,3.554)
ANGLE_R=(3.93,3.062)
ELBOW=link(fillet((DRUM[-1][0],DRUM[-1][2]),(3.164,3.611),(3.24,3.604),ANGLE_L,7),
           line(ANGLE_L,ANGLE_R,14),
           fillet(ANGLE_R,(3.97,3.03),(4.,2.978),TANK_L,6))
TANK=line(TANK_L,TANK_R,32)
BOOK_L=(4.845,-.062)
BOOK_R=(5.417,-.772)
BOOTH=(5.513,-.93)
SHELF=link(fillet(TANK_R,(4.761,.114),(4.787,.01),BOOK_L,8),
           line(BOOK_L,BOOK_R,16),fillet(BOOK_R,(5.469,-.839),(5.535,-.878),BOOTH,7))
PORT_RUN=link(line((-5.4214,-.9358),(-4.8032,.0180),17),
              line((-4.8032,.0180),(-4.3654,2.5809),30),
              line((-4.3654,2.5809),PORT,19))


def field(a,b):
    p,q=point(a),point(b)
    x=norm(sub(p,q))
    return place(mix(p,q,.5),(x,Y,cross(x,Y)))


def chart():
    """The ship's route inlay lives in the angled panel above the planter."""
    trim=Belt(PLANTER)
    trim.lining()
    trim.toe()
    trim.seam(1)
    trim.seam(-2)
    trim.ribs(range(3,15))
    trim.ribs(range(35,40))
    trim.rubrail(1.039,.061,.066)
    trim.rod(1.033,.064,.006)
    with field(CHART_L,CHART_R):
        face((0,1.565,.002),(1.092,.973,.063),WALNUT,WOOD,.115,.01,7)
        with place((0,1.565,0)):
            facing(1.045,.926,.101,.039,CLOTH)
            bead((0,0,.043),1.015,.895,.082,.006,EDGE)
            face((0,0,.047),(.911,.593,.025),NAVY,ENAMEL,.056,.006,6)
            bead((0,0,.062),.893,.571,.054,.007,EDGE)
            for x in (-.458,.458):
                for y in [-.36,.36]:stud(x,y,.044,.012,EDGE)
        # A clear rail against a rolling sea, with two turned brass finials.
        for side in (-1,1):
            x=side*.455
            cyl((x,1.055,.039),(x,1.055,.133),.011,EDGE,ALLOY,9)
            ell((x,1.055,.133),(.021,.021,.021),GOLD,ALLOY,10,7)
        cyl((-.457,1.055,.132),(.457,1.055,.132),.009,EDGE,ALLOY,9)
        face((0,.584,.001),(1.031,.804,.038),PETROL,ENAMEL,.117,.01)
        bead((0,.584,.022),.973,.753,.105,.005,EDGE)
        grille((.235,.327,.024),.367,.111,4)
        for x in (-.27,.27):stud(x,.926,.021,.019,EDGE)
        rounded((0,2.105,.023),(.683,.055,.23),BURL,WOOD,.06,.009)
        rounded((0,2.076,.069),(.543,.011,.097),WARM,LIGHT,.03,.004)


def bunk():
    strip=Belt(BERTH)
    strip.lining(-.018,NAVY,2.022,2.181)
    strip.rubrail(2.087,.126,.008,PETROL,ENAMEL)
    strip.rod(2.039,.008,.004,COPPER)
    with field(LEFT,RIGHT):
        face((0,2.127,.033),(.371,.149,.048),DEEP,ENAMEL,.067,.011,7)
        bead((0,2.127,.058),.345,.131,.057,.005,EDGE)
        badge((0,2.127,.063),.131,.105,GOLD)
        for s in [-1,1]:
            stud(s*.124,2.127,.062,.009,EDGE)
            for i in range(3):
                x=s*(.231+i*.041)
                cyl((x,2.127,.038),(x,2.127,.044),.009-i*.0014,GOLD,ALLOY,10)
    wrap=Belt(DOOR)
    wrap.lining(-.024,PETROL)
    wrap.toe()
    wrap.seam(3)
    wrap.ribs(range(5,21),.145,2.119,'633f32')
    wrap.seam(-3)
    for y in (.381,1.805):
        wrap.rubrail(y,.039,.019)
        wrap.rod(y,.018,.005)
    # Return both jambs to the back of the drum. The moving screen is
    # inside radius .682, the outer tieback stays on the cabin side.
    border=[(2.45+.706*cos(a),0,3.95-.706*sin(a))
            for a in (.359-(pi-.172)*i/48 for i in range(49))]
    skirt=Belt(border)
    skirt.lining(0.,NAVY,.005,1.869)
    for y in (.045,1.773):skirt.rod(y,-.004,.008)
    for i in (0,48):
        x,_,z=skirt.p[i]
        cyl((x,.04,z),(x,1.789,z),.021,WALNUT,WOOD,10)
    # Above the real curtain, a shallow intake in the stepped bridge.
    drum=Belt(DRUM)
    drum.profile((1.839,-.194),(1.84,-.016),NAVY)
    drum.lining(-.016,NAVY,1.838,2.178)
    drum.rubrail(1.926,.032,-.002,PETROL,ENAMEL)
    drum.rod(1.937,.001,.0045)
    # The last band turns away from the forward edge. A broad
    # diffuser hood softens the height change above the doors.
    for rad,y,proj,c,mat in [(.025,2.224,-.014,NAVY,ENAMEL),(.004,2.243,-.011,EDGE,ALLOY)]:
        drum.rod(y,proj,rad,c,mat)
    for i in (2,12,26,36):drum.seam(i,1.943,2.159)
    for y in (1.985,2.012,2.039,2.066,2.093):
        Belt(DRUM[13:26]).rod(y,-.007,.005,'778d8c')
    for s in [-1,1]:
        for j in range(3):
            i=19+s*(9+j)
            p=drum.at(i,2.047,-.016)
            cyl(p,madd(p,drum.n[i],.012),.011,EDGE,ALLOY,9)


def filter_return():
    """The tank floats over one curved credenza with its service return."""
    wrap=Belt(ELBOW)
    wrap.lining()
    wrap.toe()
    wrap.seam(1)
    wrap.seam(-1)
    wrap.rubrail(.641,.074,.021,OAK)
    wrap.rod(.639,.022,.007)
    wrap.rubrail(1.831,.054,.024)
    wrap.ribs(range(3,7))
    wrap.ribs(range(22,26))
    with field(ANGLE_L,ANGLE_R):
        face((0,.359,.004),(.758,.453,.044),'26595a',ENAMEL,.095,.011)
        bead((0,.359,.026),.708,.404,.081,.005,'418181',ENAMEL)
        grille((0,.276,.023),.532,.096,3)
        for x in [-.253,.253]:stud(x,.499,.027,.013,EDGE)
        # Slim service access. The continuous edge steers the gaze from
        # the curtain to the tank; break the upright with just one lamp.
        face((0,1.235,-.008),(.743,1.13,.065),WALNUT,WOOD,.134,.009,6)
        with place((0,1.235,0)):
            facing(.692,1.071,.124,.027,'254c4e')
            bead((0,0,.029),.684,1.057,.118,.005,EDGE)
            for i in range(-4,5):
                x=i*.062
                face((x,-.043,.033),(.047,.836,.016),BAIZE,ENAMEL,.023,.006)
            lamp((0,.169,.04),.187,.301)
            for x in [-.289,.289]:
                for y in (-.427,.427):stud(x,y,.029,.012)
            # A low keeper for a hand towel.
            for x in (-.214,.214):
                cyl((x,-.298,.033),(x,-.298,.135),.014,EDGE,ALLOY,10)
                ell((x,-.298,.135),(.021,.021,.021),GOLD,ALLOY,11,7)
            cyl((-.218,-.298,.135),(.218,-.298,.135),.011,EDGE,ALLOY,9)
        face((0,1.994,.002),(.721,.253,.048),NAVY,ENAMEL,.073)
        with place((0,1.991,0)):
            facing(.689,.221,.062,.029,'d6c7aa',m=6,n=14)
        with place((0,1.938,.029),pitch(pi/2)):
            turn(O,[(0,.026),(.014,.027),(.019,.017),(.03,.022),(.034,.017)],NICKEL,ALLOY,12)


def folio(x,y,h,w,c):
    with place((x,y+h*.5,-.068+rr(-.019,.019))):
        box((0,0,-.019),(w*.9,h-.012,.145),'d8bb90',PLAIN,.003)
        for s in (-1,1):
            box((s*w*.46,0,0),(w*.107,h,.191),c,CANVAS,.003)
        with place((0,0,.092)):
            turn(O,[(-h*.5,w*.48),(h*.5,w*.48)],c,FLOOR,12,True,(1.,.63))
            for j in (-.36,.155,.329,.381):
                turn(O,[(h*j,w*.49),(h*j+.004,w*.49)],GOLD,ALLOY,10,True,(1.,.63))
            face((0,h*.243,w*.322),(w*.59,.027,.003),GOLD,ALLOY,.005,.001,2)


def camera():
    """Folding view camera with a pleated bellows and a carried strap."""
    rounded((0,.027,0),(.365,.048,.215),BURL,WOOD,.027,.008)
    for x in (-.133,.133):
        box((x,.051,0),(.041,.01,.191),EDGE,ALLOY,.005)
    face((0,.148,-.086),(.301,.204,.063),WALNUT,WOOD,.028,.008)
    bead((0,.148,-.054),.279,.184,.022,.004,EDGE)
    for j in range(6):
        f=1-j*.054
        face((0,.138,-.051+j*.023),(.249*f,.181*f,.031),'3e2520',FLOOR,.023,.011)
    face((0,.138,.08),(.182,.167,.024),OAK,WOOD,.021,.006)
    for x in (-.073,.073):
        for y in [.072,.204]:stud(x,y,.093,.006,EDGE)
        beam((x,.126,.073),(x*1.82,.055,-.054),.008,.011,EDGE,ALLOY,0)
    with place((0,.138,.092),pitch(pi/2)):
        turn(O,[(0,.054),(.009,.064),(.016,.064),(.024,.055),(.062,.048),
                (.066,.057),(.087,.057)],EDGE,ALLOY,25)
        turn(O,[(.082,.051),(.092,.05)],INK,ENAMEL,24)
        ell((0,.087,0),(.039,.014,.039),'265367',ALLOY,20,9)
        ell((.014,.1,.012),(.009,.002,.006),'7acdda',POT,9,5)
        hoop((0,.054,0),.053,.006,SEAL,N=20)
    for side in [-1,1]:
        cyl((side*.105,.248,-.086),(side*.105,.268,-.086),.014,EDGE,ALLOY,9)
    tube([(-.105,.261,-.086),(-.09,.291,-.086),(.079,.291,-.086),
          (.105,.261,-.086)],.009,TAN,FLOOR,7)


def library():
    """Recess the reading corner into the bay between the tank and settee."""
    back=Belt(SHELF)
    back.toe()
    back.lining(-.232,DEEP)
    back.seam(1)
    back.seam(-2)
    for run in (Belt(SHELF[:9]),Belt(SHELF[24:])):
        run.lining(-.016,NAVY)
        run.ribs(range(2,7),.141,2.111,WALNUT)
    for y,h,c in [(.641,.074,OAK),(1.831,.054,WALNUT),(.898,.054,WALNUT)]:
        back.rubrail(y,h,.036,c,WOOD,.27)
        back.rod(y,.038,.006)
    with field(BOOK_L,BOOK_R):
        face((0,.344,-.072),(.92,.576,.173),WALNUT,WOOD,.061)
        face((0,.361,.017),(.883,.541,.042),'26595a',ENAMEL,.054)
        bead((0,.36,.037),.837,.489,.044,.005,'3d7773',ENAMEL)
        for x in [-.349,.349]:stud(x,.192,.041,.012,EDGE)
        with place((0,.521,.039),pitch(pi/2)):
            turn(O,[(0,.036),(.014,.038),(.02,.022),(.029,.027),(.047,.021)],NICKEL,ALLOY,16)
        for s in [-1,1]:
            face((s*.443,1.371,-.124),(.063,1.539,.363),WALNUT,WOOD,.027,.009)
            cyl((s*.443,.669,.06),(s*.443,2.122,.06),.006,EDGE,ALLOY,7)
        for y,h in [(.763,.221),(1.973,.269)]:
            face((0,y,-.038),(.827,h,.121),'846047',WOOD,.041,.009)
            face((0,y,.022),(.794,h-.016,.045),PETROL,ENAMEL,.036,.007)
            bead((0,y,.043),.756,h-.044,.029,.004,EDGE)
            face((0,y,.051),(.183,.043,.015),NAVY,ENAMEL,.019,.004)
            cyl((-.062,y,.071),(.062,y,.071),.008,EDGE,ALLOY,8)
            for s in (-1,1):stud(s*.062,y,.06,.014,EDGE)
        rounded((0,1.354,-.101),(.851,.047,.282),OAK,WOOD,.026,.008)
        cyl((-.39,1.352,.037),(.39,1.352,.037),.005,EDGE,ALLOY,6)
        for y in [.926,1.377]:
            for x in (-.394,.394):
                cyl((x,y,.041),(x,y+.094,.041),.0085,EDGE,N=8)
                ell((x,y+.094,.041),(.012,.012,.012),GOLD,ALLOY,9,6)
            cyl((-.394,y+.094,.041),(.394,y+.094,.041),.006,EDGE,ALLOY,8)
        for y,num,first in [(.925,10,-.392),(1.378,4,.129)]:
            for i in range(num):
                c=choose([PETROL,'913b30','a77035','723e36','6b7152','364268'])
                folio(first+i*.066+.029,y,rr(.216,.359),rr(.048,.065),c)
        with place((-.155,1.378,-.082),yaw(.198)):camera()
        for y in (1.324,1.799):
            rounded((0,y,-.017),(.584,.018,.065),WARM,LIT,.022,.004)


def valance():
    Belt(link(PORT_RUN,PLANTER,BERTH,DOOR,DRUM,ELBOW,TANK,SHELF)).ceiling()
