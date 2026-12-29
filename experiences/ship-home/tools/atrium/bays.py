# SPDX-License-Identifier: GPL-3.0-or-later
"""A watch stand, a booth for two, and luggage left in the cloakroom."""
from fittings import *


def bench(p, width):
    with place(p):
        top((0,.102,0),(width-.131,.204,.477),DARKWOOD,WOOD,.107)
        top((0,.213,0),(width,.064,.604),BRASS,ALLOY,.116)
        slab((0,.448,-.256),(width,.644,.146),OAK,WOOD,.133,.018)
        for s in SIDES:
            x = s*(width*.5-.054)
            top((x,.321,.014),(.101,.304,.581),REDWOOD,WOOD,.051)
            top((x,.489,.014),(.114,.048,.594),BRASS,ALLOY,.051)
            rivet((x,.421,.291),.019)
            # Narrow contrast piping on individual suede cushions.
            x = s*(width-.206)*.25
            wide = (width-.237)*.5
            top((x,.292,.067),(wide,.108,.521),WHITE,TRIM,.064,.033)
            with place((x,.557,-.158),pitch(-.119)):
                plate(O,(wide,.429,.134),WHITE,TRIM,.079,.037,2)
                strip((0,0,.071),wide-.098,.346,.046,.009,GOLD)
                for j in range(3):
                    rivet((.191*(j-1),.012,.069),.022,BRONZE)
        for k in range(-3,4):
            box((k*.207,.504,-.332),(.157,.397,.034),REDWOOD,WOOD,.009)


def cafe():
    with place((4.582,0,.774)):
        top((0,.013,0),(2.95,.023,2.979),NAVY,CANVAS,.511)
        with place((0,.027,0),pitch(-pi/2)):
            strip(O,2.817,2.85,.469,.03,BRASS,ALLOY,7)
        for s in SIDES:
            with place((0,0,s*.824),yaw(pi if s>0 else 0.)):
                bench((0,.023,0),1.917)
        # Actual knee room below the table for both seated passengers.
        for x in (-.415,.415):
            turn((x,.021,0),[(0,.177),(.043,.17),(.09,.074),(.361,.052),(.41,.136)],
                 BRASS,ALLOY,10)
        top((0,.458,0),(1.499,.056,.638),EDGE,ALLOY,.162)
        top((0,.497,0),(1.578,.053,.691),OAK,WOOD,.173)
        for s in SIDES:
            cuff((.152*s,.53,s*.182),.104,.012,PEARL,ENAMEL,16)
            tumbler((.152*s,.536,s*.182),WINE if s==1 else OCEAN)
        # Berries, tea buns and a tall insulated flask on the other half.
        cuff((.426,.541,.014),.193,.033,PEARL,ENAMEL,20)
        for j in range(6):
            a = j*tau/6
            x,z = .421+.114*sin(a),.109*cos(a)
            ell((x,.589,z),(.052,.037,.051),RUSSET if j%2 else 'fca845',ENAMEL,8,4)
            for k in range(2):
                box((x+.029*k-.019,.621,z),(.009,.007,.031),MILK,PLAIN,0)
        flask((-.508,.526,.031),.256,.074,FOAM)
        bell_lamp((0,2.024,0),3.492,1.15)
    # Baggage shelf near the lift. Large vented drawers and one strapped bag.
    for s in SIDES:
        with place((4.248*s,0,6.339),yaw(pi)):
            top((0,.23,0),(2.677,.442,.821),DARKWOOD,WOOD,.105)
            top((0,.437,0),(2.783,.089,.832),OAK,WOOD,.116)
            for j in (-1,0,1):
                slab((j*.823,.249,.418),(.771,.239,.043),WHITE,COAT)
                box((j*.823,.263,.47),(.229,.038,.055),EDGE,ALLOY)
            with place((.733,.482,.02),yaw(.045)):
                trunk(O,.721,.476,.449,WINE if s>0 else LAGOON)
            trunk((-.693,.482,.017),.893,.364,.552,NAVY)
            with place((-.674,.855,.064),yaw(-.084)):
                trunk(O,.672,.33,.381,FOAM)
            # Pull handle.
            tube([(.619,.932,.028),(.619,1.043,.028),(.832,1.043,.028),(.832,.932,.028)],
                 .017,BRASS,ALLOY,7)


def switch():
    """The pilot sees the lever move with the worker's hand."""
    cyl((0,-.025,0),(0,.118,0),.014,GOLD,ALLOY,9)
    cyl((-.069,.116,0),(.069,.116,0),.032,WINE,ENAMEL,12)
    for s in SIDES:
        cyl((.062*s,.116,0),(.076*s,.116,0),.034,GOLD,ALLOY,12)


def controls():
    # The platform faces the shop floor, behind a guard lip and the exposed
    # device. These are service controls, not a second public counter.
    with place((-4.626,0,-.453)):
        top((0,.049,-.491),(1.779,.098,1.717),NAVY,ENAMEL,.192)
        top((0,.096,-.491),(1.731,.035,1.669),PEWTER,ALLOY,.17)
        top((0,.169,-.604),(1.554,.136,1.228),PEWTER,ALLOY,.164)
        top((0,.236,-.61),(1.519,.024,1.197),NAVY,CANVAS,.154)
        for s in SIDES:
            x = .611*s
            box((x,.514,0),(.126,.818,.342),BRASS,ALLOY,.018)
            box((x,.589,-.384),(.074,.074,.93),PEWTER,ALLOY)
            box((x,.347,-.809),(.076,.523,.084),PEWTER,ALLOY)
        top((0,.756,0),(1.297,.138,.496),WHITE,COAT,.093)
        for j in range(4):
            x = -.454+.303*j
            box((x,.759,.246),(.233,.048,.025),BLACK,ENAMEL,.009)
            box((x,.765,.26),(.171,.023,.009),AQUA if j<3 else HONEY,LIT,0)
        top((-.169,.831,-.074),(.141,.023,.303),BLACK,ENAMEL,.038)
        for i in range(3):
            x = .115+.093*i
            top((x,.832,-.041),(.078,.028,.193),BRASS,ALLOY,.018)
            top((x,.861,-.041),(.063,.039,.161),AQUA if i==2 else MILK,LIT,.016)
        # Paired dial, copper service hose and external drive.
        for s in SIDES:
            with place((.493*s,.934,.038),yaw(pi)):
                disc((0,0,-.016),.152,BRONZE,ALLOY,.123,16)
                disc((0,0,-.136),.131,BLACK,ENAMEL,.023,16)
                disc((0,0,-.158),.057,EDGE,ALLOY,.019,12)
                instrument((0,0,0),.128,MILK,s*.738)
            pipe([(.623*s,.711,0),(.783*s,.681,0),(.826*s,.455,-.117),
                  (.782*s,.257,-.356),(.638*s,.126,-.381)],.034)
        # Device pylon and shrouded drive shaft. The rotating head has
        # its own local origin, shared with the bearings in the family kits.
        top((0,.407,-1.659),(1.491,.806,.673),WHITE,COAT,.164)
        top((0,.341,-1.659),(1.537,.136,.711),BRASS,ALLOY,.18)
        top((0,.78,-1.659),(1.518,.134,.747),EDGE,ALLOY,.18)
        for s in SIDES:
            beam((.626*s,.784,-1.667),(.361*s,1.588,-1.667),.143,.229,BRONZE,ALLOY,.024)
        disc((0,1.454,-1.48),.579,BLACK,ENAMEL,.266,32)
        disc((0,1.454,-1.439),.439,BRASS,ALLOY,.085,24)
        disc((0,1.454,-1.278),.103,PEWTER,ALLOY,.19,16)
        for s in SIDES:
            pole_z=-1.681
            box((s*.771,.952,pole_z),(.071,1.718,.142),BRONZE,ALLOY)
            lens((s*.771,1.723,-1.584),.063,AQUA)
        # Two routed lines into the wall.
        for k in range(2):
            pipe([(-.632,.448+.162*k,-1.76),(-1.163,.448+.162*k,-1.76),
                  (-1.407,.649+.165*k,-1.865),(-1.581,.843+.165*k,-1.89),
                  (-2.058,.843+.165*k,-1.89)],.052)
    # Rack against the wall beside the operation. The worker can reach the
    # inspection dial without crossing the public aisle.
    with place((-6.462,0,2.845),yaw(pi/2)):
        for s in SIDES:
            box((.963*s,1.31,.244),(.105,2.648,.394),BRONZE,ALLOY)
            for y in (.224,1.647,2.329):
                box((.963*s,y,.312),(.142,.091,.376),GOLD,ALLOY)
        for k in range(4):
            y = .36+.633*k
            top((0,y,.231),(2.212,.061,.721),OAK,WOOD,.059)
            box((0,y,.584),(2.096,.046,.058),EDGE,ALLOY)
            if k==1:
                for j in range(7):
                    flask((-.72+j*.236,y+.031,.293),.431 if j%2 else .36,.091,
                          WHITE if j%2 else OCEAN,COAT if j%2 else ENAMEL)
            elif k!=3:
                for s in SIDES:
                    trunk((.431*s,y+.032,.216),.736,.4,.511,NAVY if s<0 else RUSSET)
        box((0,2.201,.455),(1.712,.038,.053),MILK,LIGHT)
        box((0,.921,.445),(1.712,.038,.053),MILK,LIT)


def baggage_cart():
    for x in (-.427,.427):
        for z in (-.241,.241):
            with place((x,.126,z),yaw(pi/2 if x>0 else -pi/2)):
                disc((0,0,.04),.126,BLACK,ENAMEL,.093,14)
                disc((0,0,.047),.07,BRASS,ALLOY,.017,12)
    top((0,.243,0),(1.219,.122,.74),BRASS,ALLOY,.114)
    top((0,.313,0),(1.23,.053,.749),TILE,ENAMEL,.113)
    tube([(-.513,.211,.267),(-.603,.873,.267),(-.603,.922,.21),
          (-.603,.922,-.21),(-.603,.873,-.267),(-.513,.211,-.267)],.025,EDGE,ALLOY,7)
    trunk((.063,.344,0),.86,.424,.528,WHITE,COAT)
    with place((.084,.774,.037),yaw(-.116)):
        trunk(O,.671,.316,.421,WINE)
