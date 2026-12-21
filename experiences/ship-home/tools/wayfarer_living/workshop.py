# SPDX-License-Identifier: GPL-3.0-or-later
"""Continuous port-side casing. Coordinates are in Machinery.workshop_back."""
from sewing import *

BLUE, SHADE, JADE = "20494b", "101f24", "83e4ca"
STEEL, IRON, DRAB = "a4b7b4", "526166", "718461"


def local(x,z):
    """Convert the galley and individual machines into the shared frame."""
    dx,dz=x+4.88,z-1.35
    return dx*cos(1.74)-dz*sin(1.74),dx*sin(1.74)+dz*cos(1.74)


def cook(x,z):
    return local(-4.11+.76*(cos(2.22)*x+sin(2.22)*z),
                 3.34+.76*(-sin(2.22)*x+cos(2.22)*z))


def front(points,height):
    """A smooth run through the two inner corners, including the booth end."""
    result=[]
    p=[(x,height,z) for x,z in points]
    def section(a,b):
        segments=max(1,round(9*length(sub(b,a))))
        for i in range(segments):
            result.append(mix(a,b,i/segments))
    at=p[0]
    for i in range(1,len(p)-1):
        pivot=p[i]
        d=min(.179,.29*length(sub(pivot,at)),.27*length(sub(p[i+1],pivot)))
        left=madd(pivot,norm(sub(at,pivot)),d)
        right=madd(pivot,norm(sub(p[i+1],pivot)),d)
        section(at,left)
        for j in range(8):
            t=j/8
            result.append(mix(mix(left,pivot,t),mix(pivot,right,t),t))
        at=right
    section(at,p[-1])
    result.append(p[-1])
    return result


def cornice(points,low,high,depth,c,mat,lip=.014):
    line=front(points,0)
    profile=[(.0,-depth,0,-1),(.0,-lip,0,-1),(.293*lip,-.293*lip,.71,-.71),
             (lip,0,1,0),(high-low-lip,0,1,0),(high-low-.293*lip,-.293*lip,.71,.71),
             (high-low,-lip,0,1),(high-low,-depth,0,1)]
    m=meshes[mat]
    run=0.
    last=[]
    for i,point in enumerate(line):
        if i:run+=length(sub(point,line[i-1]))
        forward=norm(sub(line[min(i+1,len(line)-1)],line[max(i-1,0)]))
        out=cross(forward,Y)
        row=[]
        for y,z,nz,ny in profile:
            n=add(scale(out,nz),scale(Y,ny))
            row.append(m.vertex(add(point,(0,low+y,z)),n,c,.62*run,.71*(y+z)))
        if last:m.connect(last,row)
        if i in [0,len(line)-1]:
            cap=[m.vertex(add(point,(0,low+y,z)),scale(forward,1 if i else -1),c,y,z)
                 for y,z,_,_ in profile]
            for k in range(2,len(cap)):m.tri(cap[0],cap[k-1],cap[k])
        last=row


def continuity():
    # One rail, two softened bends. The ends meet the lift-side return and
    # the passenger window bay. No change to the old collision envelopes.
    top=[cook(-1,.27),(-1.3,.30),(1.30,.30),(2.344,-.149)]
    cornice(top,2.136,2.22,.41,WALNUT,WOOD,.016)
    cornice(top,2.071,2.139,.405,BLUE,ENAMEL,.011)
    tube(front(top,2.156),.0065,GOLD,ALLOY,6)
    tube(front(top,2.201),.004,BLOND,WOOD,5)
    base=[cook(-1,.27),cook(-.89,.379),(-1.33,.376),(1.265,.371),(2.34,-.159)]
    cornice(base,-.019,.089,.412,"374848",ENAMEL,.01)
    toe=[(x,z+.008) for x,z in base]
    cornice(toe,-.014,.032,.392,EARTH,WOOD,.006)
    tube(front(base,.069),.006,BRASS,ALLOY,7)
    tube(front(toe,.025),.004,GOLD,ALLOY,7)
    # Align the two walnut work surfaces at .70 m. The port end rises by
    # only the thickness of its inlaid edge before the hopper pedestal.
    edge=[cook(-.843,.526),cook(.798,.526),(-1.157,.354),(1.26,.354)]
    cornice(edge,.641,.699,.157,WALNUT,WOOD,.009)
    tube(front(edge,.661),.004,GOLD,ALLOY,6)
    # Load-bearing jamb between galley and mill. Its upper shoulder eases
    # into the shared canopy.
    with place((-1.306,0,.251),yaw(.232)):
        facing((0,1.076,-.274),(.185,2.093,.72),BLUE,ENAMEL,.078,.021)
        facing((0,1.381,.043),(.137,1.302,.084),PETROL,ENAMEL,.062,.018)
        for s in [-1,1]:
            x=.061*s
            tube([(x,.735,.09),(x,1.953,.09),(x+.014*s,2.032,.079)],
                 .0065,NICKEL,ALLOY,8)
        facing((0,2.044,.043),(.189,.145,.088),BLUE,ENAMEL,.038,.009)
        facing((0,.362,.104),(.132,.578,.049),BLUE,ENAMEL,.024,.008)
        for y in [.14,.584,.831,1.936]:
            z=.126 if y<.64 else .086
            cyl((0,y,z),(0,y,z+.011),.013,GOLD,ALLOY,10)
    # The curved return behind the last bench closes the side between the
    # worktop and the window wall and carries a slim air-return grille.
    with place((1.818,0,.051),yaw(.408)):
        facing((0,1.057,-.21),(1.202,2.14,.298),NAVY,ENAMEL,.084,.014)
        facing((0,1.063,-.044),(1.167,2.052,.063),BLUE,ENAMEL,.042,.017)
        frame((0,1.083,-.009),(1.093,1.946),.055,.009,BRASS)
        facing((0,.974,-.011),(.961,1.541,.028),NAVY,ENAMEL,.062,.007)
        for j in range(11):
            x=(j-5)*.081
            facing((x,.975,.007),(.046,1.456,.041),WALNUT,WOOD,.021,.007,3)
        vent((0,1.89,-.003),.746,.177,5)
        for s in [-1,1]:
            cyl((.474*s,1.682,.004),(.474*s,1.682,.014),.011,NICKEL,ALLOY,8)
    with place((1.272,0,.279),yaw(.168)):
        facing((0,1.073,-.016),(.14,2.057,.188),PETROL,ENAMEL,.062,.015)
        tube([(0,.718,.091),(0,1.968,.091),(-.005,2.015,.082)],.008,BRASS,ALLOY,7)
        facing((0,2.044,.007),(.174,.128,.152),BLUE,ENAMEL,.038,.009)


def vent(p,w,h,n):
    with place(p):
        facing(O,(w,h,.024),SHADE,ENAMEL,min(.041,h*.31),.008)
        frame((0,0,.011),(w-.006,h-.003),min(.039,h*.31),.006,BRASS)
        for j in range(n):
            y=(j-(n-1)*.5)*h/(n+1)
            facing((0,y,.012),(w-.058,h*.39/(n+1),.012),IRON,ALLOY,.008,.004,2)


def wall():
    # The load-bearing back closes the old supply hoses behind both cases.
    box((0,1.033,-.532),(2.571,2.065,.265),NAVY,ENAMEL,.026)
    drawer((0,1.301,-.382),(2.467,1.409,.061),BLUE,ENAMEL,.108,.014,19)
    for s in [-1,1]:
        facing((s*1.246,1.064,-.051),(.106,2.066,.666),NAVY,ENAMEL,.046,.015)
        facing((s*1.201,1.318,-.037),(.024,1.216,.57),WALNUT,WOOD,.011,.008)
        box((s*1.154,1.293,-.346),(.011,1.13,.008),BRASS,ALLOY,.003)
    rounded((0,1.985,-.062),(2.513,.214,.707),NAVY,ENAMEL,.041,.012)
    casing=(0,1.315,.231)
    casting(casing,(2.546,1.537,.111),(2.372,1.371,.128),.174,.016,BLUE,ENAMEL)
    frame((0,1.315,.284),(2.394,1.394),.141,.008,NICKEL)
    drawer((0,1.994,.275),(2.396,.183,.037),BLUE,ENAMEL,.044,.012,13)
    cyl((-1.138,1.956,.297),(1.138,1.956,.297),.006,BRASS,ALLOY,8)
    for x in [-1.123,-.34,.34,1.123]:
        cyl((x,2.003,.29),(x,2.003,.307),.013,GOLD,ALLOY,9)
    # Two warm diffusers in front of the existing overhead work light.
    for x in [-.684,.684]:
        rounded((x,1.879,.195),(.716,.041,.255),BRASS,ALLOY,.053,.014)
        rounded((x,1.857,.206),(.617,.012,.159),GLOW,LIGHT,.058,.004)
    # Matching turned sockets secure the ruler and three calipers.
    facing((-.621,1.648,-.314),(.889,.107,.09),IRON,ALLOY,.025,.009)
    for i,x in enumerate([-.894,-.614,-.342]):
        with place((x,1.706,-.258)):
            cyl((-.021,-.046,-.031),(-.021,-.046,.011),.027,BRASS,ALLOY,10)
            d=.341-i*.017
            box((-.021,-d*.5,0),(.018,d,.024),NICKEL,ALLOY,.004)
            box((0,-.037,.012),(.193,.019,.032),NICKEL,ALLOY,.003)
            box((0,-.113,.021),(.164,.018,.028),NICKEL,ALLOY,.003)
            box((-.022,-.113,.018),(.057,.044,.035),STEEL,ALLOY,.005)
            for j in range(11):
                y=-.154-j*.013
                box((-.017,y,.013),(.013 if j%3 else .021,.002,.002),NAVY,PLAIN,0)
            for s in (-1,1):
                for a,b in [(.094,-.059),(.076,-.089)]:
                    box((a*s,b,.017),(.012,.041,.022),NICKEL,ALLOY,.002)
            cyl((0,-.11,.026),(0,-.11,.048),.011,GOLD,ALLOY,8)
    vent((.605,1.667,-.342),.932,.197,5)


def deck():
    # Existing two status strips, reader bays and output handles are mounted
    # on the real machine axes below. The sage front joins the galley base.
    rounded((0,.356,-.033),(2.576,.608,.634),DRAB,ENAMEL,.047,.018)
    for x in [-1.134,0,1.134]:
        central=x==0
        w=.201 if central else .209
        z=.316 if central else .312
        drawer((x,.359,z),(w,.528,.047),SAGE,ENAMEL,.034,.011)
        if central:vent((0,.387,z+.028),.154,.279,7)
        else:knob(x,.528,z+.02,.71)
    # A shallow lip clears the refinery sign and both actual chip readers,
    # including from a standing player's steep angle of approach.
    counter((0,.668,-.041),(2.583,.085,.784),WALNUT,WOOD,.069,.014,19)
    frame((0,.699,-.041),(2.563,.774),.059,.005,BRASS,ALLOY,7,Y)


def hopper():
    # The original drawer, chip reader and changing REFINERY text need their
    # own depths. Keep their front faces free of the continuous countertop.
    drawer((0,.363,.308),(.866,.591,.048),SAGE,ENAMEL,.058,.014)
    facing((0,.404,.325),(.757,.481,.025),PETROL,ENAMEL,.066,.009)
    facing((0,.518,.342),(.696,.256,.018),SHADE,ENAMEL,.041,.007)
    frame((0,.403,.344),(.748,.479),.056,.007,BRASS)
    facing((0,.286,.37),(.418,.148,.089),STEEL,ALLOY,.035,.011)
    facing((0,.288,.416),(.368,.112,.014),IVORY,ENAMEL,.022,.005)
    handle((0,.297,.422),.221,NICKEL,.008)
    vent((0,.134,.339),.606,.071,2)
    # Compact rolled mill enclosing the existing feed throat.
    with place((-.11,.71,-.05)):
        rounded((0,.046,0),(.709,.092,.638),BLUE,ENAMEL,.075,.021)
        frame((0,.081,0),(.702,.637),.079,.009,BRASS,ALLOY,5,Y)
        turn(O,[(.071,.166),(.084,.182),(.098,.174),(.112,.152),(.134,.16),
                (.281,.286),(.293,.292),(.311,.286)],NICKEL,ALLOY,28)
        for y,r in [(.103,.17),(.129,.158),(.265,.277),(.304,.293)]:
            hoop((0,y,0),r,.007,BRASS,ALLOY,27,6)
        cyl((0,.309,0),(0,.317,0),.273,SHADE,ENAMEL,28)
        for i in range(5):
            x=(i-2)*.085
            h=(.243*.243-x*x)**.5
            cyl((x,.321,-h),(x,.321,h),.0085,BRASS,ALLOY,8)
        turn(O,[(.31,.294),(.338,.291),(.38,.275),(.416,.246),(.451,.204),
                (.476,.148),(.493,.083),(.496,.029)],"adc8be",GLASS,28)
        hoop((0,.334,0),.291,.007,NICKEL,ALLOY,27,6)
        tube([(-.086,.480,0),(-.086,.52,0),(-.069,.539,0),(.069,.539,0),
              (.086,.52,0),(.086,.480,0)],.012,NICKEL,ALLOY,9)
        for side in (-1,1):
            x=.191*side
            z=.222
            facing((x,.307,z),(.043,.087,.021),BRASS,ALLOY,.013,.007,3)
            facing((x,.296,z+.013),(.024,.041,.012),NICKEL,ALLOY,.008,.004,2)
    turn((.27,.717,-.17),[(0,.077),(.016,.086),(.027,.078),(.356,.067),(.396,.055)],
         PETROL,ENAMEL,18)
    for y in (.766,1.055):
        hoop((.27,y,-.17),.071,.008,NICKEL,ALLOY,16,6)
    tube([(.27,1.066,-.17),(.27,1.176,-.17),(.247,1.204,-.17),
          (.167,1.204,-.17),(.138,1.176,-.17),(.138,1.104,-.17)],.017,COPPER,ALLOY,10)


def hood():
    # The tool head sweeps ±.38 and reaches y=1.565. The whole safety
    # enclosure stays outside this path and below the rear job readout.
    def arch(u):
        x=(u*2-1)*.613
        r=max(0.,abs(x)-.464)
        top=1.464+max(0.,.149*.149-r*r)**.5
        return x,top
    def front_glass(u,v):
        x,top=arch(u)
        return x,.956+v*(top-.956),.377-.021*(2*u-1)**4-.009*v*v
    def vault(u,v):
        x,y=arch(u)
        return x,y,-.323+v*(.691-.021*(2*u-1)**4)
    quilt(48,9,front_glass,"bdd5de",GLASS)
    quilt(48,8,vault,"bed4d1",GLASS,False)
    for s in (-1,1):
        def side(u,v):
            return s*.613,.956+.508*v,-.323+u*(.679-.009*v*v)
        quilt(5,7,side,"b6d4d8",GLASS,s<0)
        for z in [0,.991]:
            tube([side(z,i/10) for i in range(11)],.006,NICKEL,ALLOY,6)
    tube([vault(i/48,.014) for i in range(49)],.007,NICKEL,ALLOY,6)
    for k in [0,45]:
        tube([vault(i/48,.979) for i in range(k,k+4)],.005,NICKEL,ALLOY,6)
    tube([front_glass(i/20,0) for i in range(21)],.008,BRASS,ALLOY,6)


def fabricator():
    # Preserve the status strip, heater fins and short physical chip socket.
    drawer((0,.448,.347),(1.094,.733,.052),BLUE,ENAMEL,.058,.014)
    frame((0,.456,.376),(1.053,.691),.088,.006,BRASS)
    for i in range(5):
        x=-.40+i*.068
        facing((x,.393,.382),(.036,.273,.023),SHADE,ENAMEL,.013,.005,3)
        box((x,.39,.391),(.022,.209,.014),BRASS,ALLOY,.005)
    facing((.12,.51,.383),(.406,.293,.028),PETROL,ENAMEL,.062,.007)
    frame((.12,.51,.402),(.424,.308),.063,.006,BRASS)
    for i in range(4):
        facing((.13,.59-.049*i,.402),(.27-.033*i,.014,.009),JADE,LIT if not i else POT,.006,.002,3)
    facing((.19,.237,.381),(.37,.144,.022),SHADE,ENAMEL,.029,.005)
    facing((0,.742,.384),(.831,.117,.044),SHADE,ENAMEL,.031,.009)
    facing((-.12,.754,.409),(.42,.029,.008),JADE,LIT,.013,.003,3)
    for x in [.18,.25,.32]:
        box((x,.749,.412),(.026,.04,.009),GOLD,ALLOY,.004)
    # The support stage and rods remain in the old tool-head coordinates.
    rounded((0,.925,0),(1.325,.091,.822),PETROL,ENAMEL,.091,.021)
    rounded((0,.949,0),(1.298,.029,.805),IRON,ALLOY,.083,.011)
    frame((0,.953,0),(1.296,.8),.083,.009,NICKEL,ALLOY,7,Y)
    turn(O,[(.945,.366),(.961,.371),(.968,.352),(.973,.315)],SHADE,ENAMEL,33)
    hoop((0,.975,0),.3,.012,JADE,LIGHT,35,7)
    hoop((0,.974,0),.351,.004,NICKEL,ALLOY,32,6)
    for s in (-1,1):
        x=.523*s
        facing((x,1.277,-.278),(.078,.687,.083),IRON,ALLOY,.029,.012)
        box((x,1.512,-.171),(.062,.124,.247),BLUE,ENAMEL,.014)
        facing((x,1.513,-.073),(.096,.166,.052),PETROL,ENAMEL,.03,.007)
        for y in [1.476,1.548]:
            cyl((x,y,-.045),(x,y,-.027),.011,GOLD,ALLOY,8)
        for z in [-.337,.333]:
            cyl((x,.967,z),(x,.982,z),.017,BRASS,ALLOY,10)
    for y in [1.474,1.546]:
        cyl((-.526,y,-.065),(.526,y,-.065),.013,NICKEL,ALLOY,11)
    # The current job label is drawn by Machinery at (0,1.66,-.236).
    frame((0,1.662,-.253),(1.058,.187),.037,.009,NICKEL)
    box((0,1.666,-.289),(1.116,.242,.053),BLUE,ENAMEL,.018)
    hood()


@fixed_seed(31308)
def build():
    continuity()
    wall()
    deck()
    x,z=local(-4.78,1.94)
    with place((x,0,z)):
        hopper()
    x,z=local(-4.98,.76)
    with place((x,0,z),((.79,0,0),(0,.79,0),(0,0,.79))):
        fabricator()
