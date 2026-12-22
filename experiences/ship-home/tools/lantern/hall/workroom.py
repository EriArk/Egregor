# SPDX-License-Identifier: GPL-3.0-or-later
"""Fitted housings for Lantern's live conveyor and salvage furnace.

The machines remain owned by station_work.gd and foundry_bench.gd. These
surrounds follow their dimensions, leaving the status text, moving parcel,
melt window and billet discharge visible throughout the complete cycle.
"""
from hall.metalwork import *


def furnace():
    # Actual metres after BENCH_SCALE = .58. Local +Z faces the approaching
    # visitor. The aperture centre is the same as foundry_bench's hot hub.
    rounded((0,.054,0), (2.167,.102,.666), NAVY, ENAMEL, .055,.016)
    rounded((0,.061,0), (2.18,.026,.672), COPPER, ALLOY, .057,.006)
    with place((-.464,.5162,0)):
        # Rolled casing protects the sides and the exposed back of the oven.
        plate(O, (1.124,.91,.547), TEAL, ENAMEL, .086, .018, 6)
        for s in (-1,1):
            x = s*.488
            plate((x,0,.273), (.091,.81,.022), BRASS, ALLOY,.029,.007)
            for y in (-.313,-.226,.226,.313):
                rivet((x,y,.29), .016, "915331")
            # Hydraulic riser and return bends sit over the active furnace.
            turn((x,0,-.133), [(.383,.074),(.426,.082),(.468,.079),
                 (.551,.081),(.58,.086),(.638,.077)], COPPER, ALLOY, 18)
            for y in (.484,.596):
                turn((x,y,-.133), [(0,.075),(.01,.082),(.043,.082),(.049,.074)], BRASS, ALLOY, 14)
            tube([(x,.623,-.133), (s*.478,.654,-.133), (s*.45,.666,-.133),
                  (s*.36,.67,-.133), (s*.203,.67,-.133), (s*.148,.654,-.133),
                  (s*.119,.614,-.133), (s*.119,.554,-.133)], .069, TEAL, ENAMEL, 14)
            cyl((x,.574,-.133), (s*.109,.574,-.133), .069, NAVY, ENAMEL, 14)
        rounded((0,.50,0), (.668,.132,.446), NAVY, ENAMEL, .075, .021)
        rounded((0,.55,0), (.663,.039,.443), BRASS, ALLOY, .067, .008)
        for i in range(6):
            box((-.217+.0868*i,.493,.222), (.044,.069,.018), TEAL, ENAMEL, .006)
        # Leave r=.242 clear for the existing molten glow. Metallic ribs
        # align with its real five grille bars, without hiding the aperture.
        with place(O, pitch(pi*.5)):
            turn(O, [(.254,.401),(.268,.423),(.283,.429),(.299,.415),
                 (.301,.379),(.29,.362)], NAVY, ENAMEL, 48, False)
            turn(O, [(.275,.391),(.3,.385),(.318,.377),(.32,.352),(.315,.333),
                 (.30,.322)], COPPER, ALLOY, 48, False)
            turn(O, [(.284,.334),(.301,.332),(.31,.321),(.316,.311),
                 (.316,.27),(.311,.256),(.303,.25)], "45585d", ALLOY, 48, False)
            hoop((0,.314,0), .311, .009, GILT, ALLOY, 48)
            hoop((0,.319,0), .252, .012, NAVY, ENAMEL, 48)
            for i in range(12):
                a = i*tau/12.
                turn((.359*cos(a),.318,.359*sin(a)), [(0,.019),(.011,.016)],
                     BRASS, ALLOY, 6)
        for i in range(-2,3):
            y = i*.07192
            w = max(.217,sqrt(.256**2-y*y))
            box((0,y,.329), (w*2,.029,.022), "405456", ALLOY,.007)
            box((0,y+.011,.339), (w*2-.017,.006,.006), BRASS, ALLOY, .002)
        # Service access seen from the rear of the table.
        with place((0,0,-.276), yaw(pi)):
            plate(O, (.951,.766,.032), COPPER, ALLOY,.106,.011)
            plate((0,0,.017), (.919,.732,.025), NAVY, ENAMEL,.086,.009)
            for i in range(7):
                box((0,(i-3)*.078,.039), (.717,.023,.044), "416668", ENAMEL,.009)
            for s in (-1,1):
                for y in (-.291, .291):
                    rivet((s*.404,y,.031),.017)

    # The display on its own two legs. The active status label is at z=.119
    # and the progress lamps at y=.513. The new frame clears them on all sides.
    for x in (.208,.936):
        turn((x,0,-.212), [(.081,.059),(.127,.062),(.151,.04),
             (.388,.039),(.427,.058),(.458,.058)], BRASS, ALLOY, 12)
    plate((.58,.661,-.094), (.996,.547,.378), TEAL, ENAMEL, .059,.018)
    rim((.58,.661,.129), .874,.419,.028,.038,.092, BRASS, ALLOY,.01,5)
    # Along the sides of the casing a rubber gasket keeps the screen recessed.
    for x in (.117,1.043):
        for y in (.447,.874):
            rivet((x,y,.128),.011)
    with place((.58,.661,-.286), yaw(pi)):
        plate(O, (.876,.396,.026), "214146", ENAMEL, .088,.01)
        for j in range(4):
            box((-.069,.099-.066*j,.018), (.559,.023,.024), STEEL, ALLOY,.006)
        star((.309,0,.016),.08,False)

    # Front and rear bearing rails, beyond the travel of the billet.
    for z in (-.123,.266):
        box((.55,.196,z), (1.002,.038,.043), BRASS, ALLOY,.009)
    for i in range(10):
        x = .1044+.09512*i
        cyl((x,.151,.258), (x,.151,.281), .031, NAVY, ENAMEL, 10)
        rivet((x,.151,.282),.015)
    for x in (.143, .943):
        turn((x,0,.279), [(.09,.032),(.197,.032)], COPPER, ALLOY,10)


def drawers():
    plate((0,.289,.567), (2.83,.507,.024), NAVY,ENAMEL,.016,.004,3)
    for col in range(-2,3):
        x = col*.56
        for y in (.17,.402):
            plate((x,y,.579), (.546,.218,.042), TEAL, ENAMEL,.039,.011,3)
            plate((x,y+.013,.601), (.272,.096,.019), NAVY, ENAMEL,.025,.006,3)
            tube([(x-.103,y+.023,.609), (x-.103,y+.023,.632),
                  (x-.092,y+.023,.641), (x+.092,y+.023,.641),
                  (x+.103,y+.023,.632), (x+.103,y+.023,.609)],.009, BRASS, ALLOY,6)
            for s in (-1,1):
                rivet((x+s*.216,y+.052,.602), .009)
        plate((x,.026,.579), (.318,.018,.015), HONEY, LIT,.008,.003,2)
    for s in (-1,1):
        plate((s*1.445,.289,.541), (.091,.5,.149), COPPER, ALLOY,.037,.012)
    box((0,.566,.64), (3.132,.078,.044), WALNUT, WOOD,.014)
    box((0,.588,.664), (3.118,.018,.014), BRASS, ALLOY,.005)


def conveyor():
    # Keep the original stock terminal front z=.386, live digits at z=.41
    # and the parcel's lateral stroke [-.444, 1.104] clear.
    plate((0,1.136,.094), (2.856,1.206,.026), "1b383e", ENAMEL,.081,.009)
    plate((-1.08,1.10,.117), (.669,1.004,.341), TEAL, ENAMEL,.059,.014)
    rim((-1.08,1.13,.397), .583,.824,.025,.032,.134, BRASS,ALLOY,.009,4)
    for x in (-1.377,-.783):
        for y in (.704,1.553):
            rivet((x,y,.399),.009)
    for i in range(14):
        x = -.621+i*.151
        # The rims are outside the working roller surface. Avoid covering the
        # contact between the parcel and the conveyor belt.
        disc((x,.64,.548), .053, TEAL, ENAMEL,.014,14)
        disc((x,.64,.554), .035, BRASS, ALLOY,.01,12)
        rivet((x,.64,.555),.013,"78462c")
    for x in (.09,.56):
        box((x,.957,.163), (.074,.70,.089), COPPER, ALLOY,.009)
        plate((x,1.298,.352), (.094,.084,.484), TEAL, ENAMEL,.026,.011)
        box((x,1.244,.35), (.076,.021,.371), MINT, LIGHT,.006)
        rivet((x,1.298,.595), .012)
    for y in (1.51,1.63):
        cyl((-.701,y,.154), (1.421,y,.154), .044, COPPER, ALLOY,14)
        for x in (-.54,.04,1.2):
            cyl((x,y,.154), (x+.067,y,.154), .057, BRASS, ALLOY,14)
    for side in (-1,1):
        x = 1.48*side
        plate((x,1.0,.161), (.143,2.031,.312), TEAL, ENAMEL,.051,.017)
        cyl((x,.168,.337), (x,1.924,.337), .039, COPPER, ALLOY,14)
        for y in (.32,.66,1.45,1.86):
            turn((x,y,.337), [(-.014,.048),(0,.055),(.055,.055),(.069,.046)],
                 BRASS, ALLOY,14)
    drawers()

    # Enamel cap returns down both sides. The existing DISPATCH lettering
    # sits in front of the recessed face at z=.542.
    plate((0,1.89,.254), (3.196,.276,.55), TEAL, ENAMEL,.10,.017,5)
    plate((0,1.89,.532), (3.112,.23,.012), NAVY, ENAMEL,.072,.005,5)
    rim((0,1.89,.553), 3.057,.21,.071,.027,.067, BRASS,ALLOY,.008,5)
    for s in (-1,1):
        parcel_icon((s*1.244,1.89,.546),.127)
        rivet((s*1.458,1.89,.542),.013)
    for x in (-.923,0,.923):
        rounded((x,1.748,.38), (.794,.049,.195), HONEY,LIGHT,.052,.014)


def machines():
    with place((0,.696,24.4), yaw(pi)):
        furnace()
    with place((-3.91,0,22.88), yaw(pi*.5)):
        conveyor()
