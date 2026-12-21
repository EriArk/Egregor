# SPDX-License-Identifier: GPL-3.0-or-later
"""Local +X is outboard in both cabins. Z separates the facing benches."""
from sewing import *


def backrest(velvet, piping, seat):
    # Deep channels and bright piping between the linen and the seat.
    with place((0,.728,-.235),pitch(-.12)):
        facing(O,(.842,.648,.114),velvet,CANVAS,.068,.028)
        def cushion(u,v):
            side=(u*2-1)**6
            roll=max(0.,sin(pi*(u*5%1)))**.64
            y=.313*(v*2-1)*(1-.09*side)
            k=sin(pi*v)**.42
            return ((u-.5)*.816,y,.056+.024*k*roll+.008*k)
        def base(u,v):
            bulge=abs(sin(pi*5*u))
            return shade(velvet,.57+.35*bulge+.14*sin(v*pi))
        quilt(30,9,cushion,base)
        closed_edge(cushion,15,.0055,piping)
        # A folded antimacassar over the top. The reservation light at
        # seat-local y=1.08, z=-.21 must stay in front of this edge.
        def linen(u,v):
            wave=.003*sin(18*u+seat)*v
            if v<.7:
                a=v/.7
                return ((u-.5)*.50,.082+.224*a+wave,.103-.015*a+wave)
            t=(v-.70)/.30
            return ((u-.5)*.50,.306+.030*sin(min(1.,t*1.65)*pi/2),.088-.126*t)
        quilt(13,10,linen,LINEN,lining=True)
        closed_edge(linen,12,.0038,IVORY)
        for v,col in [(.07,EARTH),(.099,BRASS)]:
            tube([add(linen(i/10,v),(0,0,.002)) for i in range(11)],.0025,col,CANVAS,4)


def luggage_net(side):
    # End pocket within the footprint of the seat.
    with place((side*.87,.16,-.027),yaw(side*pi/2)):
        facing(O,(.438,.206,.032),NAVY,ENAMEL,.031,.006,3)
        with place((.039,.013,.029),roll(-.04)):
            box(O,(.245,.153,.035),IVORY,CANVAS,.008)
            for offset in [-.069,.069]:
                box((offset,0,.015),(.022,.16,.009),EARTH,CANVAS,.002)
        frame((0,.001,.051),(.397,.16),.019,.009,BRASS)
        for direction in [-1.,1.]:
            for i in range(-4,5):
                a=max(-.187,i*.06-.078)
                b=min(.187,i*.06+.078)
                cyl((a,direction*(a-i*.06),.054),(b,direction*(b-i*.06),.054),
                    .0038,"825236",CANVAS,4)


def bench(port,row):
    velvet,light,piping=("3b704f","557d57","9da06b") if port else ("a54c36","c35d42","e49a6e")
    aisle=-1 if row==0 else 1
    with place((0,0,1.02*aisle),yaw(pi*row)):
        rounded((0,.16,-.03),(1.75,.28,.50),WALNUT,WOOD,.07,.017,4)
        rounded((0,.041,-.058),(1.811,.101,.601),WALNUT,WOOD,.053,.011,4)
        rounded((0,.012,-.058),(1.827,.044,.619),NAVY,ENAMEL,.043,.006,4)
        rounded((0,.138,-.307),(1.809,.29,.099),WALNUT,WOOD,.034,.012,4)
        frame((0,.034,-.058),(1.813,.609),.048,.005,BRASS,ALLOY,4,Y)
        for s in (-1,1):
            x=.421*s
            facing((x,.17,.224),(.804,.171,.031),NAVY,ENAMEL,.038,.007)
            facing((x,.17,.24),(.772,.146,.018),OAK,WOOD,.032,.006)
            slot(x,.18,.248,.152,.046,NICKEL)
        rounded((0,.283,-.03),(1.80,.04,.563),OAK,WOOD,.058,.011,3)
        frame((0,.298,-.03),(1.77,.548),.053,.008,GOLD,axis=Y)
        facing((0,.69,-.308),(1.835,.88,.105),WALNUT,WOOD,.077,.027,4)
        # Bent veneer cheek, steam formed up the back and around the base.
        for side in (-1,1):
            with place((side*.873,0,0),yaw(side*pi*.5)):
                facing((.246*side,.696,0),(.212,.865,.073),WALNUT,WOOD,.088,.016,4)
                facing((.045*side,.405,0),(.55,.251,.092),WALNUT,WOOD,.072,.019,4)
                frame((.043*side,.414,.047),(.469,.162),.047,.0045,BLOND,WOOD)
                slot(.117*side,.411,.046,.136,.047,BRASS)
                for pos in [.61,1.019]:
                    cyl((.222*side,pos,.031),(.222*side,pos,.046),.031,BRASS,ALLOY,12)
                tube([(.222*side,1.019,.035),(.222*side,1.019,.056),(.214*side,1.011,.067),
                      (.199*side,.991,.074),(.175*side,.66,.074),(.185*side,.628,.071),
                      (.199*side,.614,.062),(.222*side,.61,.043)],.012,GOLD,ALLOY,8)
                for s in (-.164,.227):
                    cyl((s*side,.403,.045),(s*side,.403,.051),.011,NICKEL,ALLOY,8)
        for seat in range(2):
            with place(((seat-.5)*.85,0,0)):
                rounded((0,.339,0),(.839,.102,.55),velvet,CANVAS,.048,.033,4)
                frame((0,.361,0),(.836,.548),.052,.006,piping,CANVAS,4,Y)
                def cushion(u,v):
                    groove=.006*abs(sin(5*pi*u))
                    return ((u-.5)*.819,.386+groove+.005*sin(pi*v),(v-.5)*.515)
                quilt(30,4,cushion,lambda u,v: shade(light,.72+.28*abs(sin(pi*5*u))),CANVAS,False)
                backrest(velvet,piping,seat)
        luggage_net(aisle)
        # Keep the hip, head, knee and cockpit entry clear even at full capacity.
        # The throw is laid only just proud of the squab; the fringe hangs at front.
        if (row==1)==port:
            def cover(u,v):
                x=aisle*(.065+.706*u)
                flap=.012*sin((11*u+v)*pi)+.007*sin((7*u+v)*pi)+.007*sin(13*u)
                bunched=exp(-54*(u-.819+.121*v)**2)*.029
                if v<=.64:
                    return x,.407+flap*.55+bunched+max(0.,.08-v)*.6,-.119+v*.578
                if v<=.73:
                    t=(v-.64)/.09*pi/2
                    r=.039+flap*.55+bunched
                    return x,.368+r*cos(t),.251+r*sin(t)
                return x,.368-.753*(v-.73)+flap,.290+flap*.55+bunched
            cloth="49416e" if port else "b46942"
            quilt(37,25,cover,cloth,KNIT if port else TARTAN,aisle<0,lining=True)
            closed_edge(cover,29,.0075,shade(cloth,.86))
            for side in [0,1]:
                def seam(u,v):
                    x,y,z=cover(side,v)
                    a=smooth(.64,.73,v)*pi*.5
                    hem=u*(.021-.012*smooth(.70,.86,v))
                    return x+.007*aisle*(1-2*side)*u,y-hem*cos(a),z-hem*sin(a)
                quilt(2,25,seam,shade(cloth,.74),CANVAS,(side==0)==port,lining=True)
            for at in (.04,.93,.961):
                tube([cover(i/32,at) for i in range(33)],.0032,BLOND,CANVAS,5)
            for i in range(29):
                p=cover((i+.4)/29,1)
                q=add(p,(.005*sin(i),-.047-.019*cos(i),.009))
                tube([p,q],[.0027,.006],BLOND,CANVAS,5)
        else:
            # Small lumbar pillow set between the window and the outboard passenger.
            with place((-.775*aisle,.582,-.051),yaw(aisle*.76)):
                pillow(O,(.315,.345,.121),"b5683c" if port else "9c643b",IVORY, .081,-.10,True,.42)


def valise(c, width=.70):
    # Lockable leather case. The lid sits under the overhead rack's padded tie.
    rounded((0,.13,0),(width,.253,.334),c,CANVAS,.043,.025,4)
    rounded((0,.214,0),(width+.012,.031,.348),shade(c,.69),CANVAS,.036,.007,3)
    for s in (-1,1):
        x=s*(width/2-.12)
        rounded((x,.131,0),(.049,.265,.349),shade(c,.65),CANVAS,.009,.008,3)
        facing((x,.176,.175),(.06,.081,.021),GOLD,ALLOY,.013,.005,2)
        facing((x,.164,.189),(.025,.049,.01),BRASS,ALLOY,.007,.002,2)
        for y in (.051,.114,.234):
            cyl((x,y,.174),(x,y,.179),.006,BRASS,ALLOY,7)
    handle((0,.161,.169),.195,EARTH,.015)
    for i,(x,y,t) in enumerate(((-.066,.083,.07),(.115,.081,-.18))):
        with place((x,y,.171),roll(t)):
            facing(O,(.115,.064,.006),LINEN,PLAIN,.024,.002,3)
            facing((0,0,.004),(.104,.055,.005),PETROL if not i else TILE,ENAMEL,.02,.002,2)
            for offset in (-.014,.014):
                beam((offset-.013,-.008,.007),(offset,.009,.007),.006,.003,LINEN,PLAIN,0)
                beam((offset,.009,.007),(offset+.013,-.008,.007),.006,.003,LINEN,PLAIN,0)


def wool_roll():
    with place((0,.124,0),pitch(pi*.5)):
        turn(O,[(-.157,.105),(-.145,.12),(.15,.12),(.16,.11)],"9a5845",TARTAN,18)
        for y in [-.104,.104]:
            turn(O,[(y-.016,.117),(y-.014,.125),(y+.014,.125),(y+.016,.117)],
                 "59352e",CANVAS,16,False)
        tube([(t*.0034*cos(t),.161,t*.0034*sin(t)) for t in [i*.45 for i in range(68)]],
             .005,"693c36",CANVAS,5)


def cards(port):
    """Original travel prints clipped to a cord above the windows."""
    def string(u):return .925*u,1.729+.066*u*u,.246
    tube([string(i/12) for i in range(-12,13)],.0045,OAK,CANVAS,6)
    for s in (-1,1):
        x,y,z=string(s)
        cyl((x,y,z-.052),(x,y,z+.01),.012,GOLD,ALLOY,7)
    for i in range(4):
        t=(i-1.5)*.357
        with place(string(t),roll([-.13,.047,-.089,.135][i])):
            with place((0,-.123,0),pitch(-.04)):
                print_card((i+int(port))%4)
            box((0,-.008,.009),(.026,.055,.015),OAK,WOOD,.004)
            box((0,-.007,.018),(.029,.008,.004),BRASS,ALLOY,.001)


def print_card(i):
    # Miniature poster in four layers. Silhouettes, sun and water have
    # their own palette, visible when reading the table at eye level.
    facing(O,(.264,.232,.006),LINEN,PLAIN,.007,.001,2)
    c=("80adc4","d98e6d","496983","486179")[i]
    box((0,.012,.004),(.234,.177,.002),c,PLAIN,0)
    x=(-.057,.054,-.061,.043)[i]
    cyl((x,.052,.005),(x,.052,.006),(.022,.031,.029,.036)[i],SOFT,PLAIN,15)
    if i==2:
        cyl((x+.014,.056,.006),(x+.014,.056,.0065),.025,c,PLAIN,14)
    if i==3:
        beam((-.02,.025,.006),(x+.067,.08,.006),.007,.002,GOLD,PLAIN,0)
    for k in range(6):
        if i>=2:
            box((-.106+.041*k,.068+.019*sin(k*4),.006),(.004,.004,.001),BONE,PLAIN,0)
    for j in range(2):
        m=meshes[PLAIN]
        last=[]
        for k in range(18):
            xx=(k/17-.5)*.234
            y=.009*sin(i+k*.88+j)-.024*j+.042*abs(sin(k*.22+i+j))**4-.021
            z=.0065+.0015*j
            row=[m.vertex((xx,yy,z),Z,col,k/17,t) for yy,col,t in
                 [(-.072, "93403f" if j==0 else PETROL, 0),
                  (y,("6c6d84","914735","526787","756e89")[i] if not j else "244753",1)]]
            if last:m.connect(last,row)
            last=row
    if i==0:
        box((.057,-.006,.009),(.024,.108,.002),IVORY,PLAIN,0)
        for dy in [.03,-.005,-.04]:
            box((.057,dy,.011),(.025,.015,.001),TILE,PLAIN,0)
        box((.057,.048,.011),(.039,.008,.002),PETROL,PLAIN,0)
        box((.057,.064,.011),(.02,.022,.001),GOLD,PLAIN,0)
        box((.057,.076,.011),(.028,.004,.002),EARTH,PLAIN,0)
    if i==1:
        for k in range(4):
            xx=-.094+.033*k
            start=-.039
            top=.027+.028*sin(k*3+1)
            for s in [-1,1]:
                beam((xx+s*.014,start,.009),(xx,top,.009),.013,.002,PETROL,PLAIN,0)
    box((0,-.061,.011),(.234,.026,.001),("599898","c2744b","76aba8","a9859a")[i],PLAIN,0)
    for j in range(3):
        box((x+.01*sin(7*j),-.055-j*.005,.012),(.029+j*.003,.0018,.001),IVORY,PLAIN,0)
    box((-.037,-.096,.005),(.145,.004,.003),EARTH,PLAIN,0)


def locker(port):
    # Eye-line above the two windows. The cabinet's back is slightly
    # chamfered to follow the inward rake of the pressurised wall.
    with place((1.03,0,0),yaw(-pi*.5)):
        rounded((0,1.79,.204),(2.228,.069,.444),WALNUT,WOOD,.08,.018,5)
        rounded((0,1.811,.214),(2.212,.017,.445),OAK,WOOD,.064,.005,3)
        for s in [-1,1]:
            x=s*1.044
            tube([(x,2.136,.015),(x,1.923,.026),(x,1.831,.315),(x,1.784,.391)],
                  .015,GOLD,ALLOY,7)
            box((x,1.97,.014),(.075,.399,.06),PETROL,ENAMEL,.008)
        for i in range(5):
            x=(i-2)*.514
            cyl((x,1.814,.407),(x,1.947,.407),.009,BRASS,ALLOY,8)
        cyl((-1.07,1.927,.407),(1.07,1.927,.407),.011,GOLD,ALLOY,9)
        cards(port)
        s=-1 if port else 1
        with place((s*.857,1.819,.225)):
            ivy(O,.84,-s,.993,True)
        with place((s*.272,1.819,.179)):
            wool_roll()
        with place((-s*.329,1.819,.208)):
            valise("794132" if port else "976238",.731)
        books((.708 if port else -.981,1.819,.213),.92,5)


def window_pad(port):
    """A lower return beneath the paired windows, clear of the dining table."""
    velvet="436347" if port else "954737"
    with place((1.028,0,0),yaw(-pi*.5)):
        facing((0,.492,.032),(2.15,1.024,.068),WALNUT,WOOD,.062,.015)
        rounded((0,.019,.057),(2.073,.062,.094),NAVY,ENAMEL,.037,.007)
        facing((0,.668,.083),(1.962,.639,.082),velvet,CANVAS,.054,.018)
        def pad(u,v):
            tuck=abs(sin(17*pi*u))**.51
            roll=sin(v*pi)**.56
            return ((u-.5)*1.942,.664+(v-.5)*.618,.123+.014*tuck*roll)
        def colour(u,v):
            return shade(velvet,.56+.38*abs(sin(17*pi*u))**.34+.063*v)
        quilt(85,8,pad,colour)
        closed_edge(pad,17,.0055,OAK)
        rounded((0,1.006,.061),(2.07,.038,.178),WALNUT,WOOD,.032,.011,4)
        cyl((-1.,.998,.15),(1.,.998,.15),.005,BRASS,ALLOY,6)
        for s in [-1,1]:
            x=.36*s
            facing((x,.185,.067),(.617,.137,.025),NAVY,ENAMEL,.025,.005)
            for j in [-1,0,1]:
                box((x,.185+j*.036,.081),(.547,.013,.012),NICKEL,ALLOY,.004)


def lamp():
    with place((.59,.658,0)):
        turn(O,[(0,.105),(.011,.106),(.022,.093),(.026,.061),(.045,.040),(.065,.021),
                (.207,.014),(.219,.032),(.233,.036),(.239,.028)],BRASS,ALLOY,20)
        for y,r in [(.017,.10),(.064,.025),(.186,.017)]:
            hoop((0,y,0),r,.003,GOLD,ALLOY,17,5)
        turn(O,[(.236,.043),(.265,.081),(.270,.14),(.293,.148),(.34,.136),(.371,.121),
                (.392,.09),(.407,.046),(.409,.012)],"ffca79",LIGHT,22)
        for a in [i*pi/7 for i in range(14)]:
            tube([(r*cos(a),y,r*sin(a)) for y,r in [(.281,.145),(.294,.149),(.34,.138),
                                                         (.372,.122),(.393,.091),(.408,.048)]],
                 .0018,"dca757",ALLOY,4)
        hoop((0,.289,0),.148,.005,GOLD,ALLOY,23,6)
        cyl((0,.405,0),(0,.421,0),.025,BRASS,ALLOY,14)
        ell((0,.419,0),(.013,.015,.013),GOLD,ALLOY,9,5)


def tea(p,c):
    with place(p):
        cyl((0,0,0),(0,.008,0),.087,EARTH,CANVAS,17)
        hoop((0,.008,0),.08,.0024,GOLD,ALLOY,16,5)
        turn((0,.008,0),[(0,.039),(.012,.054),(.106,.068),(.123,.066),(.123,.06),(.102,.06)],c,POT,17)
        cyl((0,.108,0),(0,.114,0),.06,"6e4127",ENAMEL,16)
        hoop((0,.131,0),.063,.0035,IVORY,ENAMEL,18,6)
        tube([(.05,.099,0),(.089,.102,0),(.105,.089,0),(.097,.055,0),(.053,.049,0)],
             .009,c,POT,7)


def fruit(p):
    with place(p):
        turn(O,[(0,.084),(.008,.091),(.024,.137),(.039,.144),(.039,.132),(.02,.11)],"d4a46d",WOOD,20)
        for i in range(3):
            with place((.067*cos(i*tau/3),.017,.068*sin(i*tau/3))):
                turn(O,[(0,.015),(.009,.038),(.05,.055),(.081,.05),(.102,.039),(.098,.014)],
                     ["dd6c23","bb3632","d1931d"][i],POT,12)
                tube([(0,.095,0),(.011,.12,0)],.004,MOSS,WOOD,5)
                leaf((.006,.11,0),(-.042,.11,.018),.014,"74a449",.91,False)


def still_life(port):
    with place((0,.658,0)):
        tea((.202,0,.099),PETROL if port else IVORY)
        if port:
            fruit((.35,0,-.107))
            # Magnetic playing cards. Small star pips mark their suits.
            for i,(x,z,a) in enumerate([(-.36,-.082,.21),(-.238,-.104,-.062),
                                         (-.07,-.094,-.155),(-.168,.104,.365),(.04,.052,-.25)]):
                with place((x,.003,z),yaw(a)):
                    rounded(O,(.138,.006,.095),LINEN,PLAIN,.01,.001,2)
                    rounded((0,.004,0),(.121,.002,.08),PETROL if i%2 else TILE,ENAMEL,.007,.0008,2)
                    for j in range(1+i%3):
                        with place(((j-i%3*.5)*.031,.007,0),yaw(pi*.25)):
                            box(O,(.018,.002,.018),BONE,PLAIN,0)
        else:
            with place((-.28,.002,.018),yaw(.15)):
                rounded(O,(.376,.009,.249),EARTH,CANVAS,.017,.004,3)
                for s in (-1,1):
                    with place((s*.09,.014,0),roll(-s*.067)):
                        box(O,(.174,.017,.227),IVORY,PLAIN,.004)
                        for i in range(9):
                            box((s*.002,.009,.079-i*.016),(.128-(.053 if i%4==0 else 0),.001,.003),
                                "7f5944",PLAIN,0)
                box((.043,.022,.073),(.026,.002,.174),TILE,CANVAS,.0004)
            with place((.202,.004,-.118),yaw(.23)):
                box(O,(.185,.014,.136),INDIGO,CANVAS,.005)
                box((.013,.007,0),(.029,.003,.136),BLOND,CANVAS,.001)


def build(port):
    with fixed_seed(327331 if port else 31303):
        compartment(port)


def compartment(port):
    window_pad(port)
    locker(port)
    for row in range(2):
        bench(port,row)
    # Rolled sides with the same outline as the original pressure mount.
    # Leave the aisle ID plate and both pairs of feet clear.
    turn((.21,0,0),[(-.009,.229),(.013,.231),(.027,.226),(.032,.213)],
         NAVY,ENAMEL,28)
    turn((.21,0,0),[(.023,.214),(.036,.216),(.047,.209),(.055,.166),(.062,.117),
                      (.082,.084),(.115,.06),(.169,.049),(.487,.049),(.533,.071),
                      (.565,.166),(.588,.184)],"8a6241",ALLOY,25)
    turn((.21,0,0),[(.145,.052),(.169,.053),(.477,.053),(.501,.052)],
         "614633",ALLOY,22)
    for y,r in [(.027,.221),(.049,.202),(.106,.065),(.152,.054),(.476,.055),(.54,.086)]:
        hoop((.21,y,0),r,.0047,BRASS,ALLOY,23,6)
    for i in range(6):
        p=(.21+.163*cos(i*pi/3),.053,.163*sin(i*pi/3))
        cyl(p,add(p,(0,.006,0)),.008,NICKEL,ALLOY,9)
    counter((.08,.620,0),(1.39,.074,.57),WALNUT,WOOD,.217,.022,34)
    frame((.08,.654,0),(1.355,.544),.202,.005,BRASS,ALLOY,8,Y)
    frame((.08,.657,0),(1.304,.498),.178,.002,BLOND,WOOD,7,Y)
    box((-.613,.620,0),(.009,.059,.295),PETROL,ENAMEL,.004)
    lamp()
    still_life(port)
