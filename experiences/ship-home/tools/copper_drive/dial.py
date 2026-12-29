# SPDX-License-Identifier: GPL-3.0-or-later
"""Intake wheel, matching involute gears, slide bed, brake and hand drive."""
from math import acos, tan
from bronze import *

MODULE=.100
ANGLE=pi/9


def gear(n,colour):
    # A 100 mm module. Leave a small clearance on each flank. Both twenty
    # tooth pinions have their axes exactly three metres from the wheel.
    pitch_radius=n*MODULE*.5
    base=pitch_radius*cos(ANGLE)
    root=pitch_radius-1.25*MODULE
    tip=pitch_radius+MODULE
    flank=[]
    for r in (root-.016,max(root,base),pitch_radius,(pitch_radius+tip)*.5,tip):
        alpha=acos(min(1.,base/r))
        theta=pi/(2*n)+tan(ANGLE)-ANGLE-(tan(alpha)-alpha)-.003/pitch_radius
        flank.append((r*sin(theta),r*cos(theta)))
    tooth=flank+[(-x,y) for x,y in reversed(flank)]
    race(root-.077,0,.154,.182,colour,ALLOY,max(32,n*2))
    for i in range(n):
        with place(O,roll(i*tau/n)):
            relief(tooth,0,.159,colour)


def rim_wheel():
    gear(40,GOLD)
    race(1.769,.002,.165,.235,BRONZE,ALLOY,56)
    for i in range(8):
        with place(O,roll(i*pi/4)):
            relief([(-.158,.18),(.158,.18),(.094,1.748),(-.094,1.748)],-.042,.176,PATINA,ENAMEL)
            billet((0,1.,-.146),(.049,1.374,.043),GOLD)
    disc((0,0,.11),.37,IRON,ENAMEL,.37,20)


def dial():
    # A fixed indigo plate stands on the axle in front of the driven gear.
    # The eight glass ports and the enamel north mark never turn.
    disc((0,0,.177),1.785,TEAL,ENAMEL,.133,56)
    disc((0,0,.20),1.685,INK,ENAMEL,.054,56)
    for r,w,d,c,m in ((1.78,.065,.077,GOLD,ALLOY),(1.676,.041,.05,PATINA,ENAMEL),
                      (1.362,.031,.043,COPPER,ALLOY),(.961,.018,.028,GOLD,ALLOY),
                      (.738,.014,.025,MOSS,ENAMEL)):
        race(r,.21,w,d,c,m,48)
    for n in range(8):
        with place(O,roll(-n*pi*.25)):
            # Eight ivory index lozenges with a distinctive double north tip.
            relief([(-.185,1.526),(0,1.332),(.185,1.526),(0,1.681)],.224,.04,
                   MILK if n else SUN,LIT)
            if not n:
                for s in SIDES:
                    billet((s*.226,1.515,.229),(.046,.166,.034),SUN,LIT)
            else:
                disc((0,1.516,.251),.064,TEAL,ENAMEL,.019,10)
            for k in (1,2,3):
                with place(O,roll(k*pi/16)):
                    billet((0,1.551,.22),(.031,.156 if k==2 else .083,.029),
                           PALE if k!=2 else GOLD,ALLOY)
            # A chased compass rose in relief, below the working hand.
            foil((0,.137,.207),.126,1.124 if n%2==0 else .704,MOSS,BLUE,ENAMEL)
            for s in SIDES:
                a=(0,1.033,.218)
                b=(.211*s,1.242,.218)
                bar(a,b,.026,.016,PATINA,ENAMEL)


def indicator():
    # Counterpoise and balanced leaf. Its bright edge and head agree even
    # in greyscale and the sight apertures remain clear of the index studs.
    relief([(-.094,-.733),(.094,-.733),(.096,.84),(-.096,.84)],0,.086,BRONZE)
    race(.157,0,.071,.048,GOLD,ALLOY,18)
    with place((0,-.662,0)):
        race(.191,.053,.081,.096,GOLD,ALLOY,20)
        disc((0,0,.076),.113,CHERRY,ENAMEL,.08,14)
    relief([(-.196,.801),(.196,.801),(0,1.31)],.002,.091,GOLD)
    relief([(-.152,.838),(.152,.838),(0,1.269)],.056,.032,STAR,LIGHT)
    billet((0,.5,.057),(.108,.771,.034),STAR,LIGHT)
    disc((0,0,.115),.303,GOLD,ALLOY,.156,24)
    disc((0,0,.14),.246,BLUE,ENAMEL,.079,20)
    disc((0,0,.17),.148,STAR,LINK,.054,16)
    disc((0,0,.209),.082,MILK,LIT,.063,8)


def notch():
    # The double fork marks this site's observation, not the combination.
    race(1.792,0,.151,.096,TEAL,ENAMEL,10,-.207,.207)
    race(1.835,.064,.085,.051,MIST,CLUE,10,-.203,.203)
    for s in SIDES:
        with place(O,roll(.195*s)):
            billet((0,1.744,.058),(.083,.234,.062),MIST,CLUE)
    foil((0,2.006,.034),.131,.258,MIST,RIME,CLUE,pi)


def pinion():
    gear(20,COPPER)
    race(.792,.126,.154,.157,GOLD,ALLOY,36)
    race(.659,.083,.136,.122,TEAL,ENAMEL,32)
    disc((0,0,.20),.303,BRONZE,ALLOY,.449,18)
    disc((0,0,.231),.195,IRON,ENAMEL,.135,14)
    for i in range(5):
        with place(O,roll(i*tau/5)):
            relief([(-.101,.216),(.087,.216),(.057,.717),(-.061,.717)],.059,.112,GOLD)
            disc((0,.513,.125),.046,PATINA,ENAMEL,.021,8)
            disc((0,.118,.241),.025,GOLD,ALLOY,.034,6)


def handle():
    # The crank at station height is geared directly to the exposed wheel.
    race(.432,0,.068,.075,BRONZE,ALLOY,32)
    race(.437,.041,.061,.042,GOLD,ALLOY,32)
    for i in range(6):
        with place(O,roll(i*tau/6)):
            relief([(-.058,.051),(.058,.051),(.023,.418),(-.023,.418)],0,.046,COPPER)
            if i%3==1:
                disc((0,.39,.081),.074,BRONZE,ALLOY,.13,10)
                with place((0,.39,.068),PIN):
                    turn(O,[(0,.051),(.048,.064),(.16,.053),(.214,.073),(.238,.034)],
                         "bd6e34",WOOD,10)
    disc((0,0,.078),.129,GOLD,ALLOY,.18,16)
    disc((0,0,.095),.081,IRON,ENAMEL,.052,8)


def carriage():
    # Two sliding shoes run over the horizontal guide rails. The witness
    # stripe closes at engagement. The brake travels with its own shaft.
    billet((0,0,-.404),(1.78,1.84,.225),PATINA,ENAMEL)
    for y in (-1.39,1.39):
        billet((-.085,y,-.499),(1.594,.323,.44),GOLD)
        billet((-.085,y,-.244),(1.443,.217,.103),BLUE,ENAMEL)
        for i in range(4):
            with place((-.521+i*.277,y,-.164),roll(-.58)):
                billet(O,(.124,.238,.063),STAR,LINK)
        for x in (-.599,.53):
            billet((x,y*.758,-.396),(.243,.884,.234),MOSS,ENAMEL)
    disc((0,0,.285),.121,STAR,LINK,.725,14)
    for s in SIDES:
        billet((-.865,s*.831,-.253),(.21,.713,.267),IRON,ENAMEL)
        billet((-.857,s*1.036,-.016),(.18,.22,.475),GOLD)
    # Main red brake handle pivot.
    disc((-.855,-.947,.412),.146,GOLD,ALLOY,.299,14)
    disc((-.855,-.947,.497),.112,IRON,ENAMEL,.118,10)


def shoe():
    # +Y shoe. The opposite one is turned a half revolution around Z.
    race(.847,.047,.246,.105,IRON,ENAMEL,10,-.53,.53)
    race(.765,.121,.116,.089,CHERRY,LAW,10,-.475,.475)
    for s in SIDES:
        disc((.334*s,.804,.145),.074,GOLD,ALLOY,.053,8)
    billet((0,1.122,.043),(.171,.393,.103),BRONZE)
    billet((0,1.22,-.171),(.245,.163,.523),GOLD)


def brake():
    # Lever at the common pin, in front of the lower caliper.
    relief([(-.063,0),(.063,0),(.038,.692),(-.038,.692)],0,.086,BRONZE)
    disc((0,0,.054),.091,GOLD,ALLOY,.104,10)
    turn(O,[(.516,.092),(.615,.096),(.866,.117),(.929,.086)],CHERRY,ENAMEL,10)
    cyl((0,.622,0),(0,.692,0),.106,MILK,LIT,10)


def bed():
    with place(FACE):
        # A bored kingstone takes the lower shafts. The gap behind each
        # spoke remains open to the upper gearbox and the race below.
        for s in SIDES:
            x=4.632*s
            billet((x,-.34,-.65),(.482,4.728,.854),MOSS,ENAMEL)
            for y in (-1.638,1.136,1.77):
                billet((x,y,-.65),(.544,.114,.932),GOLD)
            billet((x,-.011,-.205),(.089,1.935,.055),MIST,LIT)
        billet((0,-2.228,-.756),(9.637,.459,1.32),BLUE,ENAMEL)
        billet((0,-2.088,-.376),(9.578,.107,.62),GOLD)
        billet((0,-1.465,-.98),(1.74,2.739,.668),PATINA,ENAMEL)
        disc((0,0,-.194),.884,BRONZE,ALLOY,1.11,22)
        disc((0,0,-.104),.497,GOLD,ALLOY,.255,16)
        for y in (-1.39,1.39):
            cyl((-4.64,y,-.592),(-1.50,y,-.592),.112,COPPER,ALLOY,10)
            for x in (-4.51,-2.02):
                billet((x,y,-.576),(.18,.304,.419),GOLD)
            billet((-3.27,y,-.989),(2.871,.236,.34),TEAL,ENAMEL)
        for s in SIDES:
            # Two frame cleats fasten the scale to the cast bed.
            billet((1.116*s,-1.71,-.352),(.286,.94,.373),BRONZE)
        # Right hand takeoff, the brass bypass and the tide gauge.
        billet((2.818,-1.32,-.684),(1.41,1.812,.786),TEAL,ENAMEL)
        billet((2.818,-1.742,.507),(.9,1.074,.482),TEAL,ENAMEL)
        disc((2.818,-1.03,.767),.221,BRONZE,ALLOY,1.16,20)
        disc((2.818,-1.03,.785),.142,GOLD,ALLOY,.116,16)
        ripple((2.818,-1.83,.773),.572,.536,MILK,LINK)
        sweep([(2.256,.055,-.49),(2.256,.727,-.49),(2.491,.947,-.49),
               (3.69,.947,-.49),(3.909,.66,-.49),(3.909,-2.104,-.49)],.148)
        # A small repeater in front mirrors the inaccessible centre sluice.
        # The two rods run through the moving collar, clear of both gears.
        with place((2.876,.71,0)):
            billet((0,0,-.369),(1.302,1.162,.246),BLUE,ENAMEL)
            for s in SIDES:
                x=.549*s
                cyl((x,-.48,-.084),(x,1.406,-.084),.051,BRONZE,ALLOY,7)
                for h in (-.52,1.37):
                    cyl((x,h,-.084),(x,h+.121,-.084),.076,GOLD,ALLOY,7)
            disc((0,0,-.081),.526,GOLD,ALLOY,.247,24)
            disc((0,0,-.046),.462,INK,ENAMEL,.081,24)
            ripple((0,0,-.007),.658,.624,MIST,STREAM)
        # Light and dark bars remain distinguishable beside the pointer.
        billet((4.185,-.554,-.386),(.427,2.08,.138),IRON,ENAMEL)
        billet((4.166,-.554,-.265),(.159,1.851,.193),MOSS,ENAMEL)
        for j in range(7):
            billet((4.341,-1.31+1.54*j/6.,-.138),(.178 if j%3==0 else .094,.045,.084),PALE,LIT)


def shutter():
    # The enamel float bears the same local crest as the lift. It rises out
    # of its gold seat on relief, uncovering the lit three-wave sight glass.
    for s in SIDES:
        x=.549*s
        billet((x,0,-.178),(.182,.246,.228),GOLD)
        billet((x,0,-.022),(.128,.125,.112),BRONZE)
    disc(O,.497,COPPER,ALLOY,.079,24)
    disc((0,0,.024),.431,"fff5ed",DYE,.056,24)
    race(.476,.019,.051,.056,GOLD,ALLOY,24)
    seal((0,0,.063),.345)
    for s in SIDES:
        with place((0,s*.408,.049),roll(pi*.25)):
            billet(O,(.069,.069,.037),MILK,LIT)


def gauge():
    relief([(-.073,-.079),(.187,0),(-.073,.079)],0,.074,MIST,LIGHT)
    billet((-.128,0,.012),(.163,.196,.091),COPPER)
