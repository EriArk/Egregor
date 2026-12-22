# SPDX-License-Identifier: GPL-3.0-or-later
"""Sliding pressure leaves, paired lobbies and the two live service terminals."""
from hall.metalwork import *


def leaf():
    """Starboard leaf. Y-rotation gives the opposite hand without scaling physics."""
    # Centre of the body remains the centre of the existing .98 × 1.92 × .14 box.
    # A real aperture lines up with both the pilot and the shorter staff's eyes.
    for y, h in ((-.481, .958), (.729, .462)):
        box((0, y, 0), (.98, h, .124), NAVY, ENAMEL, 0)
    for side in (-1, 1):
        box((side*.389, .248, 0), (.202, .50, .124), NAVY, ENAMEL, 0)
    for face in (-1, 1):
        with place(O, yaw(pi if face<0 else 0)):
            corners((0, .248, .061), .576, .50, .144, NAVY)
            rim((0, .248, .078), .576, .50, .144, .053, .08, BRASS, ALLOY, .013)
            rim((0, .248, .072), .668, .592, .19, .037, .041, TEAL, ENAMEL, .011)
            plate((0, .753, .062), (.847, .291, .046), IVORY, ENAMEL, .064, .01)
            plate((0, -.507, .062), (.847, .793, .046), IVORY, ENAMEL, .074, .012)
            plate((0, -.776, .087), (.648, .139, .02), TEAL, ENAMEL, .05, .006)
            for line in (-.035, 0, .035):
                box((0, -.776+line, .098), (.516, .015, .007), DARK, ALLOY, .002)
            for s in (-1, 1):
                plate((s*.399, .245, .065), (.069, .683, .049), TEAL, ENAMEL, .03, .008)
                for y in (-.811, -.19, .749):
                    rivet((s*.349, y, .086), .015, BRASS)
            box((-face*.451, 0, .07), (.029, 1.846, .019), COPPER, ALLOY, .008)
            plate((0, .754, .086), (.43, .082, .016), NAVY, ENAMEL, .029, .006, 2)
            plate((0, .754, .095), (.352, .033, .01), MINT, LIGHT, .014, .004, 2)
            for j in range(2):
                with place((-face*(.066+j*.127), -.380, .087)):
                    stroke([(-face*.047, .102), (face*.041, 0), (-face*.047, -.102)],
                           .027, TEAL, ENAMEL)
            plate((-face*.319, -.38, .091), (.079, .28, .036), COPPER, ALLOY, .039, .011)
            plate((-face*.319, -.38, .11), (.022, .163, .012), MINT, LIGHT, .01, .004, 2)
    m = meshes[GLASS]
    m.quad(*[m.vertex((x*.288, .248+y*.25, 0),
                          Z, "68acb4", .5+.5*x, .5+.5*y)
                 for x,y in ((-1,-1),(1,-1),(1,1),(-1,1))])


def surround(z):
    outer = z < 11.
    w = 1.84 if outer else 4.
    # The panels in the pocket are separated by the travelling door's thickness.
    for face in (-1, 1):
        with place((0, 0, z), yaw(pi if face<0 else 0)):
            for s in (-1, 1):
                if outer:
                    box((s*(w+.98)*.5, 1.34, .143), (w-.98, 2.68, .054), IVORY, ENAMEL, 0)
                    box((s*1.96, 1.01, .119), (.24, 2.02, .039), TEAL, ENAMEL, 0)
                else:
                    # Two open doors lead into the side cabins. Their inner
                    # cheeks also enclose the sliding vestibule door pockets.
                    box((s*1.65, 1.34, .143), (1.34, 2.68, .054), IVORY, ENAMEL, 0)
                    box((s*3.8, 1.34, .143), (.4, 2.68, .054), IVORY, ENAMEL, 0)
                    box((s*2.96, 2.3, .143), (1.28, .76, .054), IVORY, ENAMEL, 0)
                    if face<0:
                        arch((s*2.96, 0, .241), 1.28, 1.92, .246, .249, False)
            box((0, 2.30, .143), (1.96, .76, .054), IVORY, ENAMEL, 0)
            # Leave the approach façade in the exterior kit's hands.
            if outer and face<0:
                corners((0, .835, .17), 1.96, 2.17, (.282,.282,0,0), TEAL)
                continue
            arch((0, 0, .274), 1.96, 1.92, .282, .173, True)
            plaque((0, 2.233, .297), 1.674, .305)
            for s in (-1,1):
                for k in range(3):
                    with place((s*(.924+.084*k), 2.233, .192), roll(s*.415)):
                        box(O, (.034, .155, .033), BRASS, ALLOY, .009)
                if face<0 or outer:
                    box((s*1.506, .135, .178), (.546, .27, .069), TEAL, ENAMEL)
                    plate((s*1.398, 1.03, .177), (.331, 1.24, .063), TEAL, ENAMEL, .103, .009)
                    plate((s*1.398, 1.027, .209), (.225, 1.132, .048), BRASS, ALLOY, .084, .009)
                    plate((s*1.398, 1.027, .241), (.092, .944, .043), MILK, LIGHT, .044, .011)
                    for y in (.537, 1.513):
                        rivet((s*1.478, y, .236), .012)
                else:
                    return_wall(s)
    box((0, 2.30, z), (w*2, .76, .232), NAVY, ENAMEL, 0)
    for s in (-1, 1):
        if outer:
            box((2.066*s, 1.01, z), (.028, 2.02, .227), TEAL, ENAMEL, 0)
        else:
            box((2.22*s, .96, z), (.2, 1.92, .25), TEAL, ENAMEL, 0)
            box((3.8*s, .96, z), (.4, 1.92, .25), TEAL, ENAMEL, 0)


def sprout():
    stroke([(-.113,-.101),(.113,-.101)], .011, GILT)
    stroke([(0,-.094),(0,-.031),(.016,.032)], .017, MINT)
    for s in (-1, 1):
        with place((0, .001 if s>0 else -.043, 0)):
            stroke([(0,0),(.001*s,.035),(.025*s,.069),(.06*s,.089),
                    (.123*s,.102),(.112*s,.06),(.085*s,.023),(.056*s,.007),
                    (.028*s,.001),(0,0)], .012, MINT)
            stroke([(.009*s,.011),(.076*s,.065)], .011, MINT)


def sensor():
    stroke([(-.108,-.102),(.053,-.102)], .014, GILT)
    stroke([(-.064,-.098),(-.032,-.049)], .024)
    stroke([(-.121,.061),(-.106,.002),(-.083,-.03),(-.05,-.055),
            (.011,-.072),(.057,-.067),(-.121,.061)], .014)
    stroke([(-.08,.035),(-.017,.063),(.019,-.038)], .009)
    disc((-.017,.063,.002), .016, MILK, LIGHT, .003, 10)
    for r in (.057, .095, .133):
        stroke([(-.017+r*cos(.15+i*.113), .063+r*sin(.15+i*.113))
                for i in range(7)], .011, MINT)


def return_wall(side):
    # An illuminated medallion makes each open front cabin distinct from the
    # double pressure doors. No passage connects either cabin to the airlock.
    with place((side*2.96, 0, .284)):
        arch(O, 1.28, 1.92, .246, .298, False)
        plaque((0, 2.118, .088), 1.097, .239)
        for s in (-1,1):
            plate((s*.335,2.118,.093), (.179,.018,.01), GILT, LIT, .008,.003,2)
        disc((0,2.118,.092), .204, COPPER, thickness=.113, n=36)
        disc((0,2.118,.104), .185, BRASS, thickness=.03, n=36)
        disc((0,2.118,.108), .169, DARK, ENAMEL, thickness=.019, n=36)
        with place((0,2.118,.113)):
            if side < 0:
                sprout()
            else:
                sensor()
        for z in (-.386,-.182):
            box((0,.008,z),(1.278,.009,.022),BRASS,ALLOY,.003)
    with place((side*1.65, 0, 0)):
        box((0,.105,.174), (1.11,.21,.086), NAVY, ENAMEL)
        box((0,.226,.207), (1.057,.032,.034), BRASS, ALLOY,.006)
        plate((0,1.304,.179), (.886,1.96,.048), "ba8554", ALLOY,.218,.014,6)
        plate((0,1.304,.204), (.852,1.929,.051), IVORY, ENAMEL,.203,.012,6)
        plate((0,.75,.231), (.694,.547,.065), TEAL, ENAMEL,.105,.013)
        plate((0,.75,.264), (.638,.482,.021), DARK, ENAMEL,.081,.006)
        for j in range(6):
            box((0,.574+j*.07,.275), (.544,.021,.024), STEEL, ALLOY,.007)
        sconce((0,1.738,.229))
        for dx in (-.348,.348):
            for y in (.452,2.128):
                rivet((dx,y,.231), .013)


def service_panel(departures):
    # The same structure carries a ferry timetable or the yard's work-order icon.
    plate((0, .924, .057), (1.43, 1.352, .153), NAVY, ENAMEL, .147, .023, 5)
    plate((0, .884, .168), (1.363, .704, .173), COPPER, ALLOY, .106, .019, 5)
    plate((0, .884, .251), (1.315, .658, .066), TEAL, ENAMEL, .084, .018, 4)
    plate((0, .93, .282), (1.157, .438, .043), DARK, ENAMEL, .056, .008)
    for s in (-1, 1):
        for y in (.64, 1.15):
            rivet((s*.609, y, .285), .013)
        for i in range(3):
            x = s*(.399+i*.071)
            plate((x, .634, .291), (.05, .034, .022), MINT if i==0 else HONEY,
                  LIT, .009, .005, 2)
    plate((0, .63, .29), (.551, .054, .022), BRASS, ALLOY, .02, .006)
    plate((0, .63, .304), (.49, .02, .011), DARK, ENAMEL, .008, .005)
    if departures:
        ferry_icon((0, 1.408, .138), .647)
    else:
        # Open-end spanner symbol.
        with place((0, 1.391, .141), roll(-pi*.30)):
            stroke([(0, -.141), (0, .039)], .04)
            stroke([(-.068, .128), (-.068, .062), (0, .022), (.068, .062), (.068, .128)], .032)
            disc((0, -.116, .001), .041, MILK, LIGHT, .005, 12)
            disc((0, -.116, .003), .019, NAVY, ENAMEL, .004, 12)
    for y in (.334, .393, .452):
        box((0, y, .136), (.968, .024, .033), STEEL, ALLOY, .007)
    table((0, 1.576, .166), (1.226, .063, .254), TEAL, ENAMEL, .04, .012)
    box((0, 1.536, .259), (1.003, .023, .041), MILK, LIGHT, .006)


def collar():
    for z in (9.35, 13.):
        surround(z)
    for s, panel_z in ((-1, 11.72), (1, 11.18)):
        with place((s*1.762, 0, 11.175), yaw(-s*pi*.5)):
            box((0, 1.34, 0), (3.322, 2.68, .156), TEAL, ENAMEL, 0)
            for i in (-1, 0, 1):
                plate((1.102*i, 1.258, .082), (1.096, 2.473, .062), IVORY, ENAMEL, .062, .012)
                for j in (-1, 1):
                    rivet((1.102*i+j*.434, 2.328, .116), .015)
            for y in (.12, 2.271):
                box((0, y, .107), (3.311, .137, .124), TEAL, ENAMEL, .021)
                box((0, y-.054, .167), (3.29, .031, .032), BRASS, ALLOY, .009)
            for i in (-1, 1):
                plate((i*1.438, 1.274, .127), (.114, 1.99, .073), BRASS, ALLOY, .045, .013)
                plate((i*1.438, 1.274, .168), (.042, 1.773, .023), HONEY, LIGHT, .019, .008)
        with place((s*1.635, 0, panel_z), yaw(-s*pi*.5)):
            service_panel(s>0)
