# SPDX-License-Identifier: GPL-3.0-or-later
"""Human-sized joinery fitted to the left cottage door and its right-hand
kitchen window. Origin on the flush deck. The front wall is at Z = 0."""
from math import cos, pi, sin, tau

import kit as k
from kit import (ALLOY, CANVAS, CORE, CORD, ENAMEL, GOLD, LIGHT, MIDDLE, NEAR, O, POT, SIDES,
                 SKYLINE, WOOD, Z, box, cyl, ell, f, level, pitch, place, quad, roll, tube, turn)
from pottery import (AQUA, BRONZE, CREAM, GUILD, HONEY, KETTLE, KITCHEN, LINEN, NIGHT, RED, SILK,
                     VAPOUR, WALNUT, WHITE, arc, batten, bulb, cabochon, cord, flower, fold,
                     leaf, roundel, spar, spray)

ENAMELS = {"terrace": "226553", "basin": "344673", "estuary": "17515a"}


def tea_lamp():
    """Spun-glass teapot. A dark lip and an open return on the handle
    read against a backlit wall as well as under the shade of a dormer."""
    with level(CORE), place((-.021, 1.659, .394)):
        turn(O, [(-.197, .169), (-.18, .188), (-.149, .165)], NIGHT, ENAMEL, 12,
             sc=(1., .65))
        with f.hanging(KETTLE):
            turn(O, [(-.158, .147), (-.121, .201), (-.054, .24), (.05, .228),
                     (.113, .179), (.131, .154)], "ffdc7a", LIGHT, 16, sc=(1., .58))
        # A narrowing throat opens out into the rolled brass lip.
        path = [(.19, -.052, 0), (.256, -.027, 0), (.301, .039, 0),
                (.33, .122, 0), (.381, .162, 0), (.441, .182, 0)]
        tube(path, [.078, .07, .057, .042, .032, .046], HONEY, ALLOY, 8)
        cyl((.425, .176, 0), (.45, .186, 0), .052, RED, ENAMEL, 8)
        tube([(-.178, .093, 0), (-.27, .137, 0), (-.351, .11, 0),
              (-.386, .05, 0), (-.378, -.027, 0), (-.31, -.081, 0),
              (-.188, -.107, 0)], .034, GOLD, ALLOY, 7)
        turn(O, [(.116, .159), (.132, .195), (.15, .166), (.19, .072)],
             RED, ENAMEL, 12, sc=(1., .69))
        turn(O, [(.182, .038), (.207, .055), (.234, .041), (.242, .021)],
             GOLD, ALLOY, 8)
    with level(MIDDLE), place((-.021, 1.659, .394)):
        for y, r in [(.131, .195), (-.164, .183)]:
            turn(O, [(y-.008, r), (y+.008, r)], HONEY, ALLOY, 14, sc=(1., .69))
        cabochon((0, -.006, .142), .082, RED, ENAMEL)
        with place((0, -.006, .15), roll(pi*.25)):
            batten(O, (.072, .072, .014), HONEY, LIGHT)
        # Paired filigree curls are attached at the spout. Their tips
        # sway on spring wire, without alpha blending or a particle emitter.
        with f.hanging(VAPOUR):
            for j in range(2):
                tube([(.446 - j*.032 - .075*i/10 + .038*sin(i*.75),
                       .181 + i*(.029 if j else .039), .015+j*.029)
                      for i in range(11)],
                     [.019*(1.-.046*i) for i in range(11)], "fff1b8", LIGHT, 5)
    with level(NEAR), place((-.021, 1.659, .394)):
        for s in SIDES:
            tube([(s*x, y, z) for x, y, z in [(.109, -.147, .066), (.157, -.092, .092),
                  (.179, -.047, .094), (.17, .052, .09), (.132, .112, .075)]],
                 .009, GOLD, ALLOY, 5)
        roundel((0, -.006, .151), .079, .008, GOLD, 12)
        for j in range(8):
            a = j*tau/8
            cabochon((.111*cos(a), -.006+.104*sin(a), .119), .011, BRONZE, n=5, depth=.005)


def cornice(style, enamel):
    # One continuous base stands on the original short canopy. No uprights
    # in the landing. Match rounded petals, lifted prow or stepped metalwork.
    with level(CORE):
        batten((0, 1.433, .178), (1.092, .06, .68), WALNUT)
        batten((0, 1.475, .194), (1.036, .031, .59), enamel, ENAMEL)
        if style == "terrace":
            cabochon((0, 1.696, .264), .407, enamel, ENAMEL, 16, .061)
            batten((0, 1.593, .213), (.929, .256, .117), enamel, ENAMEL)
            tube(arc((0, 1.697, .271), .437, .436), .047, WALNUT, WOOD, 7)
        elif style == "estuary":
            # A cambered transom with the curls of a small river launch.
            batten((0, 1.689, .226), (.936, .438, .119), enamel, ENAMEL)
            for s in SIDES:
                spar((0, 1.921, .23), (s*.536, 1.838, .23), .138, enamel, ENAMEL)
                tube([(0, 1.998, .237), (.18*s, 1.982, .237), (.386*s, 1.924, .24),
                      (.54*s, 1.951, .236), (.643*s, 2.062, .241)], .048, WALNUT, WOOD, 6)
        else:
            batten((0, 1.685, .222), (.912, .415, .113), enamel, ENAMEL)
            for s in SIDES:
                spar((0, 2.032, .231), (.46*s, 1.796, .231), .206, enamel, ENAMEL)
                spar((0, 2.147, .229), (.572*s, 1.869, .229), .076, BRONZE, ALLOY)
    with level(MIDDLE):
        batten((0, 1.427, .519), (1.083, .027, .034), GOLD, ALLOY)
        for s in SIDES:
            x = .425*s
            spar((x, 1.217, -.052), (x, 1.422, .475), .057)
            tube([(x, 1.237, -.023), (x, 1.228, .092), (x, 1.264, .177),
                  (x, 1.331, .184), (x, 1.339, .105)], .012, GOLD, ALLOY, 5)
            if style == "terrace":
                tube(arc((0, 1.697, .31), .431, .433, 8, (s+1)*pi/4, (s+3)*pi/4),
                     .014, HONEY, ALLOY, 5)
                for j in range(4):
                    a = .19+j*.331
                    flower((.423*s*cos(a), 1.697+.428*sin(a), .331), .046, "ffa04d")
            elif style == "estuary":
                cyl((s*.574, 1.97, .265), (s*.574, 1.717, .265), .009, GOLD, ALLOY, 5)
                bulb((s*.574, 1.674, .265), .045, "81ece1")
                cabochon((s*.637, 2.047, .255), .06, GOLD, n=8)
            else:
                for i in range(4):
                    with place((s*(.136+.11*i), 2.077-.053*i, .281), roll(.785)):
                        batten(O, (.059, .059, .022), "91ffef", LIGHT)
                cabochon((s*.497, 1.755, .24), .083, GOLD, n=6)


def runner(enamel):
    """The border follows deck Y, above the nail heads. No step collision."""
    # At 40 m the runner is just a patch of colour. Keep its footprint
    # when the individual knots and the brass edging disappear.
    with level(SKYLINE), f.hanging(LINEN):
        batten((0, .009, .421), (.98, .011, .792), SILK, CANVAS)
    with level(MIDDLE):
        batten((0, .005, .416), (.993, .008, .754), WALNUT)
        with f.hanging(LINEN):
            batten((0, .011, .419), (.956, .006, .716), "dbc49c", CANVAS)
        for s in SIDES:
            batten((s*.42, .016, .413), (.035, .005, .66), "efba7f", CANVAS)
            batten((0, .016, .409+s*.304), (.85, .005, .028), "efba7f", CANVAS)
    with level(NEAR):
        for j in range(-11, 12):
            batten((j*.039, .008, .815), (.024, .007, .087 if j%2 else .062), SILK, CANVAS)
        for j in range(-2, 3):
            with place((j*.145, .015, .432), k.yaw(pi/4)):
                size = .19 if j == 0 else .086
                batten(O, (size, .005, size), CREAM, CANVAS)
                batten((0, .004, 0), (size*.67, .004, size*.67), enamel, CANVAS)


def welcome(style):
    # A strip between the hinge stile and the existing corner post.
    # Brackets sit on the wall. Keep everything out of the door swing.
    x = -.619
    with level(MIDDLE):
        batten((x, .703, .051), (.088, .978, .092), WALNUT)
        for y in (.258, 1.167):
            batten((x, y, .121), (.116, .054, .246), GOLD, ALLOY)
        if style == "terrace":
            turn((x, .283, .158), [(0, .073), (.131, .102), (.153, .113)], "b94924", POT, 9)
            spray((x, .409, .162), .684, "638341", "ffd972")
            spray((x, 1.18, .222), -.314, "8aac44", "ff9677")
        elif style == "estuary":
            for j in range(5):
                y = .293+j*.174
                ell((x, y+.077, .167), (.084, .094, .068), CREAM if j%2 else RED, POT, 8, 5)
                tube([(x-.105, y, .144), (x, y+.082, .242), (x+.105, y+.174, .144)],
                     .011, GOLD, ALLOY, 5)
                tube([(x+.105, y, .144), (x, y+.082, .242), (x-.105, y+.174, .144)],
                     .011, GOLD, ALLOY, 5)
        else:
            cyl((x, .284, .19), (x, 1.149, .19), .015, BRONZE, ALLOY, 6)
            for j in range(4):
                y = .324+j*.209
                turn((x, y, .186), [(0, .029), (.062, .084), (.094, .092), (.103, .074),
                     (.042, .043)], GOLD, ALLOY, 8)
                ell((x, y+.14, .189), (.03, .042, .03), "85eaea", LIGHT, 6, 4)


def porch(style):
    enamel = ENAMELS[style]
    # Leave the projecting ridge cap behind the weather shield. The two
    # struts start on the original door posts, above the pilot's head.
    with place((0, 0, .148)):
        cornice(style, enamel)
        tea_lamp()
    runner(enamel)
    welcome(style)
    with level(CORE):
        for s in SIDES:
            box((s*.409, .671, .114), (.102, 1.342, .109), enamel, ENAMEL, .012)
        batten((0, 1.249, .077), (.889, .097, .131), WALNUT)
    with level(MIDDLE):
        for s in SIDES:
            x = s*.416
            batten((x, .663, .177), (.022, 1.173, .021), GOLD, ALLOY)
            for y in [.118, 1.144, 1.221]:
                batten((x, y, .121), (.122, .043, .151), GOLD, ALLOY)
            # Warm light behind the two original panes. Keep the brasswork.
            for y in [.778, .916]:
                batten((s*.103, y, .126), (.17, .121, .006), "ffba5d", LIGHT)
            with f.hanging(LINEN):
                batten((x, .657, .19), (.049, .199, .016), SILK, ENAMEL)
            cabochon((x, .65, .204), .041, HONEY, LIGHT, n=8)
        batten((0, .37, .123), (.373, .033, .02), GOLD, ALLOY)
        k.diamond((0, .37, .139), .138, BRONZE)
        k.diamond((0, .37, .156), .084, HONEY, LIGHT)
    with level(NEAR):
        for j in range(-3, 4):
            x = .108 * j
            with f.hanging(GUILD if j%2 else LINEN):
                batten((x, 1.248, .158), (.101, .065, .018), WHITE, ENAMEL)
            cabochon((x, 1.248, .175), .019, GOLD, n=6)
        for s in SIDES:
            for y in [.211, .498, .821, 1.073]:
                k.diamond((s*.416, y, .195), .038, CREAM, ALLOY)

    # From the quay the stitched hems resolve to a single strip of brass.
    # Keep the warm panes, crest and wall hanger in the small silhouette.
    if style != "basin":
        with level(SKYLINE):
            batten((-.619, .703, .155), (.187, .99, .192),
                   "689347" if style == "terrace" else RED, ENAMEL)
            batten((0, .847, .128), (.386, .261, .031), HONEY, LIGHT)
            batten((0, .37, .144), (.383, .089, .053), GOLD, ALLOY)
            for s in SIDES:
                batten((s*.414, .657, .181), (.071, 1.169, .069), GOLD, ALLOY)
                spar((s*.425, 1.222, .115), (s*.425, 1.417, .626), .076)
                cabochon((s*.416, .65, .212), .063, HONEY, LIGHT, n=5)


def bowl(p, tint, r=.067):
    with place(p):
        turn(O, [(0, r*.56), (.014, r*.63), (r*.7, r), (r*.77, r*.86),
                 (r*.52, r*.72)], tint, POT, 10)
        cyl((0, r*.7, 0), (0, r*.78, 0), r, GOLD, ALLOY, 10)


def kitchen_bay():
    # The street-facing wall of a cottage has no visible casement. Supply
    # all four reveals, the projecting sill and integral trough. Match
    # the 781 x 632 mm proportions of the village's shuttered side windows.
    with level(CORE):
        batten((0, .815, .044), (.927, .778, .071), WALNUT)
        for s in SIDES:
            batten((s*.406, .822, .089), (.074, .717, .119), NIGHT, ENAMEL)
            batten((0, .822+s*.321, .099), (.878, .058, .138), NIGHT, ENAMEL)
        batten((0, .506, .112), (.999, .081, .211), WALNUT)
        batten((0, .214, .142), (.938, .168, .288), "934523", POT)
        batten((0, .288, .161), (1.01, .046, .304), "dc8046", POT)
    with level(MIDDLE):
        for s in SIDES:
            x = s*.513
            # Warm and cool slats, close to the wall behind the old lamp.
            batten((x, .823, .057), (.137, .608, .052), WALNUT)
            with f.hanging(LINEN):
                for j in range(7):
                    with place((x, .572+j*.083, .092), pitch(-.31)):
                        batten(O, (.139, .067, .035), SILK, ENAMEL)
            batten((s*.402, .855, .153), (.024, .566, .024), GOLD, ALLOY)
            batten((s*.131, .826, .113), (.021, .592, .042), CREAM)
            batten((s*.38, .217, .161), (.041, .19, .321), GOLD, ALLOY)
            for y in [.596, 1.045]:
                batten((x, y, .121), (.151, .031, .025), GOLD, ALLOY)
        batten((0, .952, .114), (.782, .024, .051), CREAM)
        batten((0, .321, .176), (.903, .035, .189), "4b3928")
        for i in range(5):
            x = .196*(i-2)
            for s in SIDES:
                leaf((x, .307, .202), (.102*s, .112, .089), .056, "608838")
                leaf((x, .329, .289), (.062*s, -.051, .038), .027, "8eaa36")
            flower((x, .379+.021*cos(i*3), .3), .055 if i%2 else .074,
                   "ffd861" if i%2 else "ee7657")
    with level(NEAR):
        for s in SIDES:
            cabochon((s*.38, .218, .329), .017, HONEY, n=7)
            spar((s*.4, .128, .042), (s*.4, .143, .228), .056)
        for i in range(7):
            batten(((i-3)*.11, .177, .292), (.061, .019, .014), BRONZE, ALLOY)


def banquet(progress):
    kitchen_bay()
    with level(CORE):
        with f.hanging(KITCHEN):
            quad((-.369, .479, .084), (.369, .479, .084),
                 (.369, 1.063, .084), (-.369, 1.063, .084), Z, AQUA, CORD)
        batten((0, 1.197, .158), (1.29, .073, .112), NIGHT, ENAMEL)
    with level(MIDDLE):
        for s in SIDES:
            x = .56*s
            spar((x, 1.17, .054), (x, 1.287, .35), .034, BRONZE, ALLOY)
        cyl((-.651, 1.299, .333), (.651, 1.299, .333), .018, BRONZE, ALLOY, 8)
        for i in range(5):
            x = (i-2)*.236
            with place((x, 1.327, .178), pitch(.209)):
                if i%2:
                    batten(O, (.235, .028, .35), CREAM, CANVAS)
                else:
                    with f.hanging(LINEN):
                        batten(O, (.235, .028, .35), WHITE, CANVAS)
        with f.hanging(GUILD):
            batten((0, .223, .304), (1., .052, .046), WHITE, ENAMEL)
        # A pair of forged brackets hold a narrow outside shelf.
        box((0, .548, .226), (1.015, .051, .198), WALNUT, WOOD, .009)
        batten((0, .553, .326), (1., .021, .016), GOLD, ALLOY)
        for s in SIDES:
            spar((s*.447, .428, .076), (s*.447, .537, .29), .036, BRONZE, ALLOY)
    with level(SKYLINE):
        with f.hanging(LINEN):
            batten((0, 1.252, .193), (1.242, .147, .332), WHITE, CANVAS)
        batten((0, .541, .215), (1.017, .073, .245), WALNUT)
        batten((0, .229, .299), (.976, .051, .056), GOLD, ALLOY)
        if progress == 0:
            batten((0, .697, .237), (.824, .173, .179), "628045", ENAMEL)
        elif progress == 1:
            batten((-.303, .692, .23), (.176, .217, .178), CREAM, POT)
            batten((.174, 1.126, .326), (.749, .142, .041), GOLD, ALLOY)
        else:
            batten((0, .51, .32), (.978, .236, .077), RED, CANVAS)
            for s in SIDES:
                batten((s*.284, 1.084, .344), (.312, .117, .117), HONEY, LIGHT)
    if progress == 0:
        with level(MIDDLE):
            fold((-.58, 1.292, .337), (-.137, 1.292, .337), .166, scallop=.072)
            fold((.137, 1.292, .337), (.58, 1.292, .337), .166, scallop=.072)
            for j in range(3):
                x = (j-1)*.298
                turn((x, .574, .235), [(0, .058), (.096, .084), (.104, .09)], RED, POT, 7)
                spray((x, .666, .231), .144, ["63823a", "387862", "829a52"][j], "ff9167" if j == 1 else None)
    elif progress == 1:
        with level(MIDDLE):
            fold((-.576, 1.292, .339), (-.212, 1.292, .339), .363, slope=-.181)
            for j in range(4):
                x = -.102 + j*.193
                cyl((x, 1.292, .331), (x, 1.039, .329), .012, GOLD, ALLOY, 6)
                ell((x, 1.013, .332), (.054, .072, .021), GOLD if j%2 else BRONZE, ALLOY, 7, 4)
            turn((-.31, .574, .221), [(0, .093), (.171, .104), (.195, .077),
                 (.236, .066), (.245, .084)], "eddca2", POT, 10)
            bowl((.221, .574, .214), "298787", .123)
            spar((.25, .64, .22), (.365, .861, .247), .03)
            for j in range(3):
                ell((-.13+.063*j, .603, .24), (.044, .04, .042), "ffb743", POT, 6, 4)
    else:
        with level(MIDDLE):
            cord((-.607, 1.277, .338), (.607, 1.277, .338), .137)
            for j in range(-3, 4):
                x = j*.169
                y = 1.15+.131*(x/.6)**2
                if j%2:
                    bulb((x, y-.096, .347), .077, "ff9351" if abs(j) == 3 else "ffd87a")
                else:
                    fold((x-.074, y, .345), (x+.074, y, .345), .218, curve=.01, scallop=.076)
            fold((-.497, .564, .341), (.497, .564, .341), .118, curve=.011, scallop=.036, n=14)
            for s in SIDES:
                bowl((s*.315, .576, .23), "eae3b4", .086)
                bowl((s*.315, .604, .23), "c45432", .085)
                for j in range(2):
                    cyl((s*.25+j*.017, .647, .23), (s*.391+j*.017, .786, .219), .006, GOLD, ALLOY, 5)
            bowl((0, .574, .225), "289085", .127)
            for j in range(7):
                a = tau*j/7
                ell((.079*cos(a), .678, .225+.068*sin(a)), (.047, .044, .047),
                    HONEY if j%3 else RED, POT, 7, 4)
            ell((0, .719, .223), (.056, .052, .053), RED, POT, 8, 4)
    with level(NEAR):
        for s in SIDES:
            spray((s*.59, 1.282, .264), -.35, "689741", "ffce72" if progress else None)
            cabochon((s*.62, 1.295, .35), .038, GOLD, n=8)
            if progress == 2:
                flower((s*.47, .403, .352), .077, "ffa654")
