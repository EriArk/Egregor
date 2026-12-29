# SPDX-License-Identifier: GPL-3.0-or-later
"""A human-height reversible hydraulic helm. The front looks along deck -X."""
from mill import *

TEAL_INK = "16404e"


def face():
    # Pressure cabinet bolted through the apron. The pair of return lines
    # reach the bearing below the gearing rather than crossing the spokes.
    with place(HELM, VIEW):
        table((0,-.954,-.409), (1.02,.092,.60), GUN, ALLOY, .085,.018,2)
        plate_xy((0,-.402,-.468), (.8,1.15,.406), PAINT, COAT,.088)
        for s in SIDES:
            x = .443*s
            cyl((x,-.91,-.493), (x,.128,-.493), .05, BRASS, ALLOY, 10)
            for h in (-.89,-.69,-.5):
                cyl((x,h,-.493), (x,h+.045,-.493), .068, GUN, ENAMEL, 10)
            grease([(x,-.51,-.483),(x,-.51,-.36),(.43*s,-.484,-.256),
                    (.395*s,-.442,-.19),(.333*s,-.401,-.16),(.25*s,-.385,-.164)],.022)
        plate_xy((0,-.692,-.234), (.63,.409,.087), TEAL_INK, ENAMEL)
        stamp((0,-.703,-.17), .127)
        for s in SIDES:
            for j in range(4):
                with place((.227*s,-.788+.056*j,-.186), roll(-s*.23)):
                    box(O,(.104,.027,.029), BRASS, ALLOY,.005)

        # A shallow cast housing with a separate gasket and white water line.
        plate_xy((0,-.035,-.36), (1.055,.874,.357), GUN, ENAMEL, .132,.022)
        plate_xy((0,-.046,-.187), (1.026,.838,.047), BRASS, ALLOY,.117)
        plate_xy((0,-.046,-.166), (.986,.796,.026), PAINT, COAT,.101)
        for x in (-.44,.44):
            for y in (-.373,.27):
                stud((x,y,-.137),.018,NICKEL)
        disc((0,0,-.143),.266,TAR,PLAIN,.034,28)
        disc((0,-.356,-.135),.135,GUN,ENAMEL,.064,20)
        disc((0,-.356,-.076),.048,NICKEL,ALLOY,.091,12)
        # Drain cock and its inspection slots.
        plate_xy((.356,-.174,-.139), (.175,.381,.042),GUN,ENAMEL,.053)
        for j in range(4):
            box((.356,-.306+j*.042,-.11), (.119,.016,.012), IVORY,ENAMEL,0)
        disc((.356,-.078,-.083),.066,BRASS,ALLOY,.046,14)
        disc((.356,-.078,-.063),.046,VERMILION,ENAMEL,.02,14)

        # An oil sight behind the left spoke, with a guarded level tube.
        plate_xy((-.368,-.009,-.132),(.168,.474,.059),GUN,ENAMEL,.066)
        cyl((-.369,-.16,-.082),(-.369,.167,-.082),.031,SAFETY,ENAMEL,10)
        for y in (-.193,.135):
            cyl((-.369,y,-.082),(-.369,y+.057,-.082),.051,GOLD,ALLOY,10)
        for j in range(5):
            box((-.421,-.106+.055*j,-.091),(.034,.013,.019),IVORY,ENAMEL,0)
        # Keep the telegraph clear of the full handle sweep, including in
        # the low walking camera. Move the corresponding lamp to green only
        # when the motion reaches the actual stop.
        plate_xy((-.155,.403,-.212),(.646,.247,.281),GUN,ENAMEL,.085,.014)
        plate_xy((-.155,.408,-.066),(.627,.218,.025),BRASS,ALLOY,.08)
        plate_xy((-.155,.408,-.049),(.603,.197,.022),INK,ENAMEL,.077)
        for i, finish in enumerate((UP, SLEW, DOWN)):
            with place((-.356+.201*i,.408,-.02)):
                disc(O,.085,GOLD,ALLOY,.033,20)
                disc((0,0,.003),.075,TEAL_INK,PLAIN,.009,20)
                with place((0,0,.014), roll(-i*pi/2)):
                    if i == 1:
                        tube(arc_xy((-.006,.006,0),.043,2.31,6.42),.011,PAINT,finish,6)
                        chevron((.037,.025,0),.05,.023,.018,PAINT,finish)
                    else:
                        chevron((0,.027,0),.086,.035,.023,PAINT,finish)
                        box((0,-.009,0),(.023,.071,.008),PAINT,finish,0)
        for j in range(3):
            chevron((-.365,-.288-j*.039,-.141),.125,.026,.014,SAFETY,ENAMEL)

    with place(DIAL, VIEW):
        disc((0,0,-.057),.183,GUN,ENAMEL,.326,26)
        disc((0,0,-.021),.175,BRASS,ALLOY,.048,30)
        disc((0,0,-.012),.15,CREAM,ENAMEL,.022,30)
        race((0,0,-.013),.158,.015,.026,GOLD,ALLOY,32)
        race((0,0,-.008),.094,.012,.004,BLUE,ENAMEL,16,-1.79,.89)
        race((0,0,-.008),.094,.012,.004,VERMILION,ENAMEL,6,.98,1.79)
        for i in range(-10,11):
            with place((0,0,-.005), roll(i*.177)):
                box((0,.124,0),(.008 if i%5 else .014,.018 if i%5 else .029,.006),INK,ENAMEL,0)
        for h, w in ((-.057,.076),(-.074,.047),(-.091,.024)):
            box((0,h,-.004),(w,.008,.005),GUN,ENAMEL,0)
        stud((0,0,.019),.023,GOLD)

    # An adjustable deck lantern fastened to the pressure cabinet. Its
    # actual wick is the work light's origin, short of the operator.
    with place((1.12,1.718,-2.41)):
        tube([(.695,-.395,0),(.695,.048,0),(.664,.139,0),(.584,.208,0),
              (.485,.232,0),(.128,.232,0),(.044,.209,0),(0,.152,0),(0,.122,0)],
             .026,BRASS,ALLOY,8)
        cyl((.695,-.391,0),(.695,-.214,0),.047,GUN,ENAMEL,10)
        for x,y in ((.695,-.151),(.485,.232)):
            disc((x,y,.047),.05,GUN,ALLOY,.094,12)
            stud((x,y,.067),.024,NICKEL)
        turn(O,[(.05,.136),(.074,.127),(.131,.061),(.159,.044)],PAINT,COAT,16)
        cyl((0,.035,0),(0,.057,0),.134,GOLD,ALLOY,16)
        turn(O,[(-.102,.037),(-.075,.082),(.011,.091),(.055,.074)],"ffdb91",LIGHT,14)
        cyl((0,-.114,0),(0,-.086,0),.081,BRASS,ALLOY,14)
        for j in range(5):
            with place(O,yaw(tau*j/5)):
                bar((.069,-.092,0),(.106,.055,0),.012,.012,BRASS)


def wheel():
    # The 32-tooth annulus and 16-tooth pinion share a 356 mm centre distance.
    with place((0,0,-.102)):
        cog(32, .356*2/3, .039, 0.)
        for j in range(6):
            with place(O, roll(j*pi/3)):
                bar((0,.051,0),(0,.209,0),.033,.024,BRASS)
    disc((0,0,.148),.066,BRASS,ALLOY,.312,16)
    disc((0,0,.11),.101,GUN,ENAMEL,.079,24)
    race((0,0,.11),.087,.011,.02,GOLD)
    stud((0,0,.163),.04,NICKEL)
    disc((0,0,.169),.023,GUN,ALLOY,.013,16)
    box((0,0,.176),(.034,.009,.016),GOLD,ALLOY,.004)
    for j in range(6):
        with place(O, roll(j*pi/3)):
            fin([(.059,-.023),(.266,-.014),(.266,.014),(.059,.023)],.072,.052,PAINT,TRIM)
            box((.161,0,.103),(.144,.009,.009),IVORY,ALLOY,0)
            stud((.24,0,.122),.022)
    # Bent ash, worn at the inside edge. Brass ferrules at every spoke.
    for j in range(6):
        angle = j*pi/3
        tube(arc_xy((0,0,.078),.272,angle,angle+pi/3,8),.029,OAK,WOOD,8)
        tube(arc_xy((0,0,.078),.272,angle-.077,angle+.077,3),.032,GOLD,ALLOY,8)
    race((0,0,.079),.245,.012,.024,OILED,WOOD,36)
    for s in SIDES:
        with place((.235*s,0,0),PIN):
            turn(O, [(.088,.039),(.148,.039),(.168,.025),(.24,.025),
                     (.243,.039),(.254,.039)],BRASS,ALLOY,12)
            turn(O, [(.254,.035),(.273,.043),(.3,.039),(.348,.037),(.384,.043),
                     (.402,.034)],"bf582b",WOOD,14)
            turn(O, [(.4,.035),(.411,.036),(.417,.024)],GOLD,ALLOY,12)
            cyl((0,.416,0),(0,.421,0),.015,GUN,ALLOY,6)


def pinion():
    cog(16,.356/3,.038,pi/16,NICKEL)
    for i in range(3):
        with place(O,roll(i*tau/3)):
            box((0,.061,0),(.025,.07,.027),BRASS,ALLOY,.004)
    stud((0,0,.044),.029,GOLD)


def needle():
    fin([(-.021,-.027),(.021,-.027),(.002,.133)],0,.011,OXIDE)
    box((0,.058,.007),(.006,.097,.004),VERMILION,ENAMEL,0)
