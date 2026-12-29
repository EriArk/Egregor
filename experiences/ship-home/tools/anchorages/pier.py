# SPDX-License-Identifier: GPL-3.0-or-later
"""The pressed landing deck, supporting frames, service umbilicals and keel."""
from joinery import *
from outer.apron import _landing_disc


def deck():
    _landing_disc()  # Same pad, feet and approach stencil as Lantern.
    # Pilot's arrowheads lie well below the permission overlay.
    for s in SIDES:
        for i in range(3):
            with place((0,.018,2.95+i*1.17),pitch(-pi*.5)):
                stroke([(s*1.07,.47),(s*.04,0)],.103,ICE,LIT)
        for x in (1.12,1.23):
            box((s*x,.013,6.637),(.035,.014,2.32),GOLD,ALLOY,0)
        for i in range(4):
            box((s*1.17,.024,5.94+i*.44),(.17,.018,.114),IVORY,LIGHT,0)
    # A narrow level saddle between the circular apron and pressure frame.
    table((0,-.203,8.83),(4.30,.401,1.16),NAVY,ALLOY,.23,.042)
    for i in range(6):
        box((0,.012,8.705+i*.104),(2.24,.016,.038),STEEL,ALLOY,0)
    for s in SIDES:
        box((s*1.346,.029,8.84),(.137,.065,.812),GOLD,ALLOY)
        box((s*1.346,.066,8.84),(.073,.016,.592),IVORY,LIGHT,0)


def keel():
    # Stepped thrust plate and ribs terminate at the trussed service spine.
    turn(O,[(-3.98,2.7),(-3.82,3.46),(-3.37,3.84),(-2.73,4.72),(-2.44,5.28),
            (-1.92,6.47),(-1.54,7.55),(-1.17,8.37),(-.42,8.74)],NAVY,ALLOY,48)
    for y,r in ((-3.75,3.46),(-2.62,4.96),(-1.43,7.96),(-.79,8.64)):
        band(r,y,.29,.169,COPPER,ALLOY,48)
    for i in range(20):
        with place(O,yaw(i*tau/20)):
            beam((0,-3.38,3.77),(0,-1.2,8.46),.3,.34,STEEL,ALLOY,.065)
            panel((0,-.87,8.561),(2.37,.649,.376),SILVER if i%2 else GLAZE,ENAMEL if i%2 else COAT,.117,.047)
            panel((0,-.805,8.76),(1.69,.29,.066),INK,ENAMEL,.09)
            box((0,-.805,8.793),(1.217,.083,.031),ICE if i%5 else LAMP,LIT,0)
            for s in SIDES:
                bolt((s*.992,-.825,8.754),Z,.057)
    for r,y,c,m in ((2.65,-3.93,BRONZE,ALLOY),(2.37,-4.004,ICE,LIT),(1.98,-4.045,STEEL,ALLOY),
                    (1.39,-4.231,GLAZE,COAT),(.76,-4.273,GOLD,ALLOY)):
        turn(O,[(y-.07,r-.046),(y,r),(y+.23,r)],c,m,32)
    for s in SIDES:
        x=s*2.64
        truss((x,-1.437,5.25),(x,-1.437,25.84),1.736,.148,11)
        pipe([(x,-1.8,5.52),(x,-2.462,7.42),(x,-2.47,21.39),(x,-2.47,23.94),
              (x,-2.16,24.64),(s*2.14,-.45,25.17)],.172)
    for z in (9.76,12.95,16.82,20.73,25.62):
        truss((-2.74,-1.49,z),(2.74,-1.49,z),1.652,.146,4)
    for z in (14.86,18.73,23.25):
        with place((0,-1.15,z)):
            rounded(O,(4.373,1.441,3.197),STEEL,ALLOY,.494,.121,3)
            for s in SIDES:
                rounded((s*.973,-.757,0),(1.72,.164,2.806),GLAZE,COAT,.172,.03,2)
                for i in range(6):
                    box((s*.973,-.84,(i-2.5)*.345),(1.36,.052,.17),INK,ALLOY,0)
                box((s*1.729,-.838,0),(.068,.038,1.901),LAMP,LIT,0)


def bridges():
    # Preserve both landings at x=±14, z=2. The deck top and gap between
    # the side rails are still at 0 and 2.07 metres respectively.
    for s in SIDES:
        with place((s*10.6,0,2)):
            box((0,-.219,0),(5.052,.406,2.3),STEEL,ALLOY,.047)
            for j in range(8):
                box((s*(j-3.5)*.497,-.053,0),(.47,.105,2.14),SILVER,ALLOY,.016)
            for edge in SIDES:
                z=edge*1.08
                truss((-2.23,-.673,z),(2.19,-.673,z),.727,.084,5)
                for y in (.22,.506,.855):
                    cyl((-2.021,y,z),(2.021,y,z),.043 if y<.8 else .06,GOLD,ALLOY,8)
                for j in range(5):
                    x=j*.944-1.888
                    box((x,.298,z),(.137,1.106,.12),STEEL,ALLOY)
                    box((x,.839,z),(.103,.123,.154),IVORY,LIT)
        truss((s*4,-2.11,2),(s*14,-6.17,2),1.353,.192,6)
        pipe([(s*5,-1.744,.84),(s*7,-2.89,.84),(s*11.63,-4.774,.84),(s*14,-4.774,.84)],.18)


def transfer():
    # Both tanks connect to the header outside the starboard glazing. The
    # two feed runs go under the floor, clear of the visitor's sight line.
    table((6.45,-.25,17.2),(4.8,.50,6.),STEEL,ALLOY,.394,.08)
    for z in (15.8,18.6):
        truss((3.35,-1.99,z),(8.21,-.43,z),.486,.112,5)
        with place((6.9,0,z)):
            turn(O,[(0,.854),(.27,1.1),(.5,1.113),(2.65,1.113),(2.98,1.074),
                    (3.314,.82),(3.45,.52),(3.477,.32)],PEARL,ENAMEL,28)
            for y in (.24,.564,2.75,2.96):
                band(1.105,y,.109,.096,COPPER,ALLOY,28)
            turn(O,[(1.24,1.123),(2.19,1.123)],GLAZE,COAT,28,False)
            turn(O,[(1.48,1.128),(1.533,1.128)],ICE,LIT,28,False)
            turn(O,[(3.341,.57),(3.553,.496),(3.579,.391)],STEEL,ALLOY,16)
            for i in range(6):
                with place(O,yaw(i*tau/6)):
                    box((0,1.514,1.114),(.082,2.42,.096),BRONZE,ALLOY)
            pipe([(0,3.467,0),(0,3.843,0),(-.131,4,0),(-.395,4.092,0),
                  (-1.927,4.092,0),(-2.247,3.982,0),(-2.522,3.58,0),(-2.859,3.16,0)],.108)
            pipe([(-.723,.49,-.465),(-1.504,.486,-.463),(-1.612,.347,-.465),(-1.612,-.544,-.465),
                  (-1.856,-.716,-.465),(-3.536,-.716,-.465)],.107,STEEL)
    for x in (4.79,8.27):
        box((x,.402,14.315),(.14,.857,.169),BRONZE,ALLOY)
    panel((6.45,.663,14.209),(3.88,.602,.187),INK,ENAMEL,.108)
    box((6.45,.451,14.111),(3.449,.04,.03),LAMP,LIT,0)


def portal():
    # A storm bib, two returns and the crest sleeve hold the sign over the door.
    with place((0,0,9.35),yaw(pi)):
        for s in SIDES:
            x=s*1.715
            panel((x,1.363,.422),(.813,2.79,.861),GLAZE,COAT,.181,.062)
            panel((x,1.307,.854),(.64,2.296,.134),GOLD,ALLOY,.234,.027)
            panel((x,1.307,.909),(.562,2.198,.129),NAVY,ENAMEL,.221)
            for i in range(3):
                panel((x+s*(i-1)*.134,1.385,.975),(.077,1.477-.31*abs(i-1),.041),
                      LAMP if i==1 else IVORY,LIGHT,.036)
            for y in (.388,2.233):
                bolt((x,y,.973),Z,.04)
            for y in (.217,2.57):
                box((x,y,.474),(.881,.184,.915),COPPER,ALLOY,.047)
        panel((0,2.591,.479),(4.272,1.095,1.074),GLAZE,COAT,.422,.092)
        panel((0,2.396,1.031),(3.312,.556,.103),GOLD,ALLOY,.198)
        panel((0,2.396,1.096),(3.252,.47,.076),NAVY,ENAMEL,.172)
        for s in SIDES:
            bolt((s*1.458,2.398,1.14),Z,.042)
            for j in range(3):
                panel((s*(1.05+j*.218),2.851,.995),(.11,.194,.124),LAMP,LIT)
        # Chamfered arch with a continuous warm reveal down to the deck.
        from outer.sections import arch
        for key,color,mat in ((0,INK,ENAMEL),(.057,GOLD,ALLOY),(.095,LAMP,LIGHT),(.128,STEEL,ALLOY)):
            r=.269+key
            arch(.721,1.669,[(.147,r),(.635,r),(.72,r+.012),(.729,r+.04),(.662,r+.056),(.16,r+.056)],color,mat)
