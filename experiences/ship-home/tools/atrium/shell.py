# SPDX-License-Identifier: GPL-3.0-or-later
"""Passenger hall, common lift, glazed panoramic bay and walking plane."""
from fittings import *


def paving():
    box((0,-.186,0),(13.8,.20,15.24),BLACK,ENAMEL,0)
    for lane in range(-5,6):
        for i in range(12):
            z = (i-5.5)*1.25
            col = choose(('829197','788895','819398')) if abs(lane)>1 else choose(('495877','515d72'))
            box((lane*1.24,-.046,z),(1.233,.092,1.244),col,FLOOR,.008)
    # Ceramic route, flush seams, brass centre marks. The transverse stroke at
    # the gate end is repeated on the door itself, with a different lamp colour.
    with place((0,.0045,0),pitch(-pi/2)):
        for s in SIDES:
            for x,width,ink,finish in ((1.78,.104,BLACK,ENAMEL),(1.755,.028,EDGE,ALLOY),
                                      (1.355,.036,GOLD,ALLOY),(.706,.027,BRASS,ALLOY)):
                stroke([(x*s,-5.9),(x*s,2.92)],width,ink,finish)
            for i in range(-3,5):
                stroke([(s*1.807,i*1.25-.62),(s*1.807,i*1.25-.31)],.031,MILK,LIT)
                with place((s*1.53,i*1.25,0),roll(pi/4)):
                    strip(O,.168,.168,.018,.026,BRASS,ALLOY,1)
            stroke([(s*1.22,3.02),(s*1.22,4.78),(s*1.7,5.27),(s*6.44,5.27)],.033,BRASS)
            stroke([(s*.31,-5.03),(s*.31,-5.427),(s*.667,-5.786),(s*1.78,-5.786)],
                   .036,AQUA,LIT)
        for i in (-3.16,-1.22,.73):
            stroke([(-.231,i),(0,i+.136),(.231,i)],.054,MILK,LIT)
            stroke([(-.231,i-.124),(0,i+.012),(.231,i-.124)],.026,EDGE,ALLOY)
        for sign,ink in ((1,MILK),(-1,AQUA)):
            with place((0,sign*4.61-(.93 if sign>0 else 1.842),.003)):
                for k in range(4):
                    a = k*pi/2
                    crescent(O,1.235,.032,EDGE,ALLOY,a+.073,a+1.487,10)
                    crescent(O,1.155,.054,ink,LIT,a+.21,a+.65,6)
                    crescent(O,1.08,.012,EDGE,ALLOY,a,a+pi/2,10)
        for s in SIDES:
            for i in range(4):
                x = (i+.5)*1.24 + 1.86
                stroke([(s*(x-.42),6.92),(s*(x+.42),6.92)],.055,EDGE,ALLOY)
    # Non-slip perimeter before the viewing rail.
    for i in range(22):
        x = (i-10.5)*.57
        box((x,.009,-6.52),(.55,.016,.448),NAVY,ENAMEL,.007)
        for k in range(4):
            box((x,.021,-6.36-k*.105),(.48,.011,.034),PEWTER,ALLOY,0)


def lift():
    # Local origin at the door seam. A fixed, closed cabin. Only the
    # threshold is a destination. No animated opening onto a false corridor.
    with place((0,0,7.12),yaw(pi)):
        for s in SIDES:
            slab((s*.484,1.17,0),(.955,2.37,.096),PEARL,ENAMEL,.078,.024)
            slab((s*.64,1.126,.051),(.574,2.05,.037),WHITE,COAT,.097)
            strip((s*.64,1.126,.073),.527,2.,.096,.017,GOLD,ALLOY)
            box((s*.071,1.145,.057),(.053,2.27,.022),BRASS,ALLOY,.009)
            # Inspection portholes and impact buffers.
            slab((s*.476,1.34,.088),(.574,.629,.048),BLACK,ENAMEL,.189)
            plate((s*.476,1.34,.119),(.499,.544,.022),LAGOON,ENAMEL,.194,.009,4)
            strip((s*.476,1.34,.139),.537,.589,.176,.027,EDGE)
            for k in range(3):
                box((s*.48,.25+k*.083,.088),(.76,.042,.064),NAVY,ENAMEL,.009)
            for k in range(3):
                slab((s*1.14,.94+.223*k,.33),(.071,.19,.028),AQUA,LIGHT,.029)
        for w,r,d,z,c,m in ((1.946,.196,.066,.17,BLACK,ENAMEL),
                            (2.062,.258,.037,.19,EDGE,ALLOY),
                            (2.129,.289,.19,.322,WHITE,COAT),
                            (2.49,.47,.057,.196,BRASS,ALLOY)):
            rim((0,1.048,z),w,2.405+w-1.946,(r,r,0,0),d,.78,c,m,.014,5)
        for s in SIDES:
            slab((s*1.511,1.286,-.11),(.46,2.688,.71),BRONZE,ALLOY,.132,.027)
            slab((s*1.504,1.29,.263),(.346,2.431,.084),NAVY,ENAMEL,.114)
            slab((s*1.504,1.458,.331),(.113,1.786,.061),AQUA,LIGHT,.053)
            for j in range(4):
                box((s*1.504,.582+.552*j,.37),(.192,.045,.052),BRASS,ALLOY,.01)
        slab((0,2.747,-.019),(3.44,.641,.644),WHITE,COAT,.232,.021)
        plate((0,2.747,.315),(1.941,.535,.078),INK,ENAMEL,.193,.017,4)
        strip((0,2.747,.357),1.87,.461,.172,.019,EDGE)
        for s in SIDES:
            # Up and down arrows over the lift. Closer, matching call plate.
            with place((-.244*s,2.747,.368),roll(.5*pi*(1-s))):
                stroke([(0,-.136),(0,.129)],.047,AQUA)
                stroke([(-.118,.029),(0,.147),(.118,.029)],.051,AQUA)
            for j in range(3):
                box((s*(1.159+j*.122),2.747,.32),(.071,.151+j*.051,.041),MILK,LIT,.009)
        slab((1.465,1.04,.433),(.335,.396,.133),PEWTER,ENAMEL,.079)
        lens((1.465,1.04,.518),.101,AQUA)
        for x in (-.25,0,.25):
            box((x,.016,.481),(.066,.022,.34-.18*abs(x)),AQUA,LIT,0)


def glass_wall():
    # Sightline at 1.15 m. The clear middle pane frames both the trade
    # station and the carriage spanning the two fields either side of it.
    box((0,.232,-7.451),(13.69,.545,.319),WHITE,COAT)
    box((0,5.17,-7.453),(13.74,1.32,.316),NAVY,ENAMEL)
    for x,w in ((-4.42,4.19),(0,4.56),(4.42,4.19)):
        center = (x,2.479,-7.397)
        corners(center,w,4.093,(.774,.774,.311,.311),BRONZE)
        rim((x,2.479,-7.222),w-.225,3.884,(.676,.676,.231,.231),
            .147,.383,WHITE,COAT,.032,6)
        rim((x,2.479,-7.2),w-.252,3.857,(.661,.661,.223,.223),
            .041,.121,EDGE,ALLOY,.011,6)
        # A single face, no doubled semitransparent panes.
        m = meshes[GLASS]
        m.quad(*[m.vertex(add(center,((u-.5)*w,(v-.5)*4.093,-.059)),Z,'e7fafc',u,v)
                 for u,v in ((0,0),(1,0),(1,1),(0,1))])
    for x in (-6.569,-2.291,2.291,6.569):
        slab((x,2.4,-7.308),(.24,4.936,.667),BLACK,ENAMEL,.091,.032)
        box((x,2.41,-6.984),(.081,4.642,.073),BRASS,ALLOY,.016)
        for y in (.45,3.62,4.12):
            box((x,y,-7.146),(.31,.098,.433),EDGE,ALLOY)
    # Walnut sill and continuous brass safety rail.
    box((0,.476,-7.118),(13.43,.106,.521),OAK,WOOD,.032)
    for i in range(-3,4):
        x = i*2.039
        cyl((x,.493,-6.966),(x,.754,-6.966),.028,BRASS)
        cuff((x,.551,-6.966),.057,.054,EDGE)
    cyl((-6.74,.759,-6.966),(6.74,.759,-6.966),.042,EDGE,ALLOY)
    box((0,.339,-7.254),(13.411,.027,.114),MILK,LIT,0)


def wall():
    """Wall between the lift and viewing bay. x maps to local street z."""
    box((0,2.86,-.146),(15.22,5.83,.291),INK,ENAMEL,0)
    for i in range(-2,3):
        x = i*2.98
        slab((x,2.81,.01),(2.939,5.58,.151),PEARL,ENAMEL,.175,.03)
        slab((x,1.768,.103),(2.773,2.77,.122),TILE,ENAMEL,.256,.031)
        strip((x,1.768,.172),2.72,2.701,.231,.023,BRASS)
        slab((x,3.651,.089),(2.766,.649,.148),WHITE,COAT,.158,.031)
        for d in SIDES:
            for k in range(5):
                box((x+d*(1.1-.102*k),3.651,.175),(.047,.247,.04),BRONZE,ALLOY,.006)
        # Wide, warm side lights in a recessed cove.
        slab((x,3.65,.169),(1.013,.138,.056),MILK,LIGHT,.06)
        for s in SIDES:
            box((x+s*1.383,1.75,.132),(.045,2.25,.095),EDGE,ALLOY)
    box((0,.23,.124),(15.12,.46,.258),DARKWOOD,WOOD)
    for y,c in ((.136,GOLD),(.383,BRASS),(3.208,BRASS),(4.087,GOLD)):
        box((0,y,.213),(15.02,.062,.124),c,ALLOY)
    for x in (-5.96,5.96):
        # Vented service lockers, set flush with the panelling.
        for j in range(-1,2):
            at = x+j*.774
            slab((at,1.7,.184),(.746,2.196,.105),WHITE,COAT,.093)
            strip((at,1.7,.242),.701,2.15,.084,.016,EDGE)
            for k in range(5):
                box((at,2.32+.061*k,.24),(.459,.029,.028),BLACK,ENAMEL,0)
            slab((at,1.49,.253),(.323,.177,.032),BLACK,ENAMEL,.058)
            box((at,1.513,.274),(.212,.026,.043),EDGE,ALLOY)
            lens((at,1.749,.264),.034,AQUA)
    # Structural heel plates.
    for x in (-4.472,-1.49,1.49,4.472):
        box((x,2.51,.137),(.18,5.161,.374),WHITE,COAT,.043)
        box((x,1.579,.293),(.067,2.958,.089),BRASS,ALLOY)
        for y in (.399,2.725,3.933):
            box((x,y,.212),(.284,.116,.34),EDGE,ALLOY,.016)


def service_wall():
    """Distribution panel behind the operator. Twin insulated runs come
    out of the watch stand and cross the wall into a bank of tell-tales."""
    with place((-6.526,0,0),yaw(pi/2)):
        for x in (-.594,.594):
            slab((x,1.695,0),(1.078,1.99,.174),WHITE,COAT,.133,.03)
            strip((x,1.695,.093),.947,1.864,.097,.022,EDGE)
            # Inset bus and ceramic isolators. The recessed face is never
            # presented as an additional service or interactive terminal.
            slab((x,1.972,.093),(.773,.863,.075),BLACK,ENAMEL,.112)
            for k in range(5):
                u=x+.13*(k-2)
                box((u,1.957,.14),(.036,.622,.056),BRASS,ALLOY,0)
                for y in (1.711,2.216):
                    cuff((u,y,.149),.049,.093,FOAM,ENAMEL,7)
                box((u,1.872+.17*(k%3),.176),(.068,.095,.034),HONEY if k%2 else AQUA,LIT,0)
            for i in range(4):
                box((x,1.005+.092*i,.093),(.639,.047,.066),NAVY,ENAMEL,.012)
        for i in range(3):
            y=.697+.157*i
            pipe([(-2.937,y,.067),(-2.212,y,.067),(-1.845,y+.241,.067),
                  (-1.646,1.712+.244*i,.067),(-1.493,1.975+.244*i,.067),
                  (-1.197,1.975+.244*i,.067)],.052,BRASS if i==1 else REDWOOD)
        for x in (-2.397,-3.435):
            slab((x,2.089,.031),(.844,1.502,.137),WHITE,COAT,.228)
            instrument((x,2.264,.174),.294,ICE,1.234*x)
            for k in range(3):
                lens((x+.161*(k-1),1.652,.149),.043,AQUA if k<2 else HONEY)
    # The other side has the family chart. Small skirting lanterns below it.
    for z in (-3.84,-3.221,-2.602,3.151,3.77):
        with place((6.605,1.901,z),yaw(-pi/2)):
            slab(O,(.402,1.829,.147),WHITE,COAT,.134)
            slab((0,0,.086),(.163,1.525,.056),DARKWOOD,WOOD,.078)
            slab((0,0,.114),(.067,1.316,.043),MILK,LIT,.033)
            for y in (-.647,.647):
                box((0,y,.135),(.184,.051,.035),EDGE,ALLOY)


def pressure_hull():
    glass_wall()
    service_wall()
    for s in SIDES:
        with place((s*6.84,0,0),yaw(-s*pi/2)):
            wall()
    box((0,2.841,7.61),(13.994,5.786,.257),BLACK,ENAMEL,0)
    box((0,5.839,0),(13.977,.211,15.36),BLACK,ENAMEL,0)
    for side in SIDES:
        with place((side*4.231,0,7.478),yaw(pi)):
            slab((0,2.876,.07),(5.037,5.71,.265),PEARL,ENAMEL,.173,.046)
            slab((0,1.787,.214),(4.864,2.949,.213),WHITE,COAT,.303,.037)
            strip((0,1.789,.331),4.738,2.819,.279,.034,BRASS,ALLOY,6)
            for y in (.191,3.386):
                box((0,y,.23),(5.13,.099,.264),BRASS,ALLOY,.022)
            for s in SIDES:
                for x in (1.423,1.634,1.845):
                    box((s*x,1.63,.341),(.092,1.557+.78*(x-1.43),.089),EDGE,ALLOY)
                bell_lamp((1.995*s,2.41,.563),1.96,.88)
            # Circular seals flanking the cabin door.
            disc((0,1.86,.361),1.005,BLACK,ENAMEL,.056,40)
            crescent((0,1.86,.367),.951,.041,EDGE,ALLOY,n=48)
            crescent((0,1.86,.368),.818,.014,BRASS,ALLOY,n=48)
            spoke((0,1.86,.385),.76,GOLD,COPPER)
    slab((0,4.448,7.342),(3.626,2.779,.287),WHITE,COAT,.149)
    # Lift and ceiling interface.
    for y in (3.247,3.523,3.729,4.015):
        box((0,y,7.059),(13.512,.124,.273),BRASS if y==3.523 else NAVY,ALLOY,.031)
    lift()
    for i in range(-2,3):
        z = i*2.98
        for s in SIDES:
            box((s*3.351,5.649,z),(6.672,.243,2.946),PEWTER,ENAMEL,.029)
            for x in (1.676,4.971):
                top((s*x,5.517,z),(3.223,.11,2.718),NAVY,ENAMEL,.23)
            for x in (.451,2.921,5.98):
                box((s*x,5.45,z),(.184,.157,2.977),BRONZE,ALLOY)
    for x in (-2.469,2.469):
        for z in (-.881,2.092,5.064):
            bell_lamp((x,2.68,z),2.82,1.14)
