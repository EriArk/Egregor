# SPDX-License-Identifier: GPL-3.0-or-later
"""Work side, customer side and a rack-and-pinion transfer from the oven."""
from join import *


def dresser():
    # Deep toe space, then a run of framed, vitreous panels under the counter.
    box((0, .075, -.023), (4.93, .15, .88), BARK, WOOD, .035)
    box((0, .375, -.026), (5.016, .56, .935), WALNUT, WOOD, .019)
    for y, w, d, h, c, mat in [
        (.12, 5.06, .96, .086, CHERRY, WOOD), (.167, 5.03, .963, .015, GILT, ALLOY),
        (.59, 5.02, .961, .048, CHERRY, WOOD), (.645, 5.06, .978, .076, BARK, WOOD),
        (.684, 5.079, .98, .019, DULL, ALLOY), (.714, 5.095, .994, .056, MAPLE, WOOD)
    ]:
        box((0, y, -.008), (w, h, d), c, mat, .009)
    for i in range(-2, 3):
        x = i*.983
        box((x, .373, .444), (.91, .376, .045), GLAZED, LOCAL, .019)
        plank((x, .373, .466), (.805, .298, .014), "b7bbce", LOCAL)
        for s in SIDES:
            plank((x, .373+s*.153, .476), (.834, .014, .016), GILT, ALLOY)
            plank((x+s*.411, .373, .476), (.015, .305, .016), GILT, ALLOY)
            if i:
                sprig(x+s*.124, .286, .479, .99, -s*.65, SOFT)
            else:
                sprig(x+s*.069, .262, .501, 1.37, -s*.69, GILT)
        if not i:
            button((0, .372, .474), .176, BARK, WOOD, 32, .02)
            border((0, .372, .494), .166, .012, GILT)
            sprig(0, .262, .499, 1.23, 0., GILT)
        else:
            medallion((x, .373, .479), .106, .119, GILT)
            medallion((x, .373, .489), .076, .087, GLAZED, TINT)
            medallion((x, .373, .499), .024, .048, MILK, ENAMEL)
    for i in range(6):
        x = (i-2.5)*.983
        box((x, .38, .471), (.092, .43, .056), MAPLE, WOOD, .013)
        for y in (.216, .533):
            button((x, y, .495), .024, GILT)
    # A thin repeating inlay. Leave the actual hand height level across seams.
    for i in range(-13, 14):
        medallion((i*.181, .641, .485), .044, .028, GILT if i%2 else MILK)
    box((0, .757, 0), (5.112, .066, 1.02), CHERRY, WOOD, .013)
    for i in range(6):
        box((0, .785, (i-2.5)*.17), (5.112, .03, .17),
            shade("dc9857", rr(.93, 1.07)), WOOD, .003)
    plank((0, .765, .512), (5.062, .012, .009), GILT, ALLOY)


def marble():
    # Marble work board, its rim and a bench knife in a dedicated recess.
    plate_y(cut(-.63, -.214, .542, .279, .041), .80, .822, WALNUT, "ffdfb6", ENAMEL)
    for s in SIDES:
        plank((-.63+s*.468, .822, -.219), (.014, .003, .487), DULL, ALLOY)
        for z in (-.43, -.014):
            turn((-.63+s*.499, .822, z), [(0,.009),(.003,.008)], GILT, ALLOY, 7)
    with place((-1.06, .827, -.256), yaw(-.1)):
        plate_y(cut(0, 0, .07, .087, .012), 0, .004, INOX, INOX)
        cyl((-.059, .009, -.082), (.059, .009, -.082), .012, CHERRY, WOOD, 8)
    # A pin set in two low saddles at the front of the board.
    with place((-.63, .852, .182), roll(pi/2)):
        turn(O, [(-.407,.014),(-.393,.021),(-.27,.015),(.27,.015),
                 (.393,.021),(.407,.014)], CHERRY, WOOD, 12)
        turn(O, [(-.287,.032),(-.276,.039),(.276,.039),(.287,.032)], "fbc37a", WOOD, 16)
        for s in SIDES:
            stripe((0, s*.275, 0), .0398, .013, GILT, ALLOY, 16)
            box((-.045, s*.252, 0), (.019, .057, .107), BARK, WOOD, .004)


def measure():
    # Brass pan of the balance. Standard weights stay here even when out of flour.
    x, z = -1.92, -.009
    with place((x, .80, z)):
        plate_y(cut(0, 0, .319, .204, .058), 0, .041, WALNUT, DULL)
        plate_y(cut(0, 0, .297, .185, .051), .041, .071, GLAZED, GLAZED, LOCAL)
        box((0,.148,-.027),(.269,.177,.213), GLAZED, LOCAL, .031)
        for s in SIDES:
            cyl((s*.134,.055,-.03),(s*.139,.258,-.03),.023, GILT, ALLOY, 8)
        button((0, .151, .074), .112, DULL, ALLOY, 24, .023)
        button((0, .151, .097), .092, MILK, ENAMEL, 24, .008)
        for i in range(-4,5):
            with place((0,.151,.109),roll(i*.35)):
                plank((0,.073,0),(.008,.019,.003), BARK, ENAMEL)
        plank((0,.177,.114),(.009,.085,.006), RUBY, ENAMEL)
        button((0,.151,.119), .017, GILT)
        turn((0,0,-.029), [(.222,.041),(.242,.046),(.263,.163),(.316,.264),
                          (.333,.279),(.332,.263),(.312,.246),(.282,.165),(.277,.0)],
             GILT, ALLOY, 24, False, (1,.83))
        for i in range(3):
            r = .045-.007*i
            turn((.215, .071, .10-.095*i), [(0.,r),(.067-i*.01,r*.79),
                 (.076-i*.01,r*.42),(.102-i*.01,r*.52)], INOX, ALLOY, 10)
    # Empty removable scoop with a rolled lip, ready for the next measure.
    with place((-1.624, .804, .266),yaw(-.28)):
        turn(O, [(0.,.061),(.023,.104),(.083,.121),(.088,.127),
                 (.088,.114),(.038,.092),(.024,.0)], INOX, ALLOY, 14, False)
        cyl((-.116,.061,0),(-.406,.047,0),.022, WALNUT, WOOD, 8)
        cyl((-.119,.061,0),(-.16,.059,0),.027, GILT, ALLOY, 8)


def drive():
    # Stationary bearings on the oven sill. The upper pan passes over the
    # service tray, even with all three previous portions still waiting.
    for s in SIDES:
        x = AXIS+s*.578
        # Posts end under the rail at 1.079. Only the brass runners touch
        # the moving sheet at 1.150, including over the drive shaft.
        box((x,.9395,-.443),(.071,.279,.098), GRAPHITE, ALLOY, .012)
        box((x,1.111,-.889),(.081,.064,1.57), GRAPHITE, ALLOY, .009)
        plank((x,1.144,-.889),(.043,.012,1.566), GILT, ALLOY)
        # Inner face of the stop at full travel: -1.181 + .853 + .197.
        box((x,1.107,-.1125),(.089,.093,.037), DULL, ALLOY, .009)
        button((x,1.106,-.0945), .02, GILT)
    # Spoked sweep with brass grip. The gearing drives the reciprocating pan.
    x, y, z = WHEEL
    box((x,.969,-.152),(.238,.338,.219), GLAZED, LOCAL, .029)
    cyl((x,y,-.45),(x,y,z),.096, GRAPHITE, ALLOY, 14)
    cyl((x,1.111,-.441),(AXIS+.59,1.111,-.441),.027,DULL,ALLOY,10)
    with facing(WHEEL):
        race(O,.24,.046,.049,DULL,DRIVE+ALLOY,28)
        hoop((0,.024,0),.239,.011,GILT,DRIVE+ALLOY,28,5)
        for i in range(6):
            with place(O,yaw(i*tau/6)):
                beam((0,0,.042),(.053,0,.23),.032,.022,GLAZED,DRIVE+LOCAL,.004)
                stripe((0,.022,.236),.012,.013,GILT,DRIVE+ALLOY,7)
        turn(O,[(-.054,.088),(.02,.061),(.044,.041)],GILT,DRIVE+ALLOY,16)
        turn((0,.018,.234),[(0,.016),(.057,.021),(.125,.029),(.14,.021)],
             CHERRY,DRIVE+WOOD,10)
    # Drawer travel stays below the fixed rails.
    for x in (.538, 1.65):
        box((x,.817,.092),(.04,.034,.667),BARK,WOOD,.007)
        plank((x,.836,.092),(.026,.009,.646),DULL,ALLOY)


def bench():
    dresser()
    marble()
    measure()
    drive()
    towel()
    stops()


def towel():
    """Cotton tea towel folded over the near edge, clear of the rolling pin."""
    # Both the edge threads and the warmer centre pick up light as cloth.
    course = [(.277,.802,0.),(.28,.821,.18),(.312,.826,.53),(.404,.821,.63),
              (.482,.82,.81),(.508,.812,.93),(.523,.796,1.),(.526,.759,.92),
              (.527,.684,1.1),(.529,.653,1.17),(.531,.647,1.12)]
    widths = [(.048,CLOTH,MILK),(.021,LOCAL,GLAZED),(.014,CLOTH,MILK),
              (.013,LOCAL,GLAZED),(.256,CLOTH,MILK),(.013,LOCAL,GLAZED),
              (.014,CLOTH,MILK),(.021,LOCAL,GLAZED),(.048,CLOTH,MILK)]
    left=-1.264
    for width, finish, c in widths:
        m=meshes[finish]
        last=[]
        n=max(1,round(width/.013))
        for i,(z,y,weight) in enumerate(course):
            a=course[max(i-1,0)]
            b=course[min(i+1,len(course)-1)]
            normal=norm((0.,b[0]-a[0],a[1]-b[1]))
            row=[]
            for j in range(n+1):
                x=left+j*width/n
                bend=.0041*weight*sin(69*x+z*2.)
                fold=norm(add(normal,(-.32*weight*cos(69*x+z*2.),0,0)))
                p=madd((x,y,z),normal,bend)
                row.append(m.vertex(p,fold,shade(c,.91+bend*16),x*2.,(z-y)*1.43))
            if last: m.connect(last,row)
            last=row
        left+=width
    for j in range(18):
        x=-1.25+j*.0246
        beam((x,.648,.531),(x+.003,.617+rr(-.006,.006),.533),.01,.005,
             MILK if j not in (2,3,14,15) else GLAZED,
             CLOTH if j not in (2,3,14,15) else LOCAL,0)


def stops():
    # Visible end stops and guide shoes ground the small drawer runners.
    for x in (.538,1.65):
        for z in (-.223,.414):
            box((x,.812,z),(.075,.024,.061),GRAPHITE,ALLOY,.005)
            turn((x,.824,z),[(0,.017),(.007,.013)],GILT,ALLOY,7)
        button((x,.819,.446),.016,GILT)
