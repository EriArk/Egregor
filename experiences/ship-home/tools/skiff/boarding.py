# SPDX-License-Identifier: GPL-3.0-or-later
"""A common three-point saddle, two working airlocks and eight cabin lights."""
from rib import *


def capture(origin,axis,group):
    # The final disc has a .385 m inscribed radius. All guide metal, including
    # the studs, lies behind its plane, even when the pad is fully illuminated.
    with f.place(origin,f.basis(axis)):
        f.turn(f.O,[(-.37,.48),(-.27,.597),(-.156,.59),(-.069,.525),
                    (-.066,.422),(-.09,.39)],GUN,IRON,24)
        f.hoop((0,-.195,0),.588,.026,COPPER,BRASS,24,6)
        f.hoop((0,-.085,0),.522,.023,SALT,CERAMIC,24,5)
        f.hoop((0,-.067,0),.462,.026,AQUA,group+SIGNAL,24,6)
        f.turn(f.O,[(-.107,.406),(-.031,.411),(-.012,.399),(.0,.389)],GUN,group+PAD,24)
        for i in range(8):
            with f.place(f.O,f.yaw(i*pi/4)):
                f.box((.55,-.154,0),(.164,.218,.131),BRONZE,BRASS,.033)
                f.box((.559,-.048,0),(.078,.018,.074),BELL,BRASS,.007)
                f.box((.604,-.175,0),(.064,.119,.067),AMBER,group+SIGNAL,.009)
        # Raised dots behind the face echo the physical signal banks.
        for j in range((group-PORT)//16+1):
            a = pi*.36+j*.16
            p = (.534*cos(a),-.078,.534*sin(a))
            disc(p,f.Y,.028,.024,WHITE,group+SIGNAL,7)


def shoulders():
    f.rounded((0,1.438,0),(1.62,.41,1.64),SEAM,IRON,.45,.096,3)
    f.turn(f.O,[(1.39,.685),(1.536,.753),(1.67,.652),(1.692,.553)],SALT,CERAMIC,24)
    f.hoop((0,1.602,0),.699,.039,BELL,BRASS,24,5)
    capture((0,2.,0),f.Y,UPPER)
    for s in SIDES:
        p = (s*3.60,0,.70)
        axis = (s,0,0)
        lathe(p,axis,[(-2.23,.663),(-1.784,.806),(-1.341,.769),
                      (-1.106,.614),(-.55,.463),(-.261,.469)],STEEL,IRON,18)
        lathe(p,axis,[(-1.898,.784),(-1.627,.839),(-1.261,.731),
                      (-1.183,.669)],SALT,ENAMEL,18)
        for dz in (-1,1):
            # Twin telescopic braces carry compression back to the keel.
            a,b = (s*1.346,-.625,.70+dz*.881),(s*3.18,-.184,.70+dz*.302)
            f.cyl(a,b,.098,SILVER,IRON,8)
            f.cyl(a,f.mix(a,b,.66),.134,GUN,IRON,10)
            f.cyl(f.mix(a,b,.56),f.mix(a,b,.661),.146,COPPER,BRASS,10)
            rail([(s*1.595,.392,.70+dz*.35),(s*2.173,.619,.70+dz*.492),
                  (s*2.784,.413,.70+dz*.282),(s*3.29,.219,.70+dz*.282)],
                 .046,BELL,BRASS)
        ring((s*2.433,0,.70),axis,.628,.042,COPPER,BRASS,16)
        for j in range(4):
            ring((s*(2.776+j*.13),0,.70),axis,.548-.021*j,.032,GUN,RUBBER,16,5)
        capture(p,axis,PORT if s<0 else STARBOARD)


def salon(s):
    # Header and stanchions land on the pressure shell. Portholes are at
    # sitting height above the lock sill. Each lamp has its own dark reveal.
    axis = (s,0,0)
    with f.place((s*1.518,.93,.256),f.roll(s*pi/2)):
        f.rounded(f.O,(.846,.601,2.898),SEAM,IRON,.29,.064,3)
    for y in (.594,1.281):
        rail([(s*1.58,y,-1.147),(s*1.754,y,-1.041),(s*1.819,y,-.87),
              (s*1.819,y,1.404),(s*1.733,y,1.603),(s*1.516,y,1.662)],.049,SALT,CERAMIC)
    for j in range(4):
        p = (s*1.811,.963,-.735+.655*j)
        portlight(p,axis,.287,True,BRONZE if j%2 else COPPER,sides=16)
        f.box((s*1.852,1.239,p[2]),(.099,.065,.331),BELL,BRASS,.022)
    for z in (-1.017,1.602):
        f.box((s*1.753,.93,z),(.169,.682,.092),SALT,ENAMEL,.031)


HATCH = -2.35
PIVOT = (2.584,-.912)
JOINT = (2.637,-.056)


def ramp(s):
    # A 106 mm book fold keeps the two tread faces apart in the pocket.
    # Hinge axes follow Z. Shader angles match the travel in ferry.gd.
    z = HATCH
    for part,x,y,length in ((BRIDGE,2.584,-.484,.846),(TOE,2.69,-.455,.776)):
        f.box((s*x,y,z),(.079,length,1.364),GUN,part+IRON,.026)
        for dz in (-.665,.665):
            f.box((s*x,y,z+dz),(.088,length+.01,.083),SALT,part+CERAMIC,.019)
        for j in range(5):
            yy = y+(j-2)*length/5.
            f.box((s*(x+(-.042 if part==BRIDGE else .042)),yy,z),
                  (.025,.102,1.21),STEEL if part==BRIDGE else SILVER,part+IRON,.009)
            for dz in (-.546,.546):
                f.box((s*(x+(-.055 if part==BRIDGE else .055)),yy,z+dz),
                      (.009,.06,.108),AMBER,part+LIGHT,.003)
    for depth in (-.601,-.272,.0,.272,.601):
        for (x,y),group in ((PIVOT,0),(JOINT,BRIDGE)):
            disc((s*x,y,z+depth-.069),f.Z,.066,.138,COPPER,group+BRASS,10)
    for dz in (-.68,.68):
        f.cyl((s*2.343,-.971,z+dz),(s*2.589,-.915,z+dz),.063,GUN,IRON,9)
    f.box((s*2.695,-.847,z),(.083,.063,1.377),BELL,TOE+BRASS,.015)


def vestibule(s):
    axis = (s,0,0)
    z = HATCH
    # Recessed airlock, .60 m from the inner door to the outer seal.
    with f.place((s*1.473,.045,z),f.roll(s*pi/2)):
        f.rounded(f.O,(2.476,.792,2.037),GUN,IRON,.231,.076,3)
    f.box((s*1.874,.026,z),(.034,1.97,1.581),INK,DEEP,.012)
    for dz in (-.315,.315):
        f.box((s*1.907,.021,z+dz),(.051,1.886,.601),TEAL,IRON,.02)
        f.box((s*1.936,.263,z+dz),(.017,.95,.418),AMBER,LOUNGE,.005)
        f.box((s*1.946,.551,z+dz),(.016,.038,.471),GUN,IRON,.006)
        f.box((s*1.946,-.273,z+dz),(.028,.057,.533),BELL,BRASS,.014)
        f.box((s*1.942,-.801,z+dz),(.037,.197,.554),STEEL,IRON,.011)
        for i in range(3):
            f.box((s*1.949,-.613,z+dz+(i-1)*.119),(.044,.046,.076),AQUA,WORKLIGHT+LIGHT,.009)
    for dz in (-.802,.802):
        f.box((s*2.036,.066,z+dz),(.481,2.278,.199),SALT,CERAMIC,.068)
        f.box((s*2.217,.01,z+dz),(.146,2.261,.227),SILVER,IRON,.043)
        f.box((s*2.572,.058,z+dz),(.089,2.168,.124),INK,RUBBER,.026)
        f.box((s*2.619,.195,z+dz),(.032,1.268,.047),AMBER,WORKLIGHT+LIGHT,.011)
        a = z+dz*.84
        rail([(s*1.985,.397,z+dz*.936),(s*2.124,.371,a),
              (s*2.147,-.364,a),(s*1.985,-.403,z+dz*.936)],.027,BELL,BRASS)
    f.box((s*2.168,-.996,z),(.935,.165,1.808),GUN,IRON,.044)
    for i in range(6):
        f.box((s*(1.931+.098*i),-.902,z),(.056,.021,1.36),SILVER,IRON,.009)
    f.box((s*2.091,1.118,z),(.955,.209,1.941),SALT,ENAMEL,.061)
    f.box((s*2.39,1.172,z),(.411,.198,1.79),INK,IRON,.063)
    f.box((s*2.605,1.181,z),(.059,.093,1.435),BELL,WORKLIGHT+LIGHT,.023)
    # Header track carries each leaf through its entire stroke.
    f.box((s*2.37,1.034,z),(.191,.093,2.87),GUN,IRON,.023)
    f.box((s*2.466,1.063,z),(.036,.05,2.873),COPPER,BRASS,.014)
    for sign in SIDES:
        zz = z+sign*.35
        f.box((s*2.371,.06,zz),(.13,1.898,.692),SALT,DOORS+ENAMEL,.038)
        f.box((s*2.441,.064,zz),(.03,1.824,.554),TEAL,DOORS+STRIPE,.011)
        portlight((s*2.453,.559,zz),axis,.201,False,BELL,DOORS)
        f.box((s*2.451,.018,z+sign*.039),(.064,1.728,.071),GUN,DOORS+RUBBER,.014)
        for h in (-.56,-.393,-.226):
            f.box((s*2.461,h,zz),(.034,.084,.485),SALT,DOORS+CERAMIC,.009)
        for h in (.028,.813):
            f.box((s*2.462,h,zz),(.036,.053,.428),BELL,DOORS+BRASS,.013)
    ramp(s)


def fittings():
    shoulders()
    for s in SIDES:
        salon(s)
        vestibule(s)
