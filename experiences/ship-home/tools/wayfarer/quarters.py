# SPDX-License-Identifier: GPL-3.0-or-later
"""The movable set. Dimensions match the footprint and seat contracts in
ShipInterior. Legs and fittings are modelled from below for wall mounting."""
from joinery import *

RUSSET, PAPRIKA, MELON = '873d2e', 'b95033', 'cf704b'
SEPIA, LINEN, TEA = '462820', 'ebd4a8', '61442a'
MOSS, FERN, SUN = '305434', '68843d', 'acac49'


def armchair():
    for s in (-1,1):
        for a in (-1,1):
            p=(s*.329,.178,.014+a*.294)
            q=(s*.371,.014,.012+a*.339)
            beam(p,q,.062,.062,BURL,WOOD)
            cyl(q,add(q,(0,.03,0)),.036,EDGE)
            cyl(q,add(q,(0,-.012,0)),.036,INK,PLAIN)
    rounded((0,.189,.012),(.904,.096,.848),WOODGRAIN,WOOD,.162,.027,7)
    cord((0,.169,.012),.899,.838,.165,.006,EDGE)
    rounded((0,.254,.016),(.901,.121,.849),RUSSET,CANVAS,.145,.039,8)
    with place((0,.614,.321),pitch(.159)):
        pad(O,(.878,.775,.227),PAPRIKA,CANVAS,.27)
        for z in [-.063,.063]:
            bead((0,0,z),.846,.724,.184,.006,CANE,CANVAS,9)
        # An inset pillow with a deep rolled edge and hand-tufted buttons.
        with place((0,.041,-.107),pitch(pi)):
            pad(O,(.723,.606,.176),MELON,CANVAS,.42)
            for x in (-.199,0,.199):
                for y in [-.101,.121]:
                    ell((x,y,.085),(.022,.021,.005),RUSSET,CANVAS,10,5)
                    ell((x,y,.09),(.014,.014,.005),PAPRIKA,CANVAS,10,5)
            bead((0,0,.061),.685,.581,.128,.0047,RUSSET,CANVAS,8)
    pad((0,.343,-.099),(.72,.126,.674),'c5603e',CANVAS,.43)
    cord((0,.337,-.099),.687,.658,.119,.005,LINEN,CANVAS,8)
    for s in [-1,1]:
        with place((s*.393,.402,.006),roll(-s*.062)):
            pad(O,(.162,.353,.851),PAPRIKA,CANVAS,.52,12,12)
            with place((0,0,-.403)):
                bead(O,.144,.289,.069,.005,RUSSET,CANVAS)
                stitch((0,0,-.009),.117,.267,.054,LINEN,.0015,.022)
            tube([(0,.154,-.365),(0,.174,-.267),(0,.176,.312)],.004,'e6a873',CANVAS)
    # Plaid thrown over the inboard shoulder, finished with individual knots.
    # The sides return onto the arm of the chair. The seat marker stays clear.
    fabric=meshes[CANVAS]
    path=[(.265,.807,.412),(.257,.921,.409),(.249,.981,.379),
          (.247,1.009,.321),(.248,1.006,.281),(.25,.973,.233),(.251,.94,.172),
          (.254,.885,.141),(.257,.83,.116),(.269,.763,.103),(.28,.667,.097),
          (.294,.616,.065),(.335,.599,.026),(.388,.594,.002),(.433,.581,-.018),
          (.473,.55,-.034),(.498,.502,-.04),(.502,.417,-.044),(.502,.27,-.048)]
    def along(t,j):
        b=min(int(t),len(path)-2)
        x,y,z=mix(path[b],path[b+1],t-b)
        fold=.006*sin(24*j+t*.18)+.004*cos(43*j+t*.3)
        u=smooth(9.,16.,t)
        v=.22*(j-.5)
        return (x+v*(1-u)+fold*u,y+fold+v*max(0.,.18-u*.34),z+v*u+fold*(1.-u))
    def plaid(t):
        d=min(t%1,1-t%1)
        if d<.058:return LINEN
        if .18<d<.24:return 'd29958'
        if d<.354:return '326561'
        return DEEP
    for j in range(25):
        last=[]
        inside=[]
        for k in range(114):
            t=k/113.*(len(path)-1)
            line=[]
            back=[]
            for i in (j,j+1):
                u=i/25.
                pt=along(t,u)
                n=norm(cross(sub(along(t,u+.01),pt),sub(along(min(18,t+.01),u),along(max(0,t-.01),u))))
                c=mix(rgb(plaid((j+.5)/11)),rgb(plaid(k/13)),.57)
                line.append(fabric.vertex(pt,n,c,u*.22,t*.067))
                back.append(fabric.vertex(pt,scale(n,-1),c,u*.22,t*.067))
            if last:
                fabric.connect(last,line)
                fabric.connect(inside,back)
            last=line
            inside=back
        p=along(18,j/25)
        tube([p,add(p,(0,-.011,0)),add(p,(-.012,rr(-.065,-.037),.005))],.0025,LINEN,CORD,4)


def mug():
    with place((0,.005,0)):
        turn(O,[(0,.082),(.002,.098),(.009,.107),(.015,.104)],IVORY,POT,26)
        hoop((0,.012,0),.104,.002,TEAL,N=32)
        turn(O,[(.013,.046),(.019,.046),(.025,.056),(.041,.063),(.136,.065),
                (.142,.065),(.142,.059),(.135,.059),(.082,.058)],TEAL,POT,30)
        hoop((0,.141,0),.063,.003,EDGE,N=32)
        turn(O,[(.128,.059),(.13,.059)],'331911',POT,28)
        for y in [.046,.052]:hoop((0,y,0),.062,.0017,EDGE,N=32)
        tube([(.058+.048*cos(t),.083+.041*sin(t),0)
              for t in ((j/14-.5)*pi for j in range(15))],.008,TEAL,POT,8)
        badge((0,.09,.065),.051,.066)


def pages():
    # Rounded signatures fan over the stitched back. A pair of hand-drawn
    # trajectories, crop marks and a ribbon keep the book legible at a distance.
    for s in [-1,1]:
        with place((s*.125,.021,0),roll(.079*s)):
            rounded(O,(.254,.012,.317),BURL,WOOD,.021,.004)
            for i in range(4):
                rounded((0,.009+.005*i,-.002*i),(.242,.006,.306-.002*i),LINEN if i%2 else CANE,PLAIN,.015,.002)
        m=meshes[PLAIN]
        last=[]
        def pt(u,v):
            return (s*(.006+.233*u),.051+.011*u+.017*sin(pi*u)+.0016*cos(v*7.),.144*v)
        for j in range(23):
            u=j/22
            line=[]
            for k in range(9):
                v=k/4.-1
                line.append(m.vertex(pt(u,v),norm((-s*(.08+.24*cos(pi*u)),1,0)),IVORY,u*.233,v*.144))
            if last:m.connect(last,line)
            last=line
        for i in range(14):
            v=(i-6)*.128
            if s>0 and 2<=i<10:continue
            if i==6:continue
            w=rr(.512,.87)
            line=[add(pt(.12+(w-.12)*j/12.,v),(0,.0016,0)) for j in range(13)]
            tube(line,.0011 if i else .003,TEAL if i>0 else BURL,PLAIN,4)
        if s>0:
            for j in range(3):
                radius=.165+.127*j
                tube([add(pt(.494+radius*cos(a),-.073+.86*radius*sin(a)),(0,.001,0))
                      for a in [tau*k/38 for k in range(39)]],.0016,RUSSET if j==1 else PETROL,PLAIN,4)
                p=pt(.494+radius*cos(2.1*j),-.073+.86*radius*sin(2.1*j))
                ell(add(p,(0,.002,0)),(.01,.002,.01),EDGE,PLAIN,8,4)
    box((0,.051,.046),(.016,.004,.227),'a44a32',CANVAS,.002)
    # Keeper and pencil attached to the cover.
    cyl((.274,.014,-.093),(.274,.014,.175),.009,'c68831',WOOD,8)
    cyl((.274,.014,.161),(.274,.014,.176),.01,NICKEL,ALLOY,8)


def table():
    turn(O,[(.004,.294),(.021,.303),(.037,.288),(.046,.213),(.066,.178),(.07,.141)],DEEP,ENAMEL,36)
    hoop((0,.034,0),.287,.005,EDGE,N=42)
    turn(O,[(.067,.156),(.097,.112),(.13,.076),(.161,.06),(.352,.06),(.397,.074),
            (.422,.142),(.441,.231),(.451,.277)],EDGE,ALLOY,34)
    for y in [.122,.371]:hoop((0,y,0),.076,.006,BURL,WOOD,32)
    turn(O,[(.431,.566),(.444,.665),(.462,.704),(.469,.711),(.48,.713)],PETROL,ENAMEL,62,True,(1.,.628))
    turn(O,[(.469,.735),(.473,.759),(.487,.776),(.519,.779),(.533,.774),(.537,.758)],'92553a',WOOD,76,True,(1.,.591))
    tube([(.778*cos(j*tau/76),.507,.461*sin(j*tau/76)) for j in range(77)],.005,EDGE,ALLOY,6)
    tube([(.729*cos(j*tau/76),.537,.431*sin(j*tau/76)) for j in range(77)],.004,'dcad73',WOOD,6)
    with place((-.109,.536,.025),yaw(.23)):pages()
    with place((.347,.534,-.033),yaw(.67)):mug()


def lamp():
    turn(O,[(0,.214),(.012,.219),(.039,.193),(.047,.148),(.069,.094),(.074,.071)],PETROL,ENAMEL,36)
    hoop((0,.036,0),.195,.006,EDGE,N=43)
    turn(O,[(.067,.06),(.1,.054),(.138,.022),(1.3,.022),(1.33,.032)],NICKEL,ALLOY,16)
    for y in [.093,.236,1.121,1.289]:
        turn((0,y,0),[(0,.029),(.029,.029),(.035,.026)],COPPER,ALLOY,16)
        hoop((0,y+.029,0),.028,.002,EDGE,N=20)
    with place((0,1.353,0),yaw(pi/2)):
        with place(O,pitch(pi/2)):
            turn(O,[(-.031,.041),(-.02,.047),(.021,.047),(.033,.039)],TEAL,ENAMEL,24)
        for s in [-1,1]:cyl((0,0,s*.028),(0,0,s*.041),.028,EDGE,N=18)
    tube([(0,1.34,.018),(0,1.411,.078),(0,1.57,.129),(0,1.695,.121),
          (0,1.751,.082),(0,1.769,.041),(0,1.748,.007),(0,1.673,-.024)],.019,EDGE,ALLOY,10)
    with place((0,1.564,-.091),pitch(.57)):
        turn(O,[(-.04,.201),(-.029,.205),(.017,.194),(.059,.167),(.091,.121),
                (.116,.073),(.13,.046),(.162,.038)],'357269',ENAMEL,38)
        for y,r in [(-.033,.207),(.12,.064),(.151,.041)]:hoop((0,y,0),r,.006,EDGE,N=38)
        turn(O,[(-.046,.187),(-.04,.191)],MILK,LIGHT,38)
        hoop((0,-.045,0),.184,.005,IVORY,POT,38)
        for j in range(14):
            with place(O,yaw(tau*j/14)):
                with place((0,.092,.119),pitch(.665)):
                    box(O,(.012,.027,.006),INK,ENAMEL,.002)
        cyl((0,-.036,0),(0,-.045,0),.026,IVORY,POT,20)
        cyl((.119,-.038,.077),(.119,-.285,.077),.002,EDGE,N=5)
        ell((.119,-.284,.077),(.014,.022,.014),BURL,WOOD,9,6)


def books():
    for i,c in enumerate([PETROL,RUSSET,'a8935e','325e64']):
        with place((0,.039+i*.074,0),yaw([-.022,.054,.089,-.024][i])):
            w=.455-.014*i
            for y in [-.032,.032]:rounded((0,y,0),(w,.009,.331),c,CANVAS,.012,.003)
            box((0,0,-.006),(w-.016,.056,.297),LINEN,PLAIN,.003)
            cyl((-w*.5,0,.146),(w*.5,0,.146),.036,c,CANVAS,16)
            for s in (-1,1):
                for x in [.063,.08,.414]:
                    a=s*w*x
                    cyl((a,0,.146),(a+.005,0,.146),.0366,EDGE,ALLOY,12)
            box((0,0,.181),(.047,.016,.003),EDGE,ALLOY,.002)


def stool():
    for i in range(3):
        with place(O,yaw(tau*i/3)):
            beam((0,.015,.194),(0,.331,.141),.049,.054,WOODGRAIN,WOOD,.01)
            cyl((0,.012,.194),(0,.047,.188),.035,EDGE)
    hoop((0,.128,0),.167,.012,COPPER,N=28)
    turn(O,[(.285,.159),(.307,.209),(.326,.226)],BURL,WOOD,36)
    turn(O,[(.323,.213),(.335,.234),(.38,.237),(.395,.214),(.406,.176),(.41,.052)],SEA,CANVAS,36)
    hoop((0,.383,0),.227,.004,CANE,CANVAS,40)


def rug():
    turn(O,[(.001,1.37),(.012,1.39),(.023,1.374)],'b39667',CANVAS,92,True,(1.,.702))
    for j in range(9):
        r=1.382-j*.022
        c=[SEPIA,CANE,TEAL,TEAL,LINEN,BURL,PETROL,CANE,RUSSET][j]
        tube([(r*cos(t),.022,.702*r*sin(t)) for t in (tau*k/100 for k in range(101))],
             .012,c,CANVAS,6)
    for i in range(52):
        a=i*tau/52
        for j in (-1,1):
            b=a+j*.051
            p=(1.12*cos(a),.023,.783*sin(a))
            q=(1.202*cos(b),.023,.842*sin(b))
            cyl(p,q,.005,'8e573e',CANVAS,4)
    for j in [1.089,1.068]:
        tube([(j*cos(t),.023,.702*j*sin(t)) for t in (tau*k/100 for k in range(101))],
             .006,'9a694b',CANVAS,5)


def plant():
    # Pinstripe aspidistra in a weighted enamel jardinere with a watering
    # lip. Leaf veins follow the bend. Each blade rolls around its own midrib.
    turn(O,[(.004,.26),(.018,.272),(.032,.272),(.037,.267)],INK,ENAMEL,36)
    turn(O,[(.025,.229),(.042,.253),(.101,.266),(.36,.303),(.4,.305),
            (.419,.316),(.436,.319),(.447,.301),(.443,.279),(.385,.265)],CHALK,POT,40)
    for y,r,t,c in [(.054,.259,.006,TEAL),(.07,.262,.003,EDGE),(.384,.306,.006,EDGE),
                    (.398,.307,.007,TEAL),(.435,.315,.005,EDGE)]:
        hoop((0,y,0),r,t,c,ALLOY,42)
    turn(O,[(.387,.27),(.403,.264),(.419,.19)],'433129',PLAIN,36)
    for i in range(26):
        a=rr(0,tau)
        r=rr(.14,.252)
        ell((r*sin(a),.416,r*cos(a)),(.021,.013,.027),choose([BURL,'826048','a78d72']),PLAIN,8,4)
    leaf=meshes[LEAF]
    for j in range(31):
        outer=j/30
        theta=j*2.39996+rr(-.17,.17)
        with place(O,yaw(theta)):
            span=rr(.35,.51)+.34*(1.-outer)
            bow=.075+.29*outer+rr(-.035,.035)
            drop=.03+.32*outer**1.6
            twist=rr(-1.23,1.23)
            reach=rr(.052,.107)
            stem=rr(.04,.146)
            origin=(0,.406,.026+.063*outer)
            upper=add(origin,(0,stem,.026))
            cyl(origin,upper,.006,FERN,LEAF,6)
            colour=choose(['608334','698338','39704b','426c28','4e7e38'])
            def edge(t,q):
                angle=twist*(.3+t*.84)
                radius=reach*max(.004,sin(pi*(t**.893)))**.73
                y=upper[1]+span*t-drop*t*t-.082*t**4
                z=upper[2]+bow*t**1.28+.034*sin(pi*t)
                x=.054*sin(t*pi)*twist
                flex=.026*abs(q)**1.9*sin(pi*t)+.004*sin(17*t+.3*j)*q*q
                return (x+radius*q*cos(angle),y+radius*q*sin(angle)*t+flex,
                        z+radius*q*sin(angle)*(1.-t)-flex*.64)
            prev=[]
            underside=[]
            midrib=[]
            for i in range(14):
                t=i/13
                midrib.append(edge(t,0))
                row=[]
                back=[]
                for k in range(9):
                    q=(k-4)/4
                    a=sub(edge(min(1.,t+.02),q),edge(max(t-.02,0.),q))
                    b=sub(edge(t,q+.01),edge(t,q-.01))
                    n=norm(cross(b,a))
                    c=mix(rgb(colour),rgb(SUN),.57 if k in [1,7] else .27 if k==4 else .022)
                    dye=shade(c,.76+t*.42+.044*cos(i*2))
                    pt=edge(t,q)
                    row.append(leaf.vertex(pt,n,dye,t*span,q*reach))
                    back.append(leaf.vertex(pt,scale(n,-1),dye,t*span,q*reach))
                if prev:
                    leaf.connect(prev,row)
                    leaf.connect(underside,back)
                prev=row
                underside=back
                if i>1 and i%2==0:
                    for sign in (-1,1):
                        vs=[edge(t-.081+.08*k/4.,sign*.84*k/4.) for k in range(5)]
                        tube(vs,.00094,'94a453',LEAF,4)
            tube(midrib,.0026,'849747',LEAF,5)


def hatch():
    # Flush deck access with a fold-flat catch and countersunk screws.
    rounded((0,.006,0),(1.084,.014,.744),SEAL,PLAIN,.074,.004)
    rounded((0,.012,0),(1.069,.011,.727),BURL,WOOD,.068,.004)
    cord((0,.016,0),1.057,.713,.062,.004,EDGE)
    for i in range(5):
        rounded(((i-2)*.203,.018,0),(.201,.007,.677),
                ['68402f','714931','7f4a34','714934','694231'][i],WOOD,.021,.002)
    for x in (-.453,.453):
        for z in (-.289,.289):
            with place((x,.021,z),pitch(-pi/2)):stud(0,0,0,.019,NICKEL)
    turn(O,[(.021,.112),(.024,.108),(.026,.096)],DEEP,ENAMEL,30)
    hoop((0,.026,0),.104,.004,EDGE,N=30)
    hoop((0,.03,0),.066,.007,NICKEL,N=30)
    box((0,.031,-.053),(.076,.015,.032),EDGE,ALLOY,.005)
