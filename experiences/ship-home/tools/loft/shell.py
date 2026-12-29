# SPDX-License-Identifier: GPL-3.0-or-later
"""The pressure envelope, observation seal and the lift back out."""
from casting import *


def deck():
    # Continuous at 0, no raised collision lips. The inlaid route is part
    # of the floor finish so its fillets never flicker at the far door.
    m = meshes[DECK]
    m.quad(*(m.vertex((x,0,z),Y,"ffffff",x*.36,z*.36)
             for x,z in [(-5.,0),(5.,0),(5.,7.),(-5.,7.)]))


def hull():
    # Interlock the shell slabs. A ray fixture checks all six sides before
    # the foundry writes a single resource. The only through-hole is the dock.
    for s in SIDES:
        slab((s*4.937,2.5,3.5),(.126,5.,7.),INK)
    slab((0,4.94,3.5),(10.,.12,7.),"536072",SHELL)
    slab((0,2.5,6.985),(10.,5.,.03),INK)
    for y,h in ((.287,.574),(4.45,1.1)):
        slab((0,y,.046),(10.,h,.092),SOOT)
    for s in SIDES:
        slab((s*4.405,2.5,.044),(1.19,5.,.088),SOOT)


def laminate():
    # Only the roughly hand-wide border gets a transparent pass. There
    # are neither painted stars nor alpha over the arriving hull.
    m = meshes[CLEAR]
    corners = [(-1,-1),(1,-1),(1,1),(-1,1)]
    rings = []
    for u in (0.,1.):
        rings.append([m.vertex((x*(3.89-.58*u),2.235+y*(1.73-.52*u),.080),
                               Z,"ffffff",x+2*y,u) for x,y in corners])
    for i in range(4):
        m.quad(rings[0][i-1],rings[0][i],rings[1][i],rings[1][i-1])


def observation():
    # Front elevation. Keep the full 7.2 x 3.02 aperture free including
    # the beaded gasket, countdown repeater and rivet heads.
    for s in SIDES:
        for x,w,z,t,col,m in ((3.955,.39,.14,.16,GUN,METAL),
                               (3.773,.103,.126,.067,SOOT,BLACK),
                               (3.746,.056,.17,.063,BRASS,METAL),
                               (3.895,.20,.224,.10,"eae6d9",HOUSE)):
            box((s*x,2.22,z),(w,3.69,t),col,m,.011)
        for j in range(8):
            y = .851+j*.393
            disk((s*3.895,y,.269),.049,.022,BRASS,METAL,8)
            slab((s*3.895,y,.293),(.045,.009,.006),OAK)
        for y in (.60,3.865):
            with place((s*3.80,y,.21),roll(.72*s*(1 if y<1 else -1))):
                box(O,(.30,.104,.137),GOLD,METAL)
        for y in (1.09,3.37):
            with place((s*3.98,y,.307)):
                disk(O,.132,.073,INK,PAINT)
                rim((0,0,.072),.107,.019,BRASS,n=12)
                disk((0,0,.073),.086,.023,MINT,OPAL,12)
                slab((0,0,.109),(.024,.189,.022),BRASS,METAL)
    for y,t in ((.574,1),(3.90,-1)):
        box((0,y,.141),(7.55,.094,.16),GUN,METAL)
        slab((0,y+t*.057,.113),(7.52,.031,.068),SOOT,BLACK)
        rod((-3.76,y+t*.076,.157),(3.76,y+t*.076,.157),.018,GOLD)
    # The washboard is also a physical guard for the glass. The quiet
    # receiving lights along its top feed in from the actual lane side.
    box((0,.292,.18),(8.18,.535,.23),"bcbaba",HOUSE,.032)
    box((0,.519,.204),(8.28,.107,.254),OAK,WOOD,.022)
    for side in SIDES:
        slab((side*2.245,.304,.299),(2.97,.244,.026),INK)
        for i in range(18):
            x = side*(.958+.152*i)
            slab((x,.31,.319),(.081,.162,.033),MOSS,METAL)
        for i in range(12):
            x = side*(1.1+.217*i)
            slab((x,.54,.335),(.128,.027,.016),"fffbe3",TRACK)
        rod((side*.867,.602,.292),(side*3.953,.602,.292),.032,BRASS)
        for x in (.89,1.92,2.94,3.86):
            rod((side*x,.572,.29),(side*x,.61,.29),.054,COPPER)
    box((0,4.186,.158),(8.35,.58,.221),OAK,WOOD,.035)
    box((0,4.072,.266),(7.59,.31,.126),INK,PAINT,.021)
    for i in range(-16,17):
        with place((i*.217,4.074,.355),roll(-.20)):
            slab(O,(.159,.235,.055),SILVER if i%4==0 else GUN,METAL)
    rod((-3.98,3.93,.32),(3.98,3.93,.32),.038,BRASS)


def elevator():
    # The centre panels are flush with the back of the contact at 6.70.
    # The medallion and brass air gauge ride *above* the operator's head.
    for s in SIDES:
        x = s*.507
        slab((x,1.172,6.967),(.995,2.344,.029),"e0d4bc",HOUSE)
        slab((x,1.362,6.95),(.836,1.735,.008),GUN,METAL)
        slab((x,1.362,6.944),(.794,1.694,.006),"e2d9c8",HOUSE)
        slab((s*.092,1.19,6.94),(.027,2.293,.01),GOLD,METAL)
        for i in range(8):
            slab((x,.112+i*.041,6.944),(.765,.017,.011),INK)
        with place((x,1.732,6.932),yaw(pi)):
            disk(O,.262,.021,INK)
            rim((0,0,.035),.231,.034,GOLD,n=20)
            disk((0,0,.019),.211,.019,"274765",PAINT)
            disk((0,0,.04),.165,.009,"589499",OPAL)
            slab((0,0,.055),(.396,.024,.017),BRASS)
            slab((0,0,.056),(.024,.393,.017),BRASS)
        box((s*1.205,1.28,6.724),(.333,2.56,.477),INK,METAL,.06)
        box((s*1.15,1.256,6.485),(.165,2.419,.131),BRASS,METAL,.033)
        box((s*1.169,1.253,6.414),(.068,1.76,.064),MINT,OPAL)
        for y in (.26,2.246):
            box((s*1.188,y,6.491),(.355,.163,.274),OAK,WOOD,.034)
        with place((s*1.216,1.125,6.435),yaw(pi)):
            disk(O,.127,.063,INK)
            disk((0,0,.064),.086,.028,GOLD,OPAL)
            rim((0,0,.091),.101,.012,n=12)
    for y,z,d,w,c in ((2.527,6.705,.47,.362,INK),(2.421,6.467,.12,.085,BRASS),
                      (2.401,6.388,.064,.031,SUN)):
        box((0,y,z),(2.391,w,d),c,HOT if c==SUN else METAL)
    with place((0,2.86,6.731),yaw(pi)):
        disk(O,.548,.175,INK,METAL,32)
        disk((0,0,.175),.47,.027,MOSS,PAINT,32)
        rim((0,0,.201),.474,.045,BRASS,n=32)
        rim((0,0,.208),.422,.012,SUN,OPAL,n=32)
        repeat_arc((0,0,.208),24,.367,(.021,.061,.027))
        # Return emblem, twin lift chevrons groundward.
        for h in (-.01,.143):
            band([(-.201,h,.219),(0,h-.133,.219),(.201,h,.219)],.066,.039,MINT,HOT)
        for s in SIDES:
            rod((s*.57,0,.143),(s*1.432,0,.143),.039)
            for j in range(4):
                slab((s*(.762+.154*j),0,.185),(.088,.168,.043),PEARL,FLAG)


def bulkhead():
    for s in SIDES:
        x = 2.933*s
        slab((x,2.1,6.866),(3.0,4.2,.235),OAK,WOOD)
        box((x,.418,6.637),(3.055,.836,.548),INK,METAL,.029)
        for j in (-1,0,1):
            box((x+j*.893,.439,6.357),(.839,.598,.055),CEDAR,WOOD)
            slab((x+j*.893,.617,6.319),(.454,.049,.026),GOLD,METAL)
        box((x,.827,6.562),(3.137,.111,.57),HONEY,WOOD)
        box((x,2.944,6.531),(3.096,.181,.406),GUN,METAL,.033)
        box((x,2.846,6.462),(2.72,.054,.14),SUN,HOT)
        slab((x,3.495,6.726),(3.,.756,.136),MOSS,METAL)
        for k in range(17):
            slab((x+(k-8)*.153,3.50,6.624),(.041,.676,.083),ROPE,METAL)
        for a in SIDES:
            box((x+1.284*a,1.815,6.644),(.124,2.075,.32),BRASS,METAL,.019)
    slab((0,3.669,6.816),(3.01,2.23,.262),MOSS,PAINT)
    slab((0,4.28,6.63),(9.032,.744,.29),INK,PAINT)


def pedestal():
    # True full-width and full-depth top. All wear and ornament below .885.
    p = (0,0,.84)
    with place(p):
        box((0,.065,0),(1.589,.13,.592),SOOT,METAL,.036)
        box((0,.122,0),(1.49,.048,.565),GOLD,METAL,.018)
        box((0,.416,0),(1.274,.618,.457),"f1e4df",HOUSE,.049)
        for s in SIDES:
            x = .649*s
            rod((x,.115,-.01),(x,.747,-.01),.096,MOSS)
            for y in (.181,.62):
                spun((x,y,-.01),.116,.042,BRASS, n=10)
            tube([(x,.21,.099),(x,.306,.168),(.53*s,.391,.241),
                  (.53*s,.703,.241)],.028,COPPER)
            box((.383*s,.427,.231),(.348,.328,.032),INK,METAL)
            for j in range(5):
                slab((.383*s,.319+.052*j,.253),(.302,.026,.025),SILVER,METAL)
        box((0,.724,0),(1.639,.134,.566),OAK,WOOD,.03)
        box((0,.804,0),(1.72,.085,.64),GOLD,METAL,.012)
        slab((0,.8605,0),(1.72,.049,.64),CEDAR,WOOD)
        with place((0,.439,.238)):
            disk(O,.178,.029,INK)
            disk((0,0,.032),.138,.031,SEA,PAINT)
            rim((0,0,.058),.153,.017,n=16)
            ray((0,0,.067),.122,GOLD)
        for j in range(3):
            box(((j-1)*.519,.723,.286),(.312,.037,.019),SUN,OPAL,.006)
