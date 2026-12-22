# SPDX-License-Identifier: GPL-3.0-or-later
"""The fitting booth is built at its existing 0.85 scale. Angles are local."""
from sewing import *

COAT, LAPEL, HIDE, BAIZE = "1b4145", "285456", "633727", "204447"


def arc(r,a,y):
    return r*sin(a),y,-r*cos(a)


def shell():
    # Inside the powered privacy curtain, leave knee and shoulder space for
    # the model at the centre. The drape itself travels on radius .78±.022.
    def lining(u,v):
        a=(u-.5)*2.875
        r=.662-.011*abs(sin(13*pi*u))**.41
        return arc(r,a,.076+1.993*v)
    quilt(78,24,lining,lambda u,v:shade("224349",.61+.34*abs(sin(13*pi*u))**.39),CANVAS)
    quilt(46,6,lambda u,v:arc(.817,(u-.5)*2.91,.029+2.09*v),NAVY,ENAMEL,False)
    for side in (-1,1):
        quilt(2,7,lambda u,v:arc(.654+.152*u,side*1.433,.073+2.*v),
              WALNUT,WOOD,side>0)
        p=arc(.704,side*1.435,0)
        cyl(add(p,(0,.067,0)),add(p,(0,2.083,0)),.036,BRASS,ALLOY,12)
        for y in [.154,1.954]:
            cyl(add(p,(0,y,0)),add(p,(0,y+.069,0)),.044,GOLD,ALLOY,14)
    for y in (.128,2.014):
        tube([arc(.65,1.43*i/21,y) for i in range(-21,22)],.012,GOLD,ALLOY,7)
    # A drum above the old track meets the rising ridge behind the alcove.
    turn(O,[(2.101,.817),(2.116,.868),(2.148,.871),(2.193,.842),
            (2.241,.766),(2.267,.683),(2.276,.503)],NAVY,ENAMEL,40)
    for y,r in [(.029,.823),(.058,.814),(2.121,.862),(2.187,.847),(2.238,.769)]:
        hoop((0,y,0),r,.009,GOLD if y<2.15 else BRASS,ALLOY,42,7)
    turn(O,[(2.068,.705),(2.077,.768),(2.091,.767)],BAIZE,ENAMEL,32)
    turn(O,[(2.032,.341),(2.042,.384),(2.088,.391)],BRASS,ALLOY,32)
    turn(O,[(2.021,.294),(2.027,.313),(2.044,.323)],SOFT,LIGHT,32)
    hoop((0,2.026,0),.316,.009,NICKEL,ALLOY,30,6)
    turn(O,[(.074,.641),(.076,.643)],"394d51",ENAMEL,40)
    hoop((0,.075,0),.607,.004,BRASS,ALLOY,40,5)


def curtain():
    # A fixed terracotta tieback outside the moving inner liner. Even the
    # innermost fold is clear of the real curtain in its closed position.
    def fold(u,v):
        t=2*v-1
        width=.687+.162*t*t
        tuck=exp(-27.*(v-.39)**2)
        a=-2.218+(u-.5)*width*(1.-.42*tuck)+.022*sin(5*v+.4*u)
        pleat=sin(pi*u*15+.27*sin(5*v+8*u))
        radius=.849+.026*pleat+.017*(.52-v)-.003*tuck
        return arc(radius,a,.129+1.927*v+.017*sin(11*u)*(1-v)**4)
    def velvet(u,v):
        wave=.5+.5*sin(pi*u*15+.27*sin(5*v+8*u))
        return shade("a9452c",.52+.53*wave**.46+.06*v)
    quilt(90,21,fold,velvet,CANVAS,False,lining=True)
    closed_edge(fold,35,.006,"7b3825")
    for v in (.021,.978):
        tube([fold(i/90,v) for i in range(91)],.003,BLOND,CANVAS,4)
    def tie(u,v):
        return arc(.893-.007*sin(pi*v),-2.221+(u-.5)*.456,.83+.103*v)
    quilt(20,4,tie,BRASS,ALLOY,False,lining=True)
    for v in (0,1):
        tube([tie(i/20,v) for i in range(21)],.007,GOLD,ALLOY,6)
    p=tie(.15,.5)
    ell(p,(.031,.03,.021),NICKEL,ALLOY,10,5)
    for i in range(8):
        q=fold((i+.5)/8,1)
        cyl(q,add(q,(0,.046,0)),.009,NICKEL,ALLOY,8)


def jacket():
    # The draped beech hanger is part of the scenery, clear of the fitting rig.
    cyl((-.523,1.813,-.448),(.179,1.813,-.448),.014,BRASS,ALLOY,12)
    for x,z in [(-.51,-.458),(.163,-.647)]:
        cyl((x,1.813,z),(x,1.813,-.421),.019,NICKEL,ALLOY,10)
    with place((-.166,0,-.444),yaw(.245)):
        grip=[(.0,1.57,0),(.0,1.748,0)]
        grip.extend([(.045*cos(a),1.789+.046*sin(a),0)
                    for a in [-1.21+.335*i for i in range(15)]])
        tube(grip,.009,NICKEL,ALLOY,7)
        tube([(-.227,1.464,0),(-.145,1.516,0),(0,1.596,0),(.145,1.516,0),(.227,1.464,0)],
             .023,OAK,WOOD,8)
        cyl((-.214,1.488,0),(.214,1.488,0),.013,OAK,WOOD,9)
        def body(u,v):
            a=u*tau
            width=.219-.046*sin(v*pi)+.055*smooth(.58,.93,v)-.151*smooth(.92,1.,v)
            depth=.063+.018*sin(v*pi)+.017*smooth(.68,.928,v)
            hem=.008*sin(9*a+.4*v)*(1-v)**3
            y=.681+.867*v+.012*cos(4*a)*(1-v)**4-.018*sin(a)**2*v
            z=cos(a)*(depth+hem+.003*sin(6*a+19*v))
            return width*sin(a),y,z
        def wool(u,v):
            return shade(COAT,.89+.104*sin(7*tau*u+3*v)+.043*cos(14*tau*u-5*v))
        quilt(44,21,body,wool)
        turn((0,1.527,0),[(0,.131),(.028,.118),(.038,.094)],COAT,CANVAS,18,True,(1.,.657))
        for h in [0,1]:
            tube([body(i/44,h) for i in range(45)],.0055,LAPEL,CANVAS,5,closed=True)
        tube([add(body(.014,i/22),(0,0,.005)) for i in range(22)],.003,BRASS,CANVAS,5)
        for s in (-1,1):
            for j in range(4):
                p=add(body(s*.041,.241+j*.122),(0,0,-.003))
                cyl(p,add(p,(0,0,.018)),.013,GOLD,ALLOY,9)
            def flap(u,v):
                spread=.094*smooth(0,1,v)+.012+.047*exp(-221*(v-.607)**2)
                x=s*(u*spread+.016*v)
                p=body(x,.653+.347*v)
                return add(p,(0,.015*v,.012+.008*u))
            quilt(5,13,flap,LAPEL,CANVAS,s>0,lining=True)
            tube([flap(1,i/19) for i in range(20)],.0037,GOLD,CANVAS,5)
            with place((s*.123,.895,.057),yaw(s*.31)), place(O,roll(.124*s)):
                facing(O,(.091,.107,.021),COAT,CANVAS,.019,.007,3)
                facing((0,.048,.012),(.103,.037,.009),LAPEL,CANVAS,.012,.003,3)
                cyl((0,.043,.015),(0,.043,.024),.006,GOLD,ALLOY,7)
            def sleeve(u,v):
                a=u*tau
                size=.052+.018*v+.007*sin(v*29+.41*sin(4*a))*sin(pi*v)**2
                x=s*(.305-.117*v*v+.011*sin(7*v))
                y=.758+.726*v-.036*sin(a)*s*v+.008*sin(v*11)*cos(a)
                z=.071*(1-v)**2+.018*sin(7*v)
                return x+sin(a)*size,y,z+cos(a)*size
            quilt(16,18,sleeve,COAT)
            for v,r,c in [(0,.008,LAPEL),(.089,.007,GOLD),(.119,.004,BRASS),(.971,.004,OAK)]:
                tube([sleeve(i/16,v) for i in range(17)],r,c,CANVAS,5,closed=True)
            tab=add(sleeve(.007,.046),(0,0,.004))
            cyl(tab,add(tab,(0,0,.008)),.008,BRASS,ALLOY,8)


def shoes():
    with place((-.17,0,-.417),yaw(.28)):
        rounded((0,.235,0),(.507,.042,.31),WALNUT,WOOD,.047,.007)
        for x in [-.198,.198]:
            tube([(x,.129,-.259),(x,.204,-.116),(x,.214,.094)],.011,BRASS,ALLOY,7)
        cyl((-.239,.243,.146),(.239,.243,.146),.006,BRASS,ALLOY,7)
        for side in (-1,1):
            with place((side*.115,.253,0),yaw(side*.071)):
                rounded((0,.016,.017),(.141,.029,.273),RUBBER,ENAMEL,.046,.008,3)
                ell((0,.067,.044),(.069,.053,.104),HIDE,CANVAS,13,7)
                turn((0,.02,-.046),[(0,.065),(.046,.071),(.085,.068),(.108,.056),
                                      (.174,.065),(.21,.064),(.213,.053),(.195,.051)],
                     HIDE,CANVAS,12,True,(1.,1.05))
                for i in range(4):
                    y=.146+i*.021
                    for s in (-1,1):
                        cyl((s*.028,y,.018),(-s*.028,y+.011,.027),.003,OAK,CANVAS,5)
                        ell((s*.031,y,.014),(.005,.005,.006),BRASS,ALLOY,7,4)
                hoop((0,.218,-.046),.064,.006,EARTH,CANVAS,14,6)


def mirror():
    # A polished oval in a rolled metal frame behind the cartridge pillar.
    with place((.412,1.352,-.466),yaw(-.695)):
        facing(O,(.333,.822,.047),WALNUT,WOOD,.157,.011)
        facing((0,0,.025),(.311,.794,.019),NAVY,ALLOY,.153,.008)
        def surface(u,v):
            y=(v-.5)*.767
            corner=max(0.,abs(y)-.2395)
            x=(u*2-1)*max(0.,.144**2-corner**2)**.5
            return x,y,.035+.003*(1.-(x/.145)**2)
        quilt(9,30,surface,"214c52",ALLOY,True,lambda u,v:(16+u,v))
        frame((0,0,.032),(.318,.805),.157,.011,GOLD,ALLOY,8)
        frame((0,0,.035),(.289,.765),.139,.004,NICKEL,ALLOY,7)
    # A leather pocket below it, just wide enough for a folded colour guide.
    with place((.438,.537,-.414),yaw(-.762)):
        for x in (-.079,.079):
            facing((x,0,-.048),(.037,.152,.061),OAK,WOOD,.014,.005,3)
        facing(O,(.26,.184,.052),HIDE,CANVAS,.039,.009)
        facing((0,.075,.017),(.194,.142,.035),INDIGO,CANVAS,.014,.005)
        tube([(-.124,.064,.039),(0,-.033,.039),(.124,.064,.039)],.005,OAK,CANVAS,6)
        cyl((0,-.032,.031),(0,-.032,.048),.015,GOLD,ALLOY,10)


def magazine():
    # The six dye sockets and reader still belong to Studio. The travel-case
    # sides bracket the existing electronics.
    for side in (-1,1):
        x=.84+side*.163
        facing((x,.612,.018),(.026,1.124,.263),WALNUT,WOOD,.011,.006,3)
        cyl((x,.074,.153),(x,1.165,.153),.007,BRASS,ALLOY,7)
    for y in (.078,1.168):
        rounded((.84,y,.022),(.367,.046,.286),BRASS,ALLOY,.037,.011)
    for y in (.18,.594):
        frame((.84,y,.154),(.247,.04),.017,.004,OAK,WOOD,3)


@fixed_seed(31306)
def build(with_coat=True):
    shell()
    curtain()
    if with_coat:
        jacket()
    shoes()
    mirror()
    magazine()
