# SPDX-License-Identifier: GPL-3.0-or-later
"""Arrival desk and freight room. The freight path at x=0 stays open."""
from hall.metalwork import *


def packet(p, w, h, d, paper, bow=False):
    # Local origin is the resting point. Banding crosses all four visible sides.
    with place(p):
        rounded((0, h*.5, 0), (w, h, d), paper, CANVAS, .019, .013, 3)
        for x in (-1, 1):
            box((x*w*.5, h*.48, 0), (.004, .021, d-.011), "edcf9d", CANVAS, 0)
        for z in (-1, 1):
            box((0, h*.48, z*d*.5), (w-.011, .021, .004), "edcf9d", CANVAS, 0)
            box((0, h*.495, z*(d*.5+.002)), (.022, h-.006, .005), "ffe7b8", CANVAS, 0)
        box((0, h, 0), (.022, .005, d-.011), "ffe7b8", CANVAS, 0)
        box((0, h*.47, d*.5+.006), (.041, .029, .008), "c68a5b", CANVAS, .004)
        with place((-.188*w, h*.315, d*.5+.006), roll(-.23)):
            box(O, (w*.203, h*.24, .006), "f6e2bf", CANVAS, .001)
            box((-.038*w, .036*h, .004), (.082*w, .025*h, .003), "9a6443", WOOD, 0)
        if bow:
            for s in (-1, 1):
                tube([(0,h*.49,d*.5+.011), (.03*s,h*.49+.031,d*.5+.022),
                      (.056*s,h*.49+.024,d*.5+.017), (.051*s,h*.49+.008,d*.5+.018),
                      (.014*s,h*.49,d*.5+.012), (.043*s,h*.49-.046,d*.5+.022)],
                     .004, "f5dcaf", CORD, 5)


def stockroom():
    # The back of the cabinet is also the back wall of the booth, facing the
    # pallet rack in the workroom. Each shelf is shallow enough to reach into.
    box((0, 1.113, -1.021), (2.201, 2.223, .081), NAVY, ENAMEL)
    plate((0, 1.267, -.977), (2.081, 1.503, .04), "502e25", WOOD, .125, .009, 5)
    plate((0, .306, -.866), (2.091, .619, .38), TEAL, ENAMEL, .071, .018)
    for y in (.638, .958, 1.28, 1.606, 1.922):
        box((0, y, -.809), (2.131, .037, .342), "a36541", WOOD, .009)
        box((0, y-.006, -.638), (2.127, .013, .009), BRASS, ALLOY, .003)
    for i in range(6):
        x = (i-2.5)*.421
        box((x, 1.28, -.805), (.027, 1.311, .349), WALNUT, WOOD, .007)
        for y in (.634, 1.915):
            rivet((x, y, -.627), .009)
    papers = ("c98c55", "e8b87f", "c28555", "d9a769", "b97951")
    for j, y in enumerate((.658, .978, 1.30, 1.626)):
        for i in range(5):
            if (j,i) in ((3,2), (2,0), (2,3), (1,4), (0,1)):
                continue
            k = 5*j+i
            w = (.275, .31, .193, .255, .335, .273)[k%6]
            h = (.19, .224, .151, .202, .233, .181)[(i+2*j)%6]
            x = (i-2)*.421+sin(1.9*k)*.02
            with place((x, y, -.784+.022*sin(3.*k)), yaw(.19*cos(4*k))):
                packet(O, w, h, .223, papers[(i+j*2)%5], j>1)
    # Clock above the handover, fitted inside the top centre pigeonhole.
    with place((0, 1.77, -.663)):
        disc(O, .129, BRASS, thickness=.075, n=28)
        disc((0, 0, .003), .118, NAVY, ENAMEL, n=28)
        dial(.106, .007, True)


def dial(radius, depth, clock=False):
    # Tick marks and a stationary weighing needle. The wall clock carries
    # separate live hands in hall.gd, driven by the same clock as the board.
    with place((0, 0, depth)):
        disc(O, radius, IVORY, ENAMEL, n=36)
        steps = 12 if clock else 40
        angle = tau if clock else 1.64*pi
        for i in range(steps if clock else steps+1):
            a = i*angle/steps - (0 if clock else .5*angle)
            long = clock or i%5==0
            with place((0, 0, .003), roll(a)):
                box((0, radius*(.78 if long else .824), 0),
                    (.006 if long else .003, radius*(.166 if long else .075), .003),
                    NAVY, ENAMEL, 0)
        if not clock:
            with place((0, 0, .006), roll(-.21)):
                box((0, radius*.31, 0), (.009, radius*.958, .008), "ae4738", ENAMEL, .002)
            disc((0, 0, .012), .012, BRASS, thickness=.009, n=12)
            plate((0, -.055, .006), (.058, .024, .006), TEAL, ENAMEL, .005, .002, 2)


def scales():
    # A hand-operated spring balance with a shallow flared pan, rolled lip
    # and a cream dial. Nothing extends over the public side of the worktop.
    rounded((0, .016, 0), (.391, .032, .282), NAVY, ENAMEL, .042, .009)
    rounded((0, .038, 0), (.366, .029, .265), BRASS, ALLOY, .053, .01)
    turn(O, [(.052,.136),(.068,.134),(.081,.111),(.095,.083),(.209,.068)],
         COPPER, ALLOY, 20, sc=(1.04,.83))
    with place((0, .227, 0), pitch(pi*.5)):
        turn(O, [(-.082,.105),(-.063,.128),(-.021,.141),(.067,.14),(.085,.132)],
             "495b55", ENAMEL, 32)
        turn(O, [(.047,.137),(.064,.145),(.085,.148),(.102,.136),(.106,.124)],
             BRASS, ALLOY, 32)
    with place((0,.227,.107)):
        dial(.123, .002)
        for s in (-1,1):
            rivet((s*.049, -.063, .004), .005)
    turn(O, [(.335,.057),(.363,.052),(.373,.037),(.391,.039),(.407,.094)], BRASS, ALLOY, 16)
    turn(O, [(.398,.081),(.421,.135),(.442,.187),(.455,.191),(.459,.187),(.449,.172),(.433,.084)],
         GILT, ALLOY, 28, sc=(1.128,.77))
    for s in (-1,1):
        rivet((s*.154,.043,.132), .008)


def bell():
    turn(O, [(.001,.105),(.009,.109),(.024,.102),(.032,.083)], NAVY, ENAMEL, 24)
    turn(O, [(.024,.093),(.03,.11),(.035,.108),(.041,.087)], BRASS, ALLOY, 24)
    turn(O, [(.043,.084),(.059,.084),(.081,.08),(.098,.07),(.111,.057),
             (.122,.039),(.128,.023),(.128,.014)], GILT, ALLOY, 28)
    turn(O, [(.128,.012),(.146,.011),(.151,.022),(.161,.023),(.165,.015)], COPPER, ALLOY, 16)


def scanner():
    rounded((0, .025, 0), (.183, .05, .165), DARK, ENAMEL, .044, .014)
    rounded((0, .059, 0), (.148, .029, .124), BRASS, ALLOY, .032, .009)
    with place((0,.171,0), roll(-.25)):
        plate(O, (.079, .254, .076), NAVY, ENAMEL, .038, .012)
        for i in range(5):
            box((-.037, -.047+i*.022, 0), (.013,.009,.062), "51606a", ENAMEL, .003)
        box((.055, .062, 0), (.045,.053,.05), COPPER, ALLOY, .009)
    with place((.047,.291,.02), yaw(.758)), place(O, pitch(.13)):
        rounded(O, (.111, .101, .241), NAVY, ENAMEL, .043, .027)
        plate((0, 0, .106), (.116,.088,.054), BRASS, ALLOY, .031, .01)
        plate((0, 0, .133), (.101,.076,.031), DARK, ENAMEL, .028, .008)
        plate((0, 0, .153), (.065,.023,.009), MINT, LIGHT, .009, .003, 2)
    tube([(-.01,.071,-.039),(-.066,.031,-.07),(-.116,.008,-.12),
          (-.148,.008,-.16),(-.154,.005,-.213),(-.14,-.014,-.227),(-.12,-.208,-.221)],
         .006, DARK, CORD, 6)


def desk():
    # Local surface height .645, shoulder of the shelf in front at .56.
    rounded((0, .043, .189), (2.273, .086, .522), NAVY, ENAMEL, .147, .011, 6)
    rounded((0, .083, .189), (2.297, .059, .535), BRASS, ALLOY, .161, .015, 6)
    rounded((0, .331, .188), (2.282, .465, .514), TEAL, ENAMEL, .144, .014, 6)
    rounded((0, .558, .188), (2.302, .042, .541), COPPER, ALLOY, .151, .012, 6)
    rounded((0, .596, .188), (2.333, .087, .574), BRASS, ALLOY, .169, .018, 6)
    rounded((0, .626, .188), (2.305, .038, .552), "ad7048", WOOD, .149, .012, 6)
    for s in (-1,1):
        for x in (.495, .949):
            box((s*x, .327, .446), (.01, .422, .007), DARK, ALLOY, .003)
            for y in (.151, .506):
                rivet((s*(x-.049), y, .449), .012)
    star((0,.33,.453),.119)
    with place((-.758,.645,.199), yaw(-.058)):
        scales()
    with place((.505,.645,.283)):
        bell()
    with place((.874,.645,.165)):
        scanner()
    # Slip pad and a ready parcel leave the centre free for the clerk's animation.
    with place((-.313,.645,.129), yaw(-.083)):
        box(O, (.23,.009,.182), "ede0c2", CANVAS, .003)
        box((-.062,.007,.012), (.024,.007,.172), TEAL, ENAMEL, .003)
        cyl((.057,.021,-.039), (.103,.016,.087), .008, NAVY, ENAMEL, 7)


def booth():
    # Front portal on the left of the through lane. Cubbies end behind the
    # clerk, without encroaching on the active pallet rack on the right wall.
    with place((1.88, 0, 20.48), yaw(pi)):
        for s in (-1, 1):
            box((s*1.145, 1.282, -.413), (.20, 2.564, 1.277), IVORY, ENAMEL, .009)
            plate((s*1.144, 1.1, -.351), (.216, 2.165, .776), TEAL, ENAMEL, .08, .01)
        box((0, 2.29, -.403), (2.108, .53, 1.282), IVORY, ENAMEL, .017)
        stockroom()
        for s in (-1, 1):
            with place((1.045*s, 0, -.224), yaw(-s*pi*.5)):
                plate((0, 1.358, .027), (.122,.575,.075), BRASS, ALLOY, .051, .014)
                plate((0, 1.358, .064), (.072,.439,.031), MILK, LIGHT, .029, .012)
        round_lamp((0,2.023,-.351), .268)
        # Standing platform at the staff side of the counter.
        rounded((0,.065,-.373), (2.089,.13,.643), "684233", WOOD, .031,.01)
        # Rolled canopy with a raised crown. The bronze return ties the
        # central key to the two sides of the pressure frame.
        plate((0,2.298,.284), (2.445,.508,.162), TEAL, ENAMEL, (.217,.217,.049,.049), .019, 6)
        plate((0,2.326,.365), (2.296,.34,.041), "184146", ENAMEL, .156, .013, 5)
        rim((0,2.326,.39), 2.217,.301,.128,.016,.027, COPPER, ALLOY, .007, 5)
        for side in (-1,1):
            plate((side*.736,2.357,.391), (.671,.038,.015), BRASS, ALLOY, .018,.004,3)
            plate((side*.713,2.357,.401), (.515,.014,.008), HONEY, LIT, .006,.003,2)
            for dx in (.272,.336):
                rivet((side*dx,2.349,.388), .014)
        arch((0,0,.322), 2.09, 2.076, .311, .357)
        desk()
        plaque((0,2.047,.412), 2.072, .389)
        parcel_icon((-.731, 2.04, .416), .218)
        dispatch_name((.198, 2.038, .416), .166)
        # Raised keystone seated on top of the dispatch plate.
        disc((0,2.333,.362), .201, TEAL, ENAMEL, .204, 36)
        star((0,2.333,.411), .167)
        with place((0,2.333,.427), pitch(pi*.5)):
            hoop(O, .146, .005, HONEY, LIGHT, 36, 6)
        # A low band protects the back of the sorting cabinet from hand trucks.
        with place((0, 0, -1.062), yaw(pi)):
            for y in (.238, 1.909):
                box((0, y, .01), (2.212, .068, .035), COPPER, ALLOY, .008)
            for s in (-1, 1):
                plate((.542*s, 1.068, .014), (.983, 1.489, .038), TEAL, ENAMEL, .106, .011)
                for i in range(4):
                    box((.53*s, .582+i*.081, .037), (.652, .041, .017), NAVY, ENAMEL, .005)
                plate((.153*s, 1.239, .049), (.059,.214,.061), BRASS, ALLOY, .019, .011)
            parcel_icon((0, 1.603, .049), .277)

def board():
    # The three timetable lines in this recess are live Label3Ds, updated only
    # when the regional second changes. The fascia contains no painted times.
    with place((-2.011, 1.109, 20.367), yaw(pi)):
        plate((0,0,-.124), (.817, 1.092, .239), TEAL, ENAMEL, .139, .02, 6)
        rim((0,0,.017), .711, .999, .084, .043, .091, COPPER, ALLOY, .014, 5)
        plate(O, (.733,1.01,.022), DARK, ENAMEL, .097, .008, 5)
        ferry_icon((0,.377,.018), .406)
        for y in (.287, -.348):
            box((0, y, .019), (.637, .013, .008), GILT, LIT, .003)
        for x in (-.269, .269):
            for y in (-.436, .452):
                rivet((x,y,.014),.012)
        for s in (-1,1):
            for i in range(2):
                plate((s*(.145+.048*i), -.426, .019), (.023,.026,.013),
                      MINT if i==1 else HONEY, LIT, .007, .003, 2)
        disc((0,-.424,.031),.036,BRASS,thickness=.028,n=15)
        disc((0,-.424,.033),.021,NAVY,ENAMEL,n=13)
        plate((0,-.538,-.114), (.55,.089,.186), COPPER, ALLOY, .021, .009)
    with place((-2.011, 1.997, 20.52), yaw(pi)):
        sconce(O)


def junction():
    # Pressure walls flank the actual straight-through route into the freight
    # bay. Personnel use the straight line x=.3, too. Keep its edge at x=.63.
    for lo, hi in ((-3.852,-1.2),(.63,.835),(2.925,3.852)):
        x = (lo+hi)*.5
        box((x, 1.34, 20.69), (hi-lo, 2.68, .311), IVORY, ENAMEL, 0)
        for s in (-1, 1):
            box((x, .088, 20.69+s*.147), (hi-lo, .176, .117), NAVY, ENAMEL, .012)
            box((x, .188, 20.69+s*.183), (hi-lo, .034, .049), BRASS, ALLOY, .007)
    box((-.285, 2.364, 20.69), (1.83, .632, .311), IVORY, ENAMEL, 0)
    with place((-.285, 0, 20.453), yaw(pi)):
        arch(O, 1.83, 2.048, .342, .269, False, "24474b")
        plate((0,2.258,.053), (.712,.224,.092), "214044", ENAMEL, .089, .012)
        parcel_icon((0,2.26,.102), .145)
        for s in (-1,1):
            plate((s*.191,2.258,.102), (.122,.024,.009), BRASS, ALLOY, .011, .003)
    with place((-.285,0,20.93)):
        arch(O, 1.83, 2.048, .342, .217, False)
        plaque((0,2.253,.091), 1.462, .285)
    with place((3.457,1.307,20.526), yaw(pi)):
        plate(O, (.607,2.098,.054), "c49264", ALLOY, .145, .009)
        plate((0,0,.021), (.579,2.074,.039), IVORY, ENAMEL, .138, .008)
        sconce((-.042,.757,.037))
    with place((-2.547,1.324,20.523), yaw(pi)):
        plate(O, (2.26,2.152,.027), "c49264", ALLOY, .36, .007, 6)
        plate((0,0,.013), (2.229,2.121,.028), IVORY, ENAMEL, .348, .007, 6)
        for y in (-.936,.936):
            for x in (-.929,0,.929):
                rivet((x,y,.029), .012)
    # Reverse face by the conveyor. Service hatch with bolted gaskets.
    with place((-2.555,1.268,20.847)):
        plate(O, (2.14,1.93,.043), TEAL, ENAMEL, .217, .014, 5)
        plate((0,0,.023), (2.021,1.809,.054), IVORY, ENAMEL, .184, .018, 5)
        for s in (-1,1):
            for y in (-.762, .762):
                rivet((s*.866,y,.051), .016)
        plate((0,-.344,.056), (1.652,.538,.068), NAVY, ENAMEL, .088, .012)
        for j in range(6):
            box((0,-.543+.08*j,.094), (1.486,.03,.029), STEEL, ALLOY, .009)
        sconce((0,.423,.057))
    board()

    # A common threshold with the western waiting lounge. The oblique sign is
    # visible from both the entry airlock and the direct route to the desk.
    box((-3.926,2.46,18.835), (.148,.44,3.47), TEAL, ENAMEL, 0)
    with place((-3.715,0,18.835), yaw(pi*.5)):
        arch(O, 3.47, 2.24, .45, .316)
        plaque((-.728,2.278,.091), 1.637,.247)
    with place((-4.041,0,18.835), yaw(-pi*.5)):
        arch(O, 3.47, 2.24, .45, .14, False)
        plaque((0,2.26,.082), 2.056,.32)
    with place((-3.042,2.213,18.777), yaw(2.336)):
        plaque(O, 1.893, .427)
        ferry_icon((-.251,-.019,.006), .862, True)
        for s in (-1,1):
            x = s*.694
            cyl((x, .188, -.059), (x, .365, -.059), .022, BRASS, ALLOY, 10)
            cyl((x, .29, -.059), (x, .352, -.059), .041, TEAL, ENAMEL, 12)
        with place((0,0,-.116), yaw(pi)):
            plate(O,(1.798,.361,.031), NAVY, ENAMEL, .079, .012)
            parcel_icon((-.228,0,.018), .212)
            stroke([(.112,0),(.453,0)], .034)
            stroke([(.332,.107),(.453,0),(.332,-.107)], .034)


def warehouse():
    # Shelf tops line up with station_rooms.sync_freight case bases at .16/.62.
    with place((3.607, 0, 22.38), yaw(-.5*pi)):
        for y in (.12,.58):
            rounded((0,y,0), (2.374,.08,.606), NAVY, ENAMEL, .056,.01)
            box((0,y,.304), (2.283,.036,.025), BRASS, ALLOY, .005)
        for side in (-1,1):
            x = side*1.152
            for y in (.104,.545,1.061):
                rounded((x,y,0), (.131,.043,.632), COPPER, ALLOY, .026, .01)
            plate((x,.572,0), (.065,1.144,.586), TEAL, ENAMEL, .023, .01)
            for y in (.163,.637,.989):
                rivet((x,y,.295), .014)
        plate((0,1.14,.006), (2.423,.187,.584), TEAL, ENAMEL, .089,.014)
        plate((0,1.145,.291), (1.777,.172,.057), DARK, ENAMEL, .069,.012)
        for s in (-1, 1):
            parcel_icon((s*1.014,1.148,.305),.121)
        for i in range(4):
            # Discrete bay lamps, never a stock indicator. Committed freight
            # keeps the existing dynamic amber seals and stock representation.
            box(((i-1.5)*.543,1.037,.174), (.3,.025,.053), "cee4cd", LIGHT,.005)
    with place((0, 0, 24.4)):
        rounded((0,.056,0), (2.178,.112,.623), NAVY, ENAMEL, .082,.016)
        rounded((0,.338,0), (2.207,.501,.644), TEAL, ENAMEL, .083,.014)
        rounded((0,.591,0), (2.202,.065,.654), BRASS, ALLOY, .084,.011)
        rounded((0,.647,0), (2.32,.087,.754), WALNUT, WOOD, .076,.012)
        for side in (0,pi):
            with place(O, yaw(side)):
                for i in (-1,0,1):
                    x = i*.662
                    plate((x,.341,.325), (.627,.363,.03), "1f4149", ENAMEL, .045, .008)
                    plate((x,.441,.344), (.203,.033,.039), BRASS, ALLOY, .014,.007)
                    box((x,.159,.339), (.419,.017,.013), HONEY, LIT, .004)
