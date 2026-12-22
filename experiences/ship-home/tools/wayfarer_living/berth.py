# SPDX-License-Identifier: GPL-3.0-or-later
"""Aft sleeping recess. The room opens toward +Z and the pillow sits at +X."""
from sewing import *
from saloon import print_card

BAIZE, FOREST = "1c4346", "3a583d"
SHEET, DUVET = "dfcbad", "f8e6c8"


def drawers():
    # The recessed toe moulding meets the deck below the drawer fronts.
    rounded((0,.036,.032),(3.733,.106,1.068),NAVY,ENAMEL,.079,.016)
    rounded((0,.183,.002),(3.74,.324,1.032),WALNUT,WOOD,.087,.024)
    facing((0,.202,.517),(3.617,.316,.053),NAVY,ENAMEL,.054,.009)
    for i in (-1,0,1):
        x=i*1.19
        drawer((x,.20,.546),(1.169,.279,.048),"285254",ENAMEL,.036,.012)
        frame((x,.20,.565),(1.115,.22),.027,.004,"426565",ENAMEL,3)
        with place((x,.233,.563),pitch(pi/2)):
            turn(O,[(0,.051),(.014,.051),(.018,.044),(.019,.027),
                    (.03,.021),(.036,.032),(.052,.035),(.059,.021)],NICKEL,ALLOY,16)
            hoop((0,.017,0),.041,.004,GOLD,ALLOY,16,6)
    facing((0,.384,.519),(3.622,.087,.094),WALNUT,WOOD,.037,.013)
    for y in (.041,.362):
        cyl((-1.741,y,.565),(1.741,y,.565),.0065,GOLD,ALLOY,6)


def acoustic_bay():
    # A dark cabin liner is tensioned into channels over the rear bulkhead.
    box((0,1.058,-.529),(3.742,2.091,.135),NAVY,ENAMEL,.022)
    box((0,.345,0),(3.71,.08,.998),OAK,WOOD,.013)
    rounded((0,1.981,.003),(3.731,.266,1.041),WALNUT,WOOD,.059,.017)
    for side in (-1,1):
        for x,w in ((1.248,.10),(1.824,.098)):
            facing((x*side,1.166,.008),(w,1.642,.933),WALNUT,WOOD,.041,.01,4)
            facing((x*side,1.153,.472),(w-.011,1.529,.034),OAK,WOOD,.038,.014,4)
            cyl((x*side,.413,.487),(x*side,1.882,.487),.008,BRASS,ALLOY,7)
    def lining(u,v):
        flute=abs(sin(u*14*pi))**.45
        return ((u-.5)*2.402,.36+1.495*v,-.423+.027*flute+.009*sin(pi*v))
    def colour(u,v):
        return shade("294243",.57+.42*abs(sin(u*14*pi))**.36+.115*v)
    quilt(84,23,lining,colour)
    for i in range(15):
        x=(i-7)*.1714
        box((x,1.07,-.424),(.027,1.49,.012),NAVY,ENAMEL,.004)
    facing((0,1.855,.015),(2.366,.084,.882),NAVY,ENAMEL,.04,.009)
    rounded((0,1.811,-.219),(1.948,.034,.135),BRASS,ALLOY,.051,.013)
    rounded((0,1.791,-.219),(1.837,.011,.081),SOFT,LIGHT,.038,.004)
    # Shell has a broad rolled lip, a cap above the alcove and a walnut reveal.
    casting((0,1.172,.435),(3.754,1.735,.197),(3.561,1.488,.226),.298,.018,IVORY)
    frame((0,1.172,.531),(3.744,1.719),.289,.009,BRASS)
    frame((0,1.172,.529),(3.587,1.512),.238,.006,BLOND,WOOD)


def linen(p,size,colours):
    with place(p):
        w,h,d=size
        for i,c in enumerate(colours):
            ht=h/len(colours)
            with place((.008*sin(i*3),ht*(i+.5),.012*cos(i)),yaw(.045*cos(i))):
                facing(O,(w,ht*.99,d),c,CANVAS,ht*.4,.011,3)
                for x in [-.35,-.298]:
                    facing((w*x,0,d*.5),(.009,ht*.80,.006),BLOND,CANVAS,.003,.002,2)


def shelves():
    # The middle ledges at +1.095 m are reserved for the real trophy and
    # the player's selected specimen. Nothing else occupies that volume.
    for side in (-1,1):
        x=1.53*side
        with place((x,0,0)):
            facing((0,1.155,-.41),(.47,1.539,.104),EARTH,WOOD,.048,.015)
            for y in [.65,1.07,1.50]:
                rounded((0,y,.08),(.47,.045,.80),WALNUT,WOOD,.026,.009)
                cyl((-.221,y,.479),(.221,y,.479),.005,BRASS,ALLOY,7)
                rounded((0,y-.024,.347),(.363,.008,.056),GLOW,LIGHT,.02,.003)
            for y in [.593,.931,1.37,1.734]:
                for i in (-1,1):
                    a=i*.239
                    cyl((a,y,.173),(a,y,.286),.008,GOLD,ALLOY,7)
            cyl((0,1.092,.25),(0,1.094,.25),.151,BAIZE,CANVAS,25)
            hoop((0,1.093,.25),.149,.002,BRASS,ALLOY,24,4)
            rounded((0,1.837,.303),(.34,.023,.121),SOFT,LIGHT,.049,.007)
            linen((0,.407,.227),(.338,.186,.35),[MOSS if side>0 else TILE,LINEN])
            if side<0:
                books((-.197,.674,.269),.97,5)
                with place((.143,.678,.253),roll(.166)):
                    book(.049,.253,.188,EARTH,3)
                # A framed travel print, clipped into a brass stand.
                with place((0,1.68,.261),pitch(-.16)):
                    facing((0,0,-.021),(.305,.272,.033),OAK,WOOD,.014,.006)
                    frame((0,0,-.002),(.279,.245),.009,.005,GOLD,ALLOY,3)
                    print_card(3)
                rounded((0,1.537,.276),(.242,.025,.156),BRASS,ALLOY,.037,.007)
            else:
                with place((0,1.523,.234)):
                    turn(O,[(0,.074),(.018,.081),(.101,.103),(.111,.11),(.12,.11)],
                         "b5774a",POT,16)
                    hoop((0,.088,0),.101,.004,BRASS,ALLOY,16,6)
                    cyl((0,.12,0),(0,.124,0),.104,"3b2a23",PLAIN,16)
                    for k in range(12):
                        a=k*2.40
                        out=.152-.007*k
                        tip=(out*cos(a),.168+.011*k,out*sin(a))
                        leaf((.021*sin(a),.121,0),tip,.033,"749347",a,False)
                    for j in range(3):
                        p=(.072*(j-1),.278-.033*abs(j-1),.059*cos(3*j))
                        cyl(O,p,.0037,MOSS,LEAF,5)
                        flower(p,.031)
                # A strapped roll beside a row of bound albums.
                with place((-.097,.674,.271)):
                    books(O,.838,5)
                with place((-.159,.725,.247),pitch(pi*.5)):
                    turn(O,[(-.096,.048),(.096,.048)],"c98d59",CANVAS,13)
                    for at in [-.06,.06]:hoop((0,at,0),.048,.006,EARTH,CANVAS,14,5)
            for bottom,y in [(.382,.508),(.669,.754),(1.518,1.612)]:
                for i in (-1,1):
                    cyl((i*.205,bottom,.405),(i*.205,y+.014,.405),.007,BRASS,ALLOY,7)
                cyl((-.208,y,.405),(.208,y,.405),.007,BRASS,ALLOY,7)


def lamp():
    # Two pinned links reach from the head wall to the existing reading light.
    pivot=(1.169,1.391,-.201)
    top=(1.113,1.656,-.174)
    end=(.963,1.619,-.136)
    cyl((1.211,1.391,-.201),pivot,.081,NICKEL,ALLOY,18)
    for p,q in [(pivot,top),(top,end),(end,(1.001,1.534,-.165))]:
        for offset in [-.014,.014]:
            cyl(add(p,(0,0,offset)),add(q,(0,0,offset)),.0079,BRASS,ALLOY,9)
        cyl(add(p,(0,0,-.029)),add(p,(0,0,.029)),.022,NICKEL,ALLOY,11)
        cyl(add(p,(0,0,.028)),add(p,(0,0,.036)),.011,GOLD,ALLOY,9)
    with place((.958,1.397,-.143),basis((.31,.912,-.144))):
        turn(O,[(.003,.126),(.013,.128),(.039,.119),(.082,.096),(.121,.058),
                (.128,.03),(.143,.022),(.151,.018)],NICKEL,ALLOY,20)
        hoop((0,.009,0),.124,.005,BRASS,ALLOY,20,6)
        turn(O,[(-.005,.108),(.001,.119),(.011,.121)],GLOW,LIGHT,20)


def constellation():
    # A small enamel star map, with brass pins and fine silver inlay.
    # This is a permanent decoration, not a status indicator or a reward.
    with place((.331,1.208,-.368)):
        facing(O,(.417,.239,.044),WALNUT,WOOD,.039,.009,4)
        facing((0,0,.023),(.386,.209,.012),"112d42",ENAMEL,.028,.004,5)
        frame((0,0,.03),(.393,.217),.032,.0045,GOLD)
        stars=[(-.161,-.042),(-.092,.017),(-.045,.009),(.005,.056),
               (.037,-.008),(.101,-.049),(.153,.026),(.113,.06)]
        for j,(x,y) in enumerate(stars):
            if j:
                x0,y0=stars[j-1]
                cyl((x0,y0,.031),(x,y,.031),.0018,NICKEL,ALLOY,5)
            r=.007 if j not in (0,3,6) else .013
            cyl((x,y,.03),(x,y,.033),r,GOLD,ALLOY,10)
            if r>.01:
                for a in [0.,pi*.5]:
                    with place((x,y,.034),roll(a)):
                        box(O,(.041,.002,.002),IVORY,PLAIN,0)
        for j in range(16):
            x,y=.163*sin(71*j),.079*cos(3*j)
            cyl((x,y,.03),(x,y,.032),.0023,IVORY,PLAIN,5)


def slippers():
    # A pair under the draped end, beside the dressing screen. Keep both
    # the boarding step and the face of the middle drawer unobstructed.
    for side in (-1,1):
        with place((-.984+.081*side,0,.749+.018*side),yaw(-.17*side-.11)):
            for y,h,w,l,mat,dye in [(.018,.033,.123,.272,ALLOY,"4a3225"),
                                    (.033,.029,.121,.267,CANVAS,"a77043"),
                                    (.047,.017,.109,.256,CANVAS,"cfad73")]:
                rounded((0,y,0),(w,h,l),dye,mat,.49*w,.30*h,7)
            def vamp(u,v):
                # One piece of felt curves from the toe back to the
                # rolled opening, leaving the suede lining exposed.
                arch=pi*u
                toe=v*pi*.5
                radius=.061*(.052+.948*sin(toe)**.77)
                x=radius*cos(arch)
                y=.038+.077*sin(arch)*sin(toe)**.62
                z=-.131+.154*v-.036*sin(arch)*v
                return x,y,z
            quilt(15,11,vamp,lambda u,v:shade(BONE,.70+.29*v+.04*cos(23*u)),CANVAS,lining=True)
            for at,r,c in [(1.,.009,LINEN),(.919,.0028,PETROL),(.884,.0025,PETROL)]:
                tube([vamp(i/18,at) for i in range(19)],r,c,CANVAS,6)
            # Two rows of contrasting hand stitching over the toe.
            for k in range(7):
                u=.23+k*.08
                tube([vamp(u,.56),vamp(u+.047,.591)],.0024,OAK,CANVAS,5)


def bedding():
    # The character lies on the original +.78 m rest axis. Keep the high
    # ridges and the decorative cushion at the rear or on the hanging edge.
    counter((0,.489,.031),(2.379,.187,.922),SHEET,CANVAS,.07,.041)
    frame((0,.514,.031),(2.372,.921),.074,.006,IVORY,CANVAS,6,Y)
    frame((0,.466,.031),(2.372,.921),.074,.005,IVORY,CANVAS,6,Y)
    def ripple(u,v):
        a=.012*sin(47*u+8*v+.3*sin(v*7))
        a+=.014*sin(11*u+9*v+.7*sin(u*16))+.006*sin(93*u+3*v)
        return a
    def sheet(u,v):
        a=ripple(u,v)
        x=-1.164+(1.548+.085*sin(v*5+.37)+.023*sin(12*v))*u
        hem=.035*exp(-360*(u-.941+.013*sin(17*v))**2)
        crease=.017*sin(15*u+v*4)*sin(v*31+u*6)
        h=.618+hem+a+.39*crease
        if v<=.69:
            return x,h,-.382+v*1.187
        if v<=.82:
            angle=(v-.69)/.13*pi*.5
            rad=h-.532
            return x,.532+rad*cos(angle),.437+rad*sin(angle)
        drop=(v-.82)/.18
        z=h-.095+.007*sin(63*u)+.012*drop
        return x+.027*drop*sin(u*9),.532-drop*(.079+.032*cos(8*u)+.013*sin(u*31)),z
    def shade_sheet(u,v):
        tuck=.07*exp(-440*(u-.90+.012*sin(17*v))**2)
        return shade(DUVET,.97+ripple(u,v)*1.1-tuck)
    quilt(73,32,sheet,shade_sheet,CANVAS,False)
    closed_edge(sheet,51,.009,SHEET)
    # Roll both long seams under towards the mattress. The last few
    # centimetres of each seam turn through ninety degrees at the bed rail.
    for side in [0,1]:
        def seam(u,v):
            a=smooth(.685,.819,v)*pi*.5
            t=.061*u
            x,y,z=sheet(side,v)
            return x+(2*side-1)*(.013*sin(pi*u)-.018*u),y-t*cos(a),z-t*sin(a)
        quilt(5,34,seam,lambda u,v:shade(SHEET,1.03-.42*u),CANVAS,side==0,lining=True)
    for u in (.948,.97):
        tube([sheet(u,i/42) for i in range(43)],.003,SHEET,CANVAS,5)
    def throw(u,v):
        x=-.914+.731*u+.069*sin(5*v+.5)+.011*sin(18*v)
        fold=.017*sin(11*pi*u+3*v+.4*sin(8*v))+.011*sin(24*u-13*v)
        fold+=.009*cos(14*v+36*u)
        h=.668+fold+.034*exp(-72*(v-.29)**2)
        if v<.605:
            return x,h,-.348+v*1.371
        if v<.72:
            t=(v-.605)/.115*pi*.5
            return x,.533+(h-.533)*cos(t),.481+(h-.533)*sin(t)
        drop=(v-.72)/.28
        return x-.054*drop,.533-drop*(.242+.036*sin(6*u))+.011*sin(19*u),h-.052+drop*.017
    def colour(u,v):
        return shade("536e51",.90+.075*sin(22*u)+.047*sin(11*u+27*v))
    quilt(50,31,throw,colour,KNIT,False,lambda u,v:(u+4,v))
    closed_edge(throw,39,.009,FOREST)
    # The rolled selvedges fold under the throw into the duvet, then turn
    # back towards the mattress once the fringe drops over the lip.
    for side in (0,1):
        def welt(u,v):
            x,y,z=throw(side,v)
            a=smooth(.604,.719,v)*pi*.5
            width=.014+.031*smooth(.09,.55,v)
            tuck=width*u
            dx=(2*side-1)*(.011*sin(u*pi)-.014*u)
            return x+dx,y-tuck*cos(a),z-tuck*sin(a)
        quilt(5,31,welt,lambda u,v:shade(FOREST,.96-.34*u),CANVAS,side==0,lining=True)
    for i in range(42):
        u=(i+.5)/42
        p=throw(u,1)
        tube([p,add(p,(.006*sin(i*5),-.031,.006)),
              add(p,(.01*sin(i*3),-.066+.016*sin(i),.002))],
             [.004,.004,.006],MOSS,CANVAS,5)
    with place((.746,.596,.042),yaw(-1.556)):
        pillow(O,(.803,.589,.174),LINEN,BLOND,.011,-pi*.5,False,.19)
    with place((1.048,.819,-.171),yaw(-1.137)):
        pillow(O,(.55,.554,.163),BONE,BLOND,-.065,-.205,False,.89,True)
    with place((.838,.756,-.289),yaw(-.603)):
        pillow(O,(.434,.349,.188),TILE,EARTH,.141,-.199,False,.71)


@fixed_seed(31304)
def build():
    drawers()
    acoustic_bay()
    shelves()
    lamp()
    constellation()
    bedding()
    slippers()
