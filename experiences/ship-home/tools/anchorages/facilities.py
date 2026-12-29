# SPDX-License-Identifier: GPL-3.0-or-later
"""Industrial heat exchangers and a hydrophone lab reuse the same roof flange."""
from joinery import *


def impeller(radius, vanes, c):
    # Radial turbine with a pitched blade seated in both bearing and outer rim.
    r=radius
    for i in range(vanes):
        with place(O,roll(i*tau/vanes)):
            with place((0,.61*r,0),yaw(-.52)):
                box(O,(r*.192,r*.677,r*.063),c,ALLOY,r*.022)
    disc((0,0,.107*r),r*.304,STEEL,ALLOY,r*.267,20)
    disc((0,0,.136*r),r*.214,COPPER,ALLOY,r*.062,16)
    disc((0,0,.173*r),r*.142,LAMP,LIGHT,r*.055,12)


def chimney():
    turn(O,[(-9.133,1.493),(-8.934,1.868),(-7.249,2.482),(-6.592,2.635),
            (-6.12,3.212),(-5.909,3.37),(2.806,3.396),(3.229,3.07),
            (3.924,2.933),(4.109,2.713)],STEEL,ALLOY,16)
    for y,r,c,mat in ((-8.984,1.787,CINDER,LIGHT),(-7.072,2.616,GOLD,ALLOY),
                      (-6.44,2.876,GLAZE,COAT),(-3.986,3.396,COPPER,ALLOY),
                      (-1.676,3.418,GLAZE,COAT),(1.791,3.518,COPPER,ALLOY),
                      (2.703,3.514,GLAZE,COAT),(3.84,3.117,GOLD,ALLOY)):
        band(r,y,.224,.367,c,mat,24)
    for i in range(8):
        with place(O,yaw(i*tau/8)):
            for y,h in ((-2.789,1.813),(.018,2.769),(2.274,.727)):
                box((0,y,3.291),(2.559,h,.358),GLAZE,COAT,.087)
                box((0,y,3.502),(1.923,h*.724,.155),INK,ENAMEL,.049)
                for j in range(6):
                    box(((j-2.5)*.272,y,3.587),(.128,h*.606,.041),CINDER if y>2 else STEEL,
                        LIGHT if y>2 else ALLOY,0)
            pipe([(0,-4.195,3.044),(0,-4.365,3.698),(0,-4.665,3.776),
                  (0,-5.984,3.776),(0,-6.344,3.387),(0,-6.442,2.57)],.142)
    with place((0,4.051,0),pitch(-pi*.5)):
        disc(O,2.691,INK,ALLOY,.235,32)
        with place(O,pitch(pi*.5)):
            band(2.698,0,.313,.426,BRONZE,ALLOY)
            band(2.508,.062,.096,.078,CINDER,LIGHT)
        impeller(2.595,18,SILVER)


def furnaces():
    for s in SIDES:
        with place((14*s,0,2)):chimney()
        # Two banks of coolant fins feed a pair of protected return lines.
        with place((s*9.817,-2.19,22.311)):
            for y in (-1.497,.602):
                truss((s*-6.,y,0),(s*4.219,y,0),.91,.15,6)
            for edge in SIDES:
                pipe([(-s*6.3,-.403,edge*1.461),(-s*5.34,1.78,edge*1.461),
                      (s*3.17,1.78,edge*1.461),(s*3.759,1.44,edge*1.461),
                      (s*3.985,-1.884,edge*1.461),(-s*5.847,-1.884,edge*1.461)],.217)
            for k in range(11):
                x=s*(k-5)*.712
                panel((x,.056,0),(.192,3.229,3.24),STEEL,ALLOY,.067)
                for edge in SIDES:
                    box((x,-.08,edge*1.627),(.151,2.899,.119),CINDER,LIT,.024)
        for z in (15.,18.24,21.48):
            with place((s*2.273,3.211,z)):
                rounded((0,.435,0),(2.851,1.437,3.041),GLAZE,COAT,.368,.167,3)
                turn(O,[(.94,1.24),(1.587,1.137),(2.4,1.074),(2.583,1.33),(3.615,1.329)],INK,ALLOY,16)
                for y in (1.419,1.884,2.198,2.607,3.526):
                    band(1.227,y,.26,.171,STEEL if y!=3.526 else GOLD,ALLOY,20)
                for i in range(12):
                    with place(O,yaw(i*tau/12)):
                        box((0,3.073,1.317),(.38,.565,.161),CINDER,LIGHT,.046)
                with place((0,3.586,0),pitch(-pi*.5)):
                    impeller(1.271,12,SILVER)
        # Rear-to-front headers are connected to the aft transfer cradle.
        for h in (0,.516):
            x=s*(.615-h*.638)
            pipe([(x,3.103,13.243),(x,4.678+h,13.406),(x,5.123+h,13.876),
                  (x,5.266+h,14.431),(x,5.266+h,23.838),(x,5.064+h,24.558),
                  (x,4.56+h,25.057),(x,3.027,25.057)],.172,COPPER if h else SILVER)
    with place((0,3.298,8.411),yaw(pi)):
        disc(O,.616,STEEL,ALLOY,.277,24)
        disc((0,0,.048),.553,INK,ENAMEL,.091,24)
        with place((0,0,.076)):impeller(.521,12,GOLD)


def forge_roof():
    # Ribbed steel ceiling. Parallel runs end in the vertical service ducts.
    for j in range(8):
        z=13.4825+j*.965
        table((0,3.287,z),(5.848,.253,.97),STEEL,ALLOY,.126,.041)
        for s in SIDES:
            panel((s*1.249,3.167,z),(2.228,.143,.824),GLAZE,COAT,.044)
            for row in range(5):
                box((s*(.536+row*.321),3.082,z),(.092,.031,.694),INK,ALLOY,0)
    for j in range(5):
        z=13+j*1.93
        for s in SIDES:
            beam((s*3.873,2.07,z),(s*2.881,3.066,z),.19,.214,GOLD,ALLOY,.041)
            box((s*1.456,3.006,z),(2.988,.188,.216),STEEL,ALLOY,.028)
            box((s*1.446,2.909,z),(2.428,.051,.132),LAMP,LIGHT)
    for s in SIDES:
        for i in range(3):
            x=s*(2.395+i*.194)
            pipe([(x,2.406,13.14),(x,2.788,13.374),(x,2.911,13.67),
                  (x,2.911,19.927),(x,2.579,20.395)],.079,COPPER if i%2 else SILVER)


def dish(r, side):
    """Parabolic receiver with radial ribs, collector and tripod focal mount."""
    turn(O,[(.083*(i/7.)**2*r,.996*r*i/7.) for i in range(8)],SILVER,ALLOY,36,False)
    for i in range(18):
        with place(O,yaw(i*tau/18)):
            tube([(0,-.039+.083*(k/6.)**2*r,r*k/6.) for k in range(7)],.058,COPPER,ALLOY,6)
            if i%3==0:
                beam((0,.054*r,.811*r),(0,.457*r,0),.088,.109,STEEL,ALLOY,.019)
    for k in (.32,.57,.84,1.):
        band(r*k,.083*k*k*r,.092 if k<1 else .192,.129,
             GOLD if k<1 else SOUNDING,ALLOY if k<1 else LIGHT,36)
    turn(O,[(-.693,r*.12),(-.524,r*.179),(.058,r*.297),(.18,r*.197)],GLAZE,COAT,18)
    cyl((0,.16,0),(0,r*.5,0),.126,BRONZE,ALLOY)
    jewel((0,r*.5,0),r*.131,r*.296,SOUNDING if side>0 else ICE)
    cyl((0,-.729,0),(0,-.17,0),.624,STEEL,ALLOY)


def sounders():
    # The smaller survey antenna points forwards and the deeper receiver
    # points to port. Both are centred on the original x=±10.5, z=20 array.
    for s in SIDES:
        x=10.5*s
        truss((3.544*s,-1.284,20),(x,-1.284,20),1.484,.196,5)
        truss((3.262*s,-1.138,25),(x,-1.24,20),1.139,.147,6)
        for dz in (-1.39,1.39):
            truss((3.638*s,-1.004,20+dz),(x,-1.004,20+dz),.592,.132,5)
        with place((x,0,20)):
            turn(O,[(-6.249,.218),(-4.22,.554),(-3.247,.723),(-2.154,1.271),
                    (-1.522,1.609),(-.597,2.201),(.071,2.061),(.467,1.626)],GLAZE,COAT,24)
            for y,r in ((-4.451,.51),(-2.651,1.137),(-.354,2.21),(.313,1.81)):
                band(r,y,.217,.174,GOLD,ALLOY,24)
            for k in range(4):
                with place(O,yaw(k*pi*.5)):
                    beam((0,.241,1.52),(0,5.427,.547),.242,.231,PEARL,ENAMEL,.039)
            for z in (-.684,.684):
                beam((0,4.874,z),(0,7.386,z),.266,.235,STEEL,ALLOY,.048)
            turn(O,[(.336,1.071),(1.56,.893),(4.792,.627),(5.369,.778),(5.734,.439)],NAVY,ALLOY,18)
            for y in (.841,1.217,3.766,4.064,4.361,5.32):
                band(.83 if y>3 else 1.013,y,.149,.103,SOUNDING,LIGHT,20)
            cyl((0,7.094,-.946),(0,7.094,.946),.506,COPPER,ALLOY,18)
            with place((0,7.627,0),roll(-s*.741)):
                with place(O,pitch(-.624 if s>0 else -.144)):
                    dish(3.746 if s>0 else 4.506,s)
        # Tapered sampling pipes and ballast below the pressure casing.
        for k in range(3):
            with place((s*(3.68+k*.756),-2.086,23.481)):
                drop=6.-k*1.176
                turn(O,[(-drop-.133,.133),(-drop,.262),(-.84,.311),(-.32,.347),(.99,.349)],
                     GOLD if k%2 else STEEL,ALLOY,10)
                for y in (-drop+.541,-drop+1.151,-drop+1.72):
                    band(.303,y,.085,.147,SOUNDING,LIT,12)
    with place((0,3.376,8.443),yaw(pi)):
        disc(O,.689,BRONZE,ALLOY,.279,32)
        instrument((0,0,.042),.641,SOUNDING,-.624)
    with place((0,3.129,23.65)):
        turn(O,[(0,2.476),(.418,2.565),(.685,2.143)],GLAZE,COAT,24)
        band(2.552,.396,.111,.119,GOLD,ALLOY,24)
        turn(O,[(.574+2.082*sin(i*pi/16),2.193*cos(i*pi/16)) for i in range(9)],IVORY,ENAMEL,24)
        for i in range(12):
            with place(O,yaw(i*tau/12)):
                tube([(0,.574+2.082*sin(j*pi/16),2.194*cos(j*pi/16)) for j in range(9)],
                     .049,COPPER,ALLOY,6)
        turn((0,2.624,0),[(0,.311),(.109,.28),(.419,.082),(1.701,.028)],GOLD,ALLOY,12)
        jewel((0,4.216,0),.159,.575,ICE)


def acoustic_roof():
    # Concentric baffles in the ceiling echo the profiles in the aft lab.
    table((0,3.265,16.86),(5.972,.323,7.77),NAVY,ENAMEL,.097,.017)
    for z in (14.879,18.819):
        with place((0,3.162,z)):
            for j in range(6):
                r=.479+j*.268
                band(r,-.108+j*.031,.161,.27,GLAZE if j%2 else SILVER,COAT if j%2 else ALLOY,28)
                if j%2:band(r,-.242+j*.031,.067,.064,ICE,LIGHT,28)
            turn(O,[(-.407,.127),(-.349,.29),(-.105,.416)],SOUNDING,LIGHT,16)
    for s in SIDES:
        for i in range(7):
            z=13.652+i*1.067
            for j in range(4):
                x=s*(2.091+j*.384)
                h=.541+.268*cos(i*.907+j*.76)
                cyl((x,3.254-h*.413,z),(x,3.254+h,z),.151,PEARL,ENAMEL,10)
                cyl((x,3.254+h,z),(x,3.313+h,z),.159,GOLD,ALLOY,10)
                cyl((x,3.174-h*.413,z),(x,3.254-h*.413,z),.161,LAMP,LIT,10)
