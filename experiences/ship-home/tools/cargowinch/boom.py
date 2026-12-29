# SPDX-License-Identifier: GPL-3.0-or-later
"""The kingpost, moving lattice, piston pair and equal-radius winch train."""
from mill import *


def tower():
    # A tall, split portal gives the pilot a clear view through the kingpost
    # even at the instant the load is directly behind the drum in plan.
    with place((0,-1.36,0)):
        turn(O,[(-1.332,.691),(-1.275,.723),(-1.137,.693),(-1.065,.548)],
             PAINT,COAT,24)
        for j in range(16):
            with place(O,yaw(j*pi/8)):
                box((0,-1.211,.702),(.117,.059,.026),IVORY if j%4 else SAFETY,ENAMEL,0)
    for side in SIDES:
        with place(O, yaw(pi if side < 0 else 0)):
            s = side
            # Gently raked posts, jointed cast feet and copper-clad oil lines.
            fin([(-.36,-2.589),(.366,-2.589),(.182,-2.278),(-.183,-2.278)],
                .444,.25,PAINT,COAT)
            fin([(-.157,-2.368),(.147,-2.368),(.105,-.808),(-.179,-.808)],
                .462,.109,PAINT,COAT)
            for x in (-.12,.083):
                bar((x,-2.357,.522),(x-.025,-.881,.522),.032,.032,BRASS)
            bar((-.018,-2.195,.53),(-.043,-1.261,.53),.037,.016,IVORY,LIGHT)
            for h in (-2.325,-1.13):
                box((-.018,h,.466),(.326,.095,.166),GUN,ALLOY,.014)
                for x in (-.1,.056):
                    stud((x,h,.57))
            for x in (-.203,.204):
                stud((x,-2.471,.59),.051)
            fin([(-.499*s,-.961),(.324*s,-.961),(.21*s,.015),
                 (.113*s,.179),(-.132*s,.186),(-.3*s,-.29)],.421,.147,PAINT,COAT)
            fin([(-.343*s,-.861),(.211*s,-.861),(.116*s,-.325),
                 (-.107*s,-.221)],.5,.015,GUN)
            for j in range(3):
                box((-.017*s,-.753+j*.122,.519),(.294-.056*j,.052,.039),GOLD,ALLOY,.006)
            disc((0,0,.524),.224,GUN,ALLOY,.18,20)
            race((0,0,.53),.195,.023,.021,GOLD)
            # A web on each cheek supports the common cylinder cross-pin.
            fin([(-.141*s,-1.115),(.559*s,-1.115),(.552*s,-.984),
                 (.138*s,-.737),(-.156*s,-.781)],.463,.139,GUN,ALLOY)
            disc((.51*s,-1.03,.606),.103,BRASS,ALLOY,.319,14)
            stud((.51*s,-1.03,.638),.046)
            grease([(-.067*s,-1.306,.495),(.123*s,-1.224,.521),(.192*s,-1.012,.569),
                    (.268*s,-.964,.56),(.429*s,-1.021,.534)],.021,OXIDE)

    # Compact counterballast cast around a cantilever, with a cinched lamp.
    for s in SIDES:
        bar((-.105,-.86,s*.321),(-1.063,-.86,s*.321),.167,.12,BRASS)
        bar((-.14,-.183,s*.316),(-.9,-.758,s*.316),.12,.113,GUN)
    for i in range(4):
        table((-.882,-.788+.145*i,0),(.493,.137,1.021),PAINT if i<3 else SAFETY,
              TRIM if i<3 else ENAMEL,.081,.016,2)
    with place((-.882,0,0)):
        for s in SIDES:
            box((0,-.564,.521*s),(.079,.602,.047),BRASS,ALLOY,.009)
        turn(O,[(-.301,.191),(-.203,.176),(-.152,.103),(.049,.103),(.081,.16)],
             GUN,ENAMEL,12)
        turn(O,[(.068,.133),(.091,.148),(.289,.115),(.314,.094)],"ffd68a",WORK,12)
        for j in range(4):
            with place(O,yaw(pi*.5*j)):
                bar((.151,.077,0),(.114,.317,0),.023,.021,BRASS)
        turn(O,[(.294,.149),(.333,.15),(.385,.042),(.407,.029)],GOLD,ALLOY,12)
        with place((-.246,-.532,0),VIEW):
            stamp(O,.155)


def drum():
    disc((0,0,.608),.089,NICKEL,ALLOY,1.216,14)
    disc((0,0,.185),.166,GUN,ALLOY,.37,20)
    # A complete spiral around the barrel under the top fairlead. The
    # exposed indicator on each end spins with the arbor, not the boom.
    tube([(PITCH*cos(i*tau/16),PITCH*sin(i*tau/16),-.152+.038*i/16)
          for i in range(129)],.018,ROPE,CORD,6)
    for s in SIDES:
        with place(O,yaw(pi if s < 0 else 0)):
            disc((0,0,.222),.243,BRASS,ALLOY,.042,22)
            disc((0,0,.599),.149,PAINT,TRIM,.063,18)
            race((0,0,.594),.139,.023,.021,BRASS)
            for j in range(3):
                with place(O,roll(tau*j/3)):
                    fin([(-.019,.046),(.03,.046),(.013,.126),(-.013,.126)],
                        .601,.01,IVORY if j else VERMILION)
            stud((0,0,.633),.051)


def jib():
    for s in SIDES:
        z = .28*s
        # The open Warren web leaves the rope visible above the upper cap.
        fin([(-.09,-.176),(.31,-.447),(.723,-.423),(.683,.108),(-.032,.103)],
            z,.102,PAINT,COAT)
        fin([(.332,.053),(4.118,.038),(4.315,.118),(.278,.121)],z,.111,PAINT,COAT)
        fin([(.258,-.452),(4.079,-.176),(4.318,-.073),(.248,-.348)],
            z,.113,PAINT,COAT)
        fin([(3.706,-.201),(4.266,-.187),(4.463,-.062),(4.442,.107),
             (3.695,.11)],z,.104,PAINT,COAT)
        for i in range(11):
            x = .573+i*.293
            point = (x,.074 if i%2 else -.383+.066*x,z)
            end = (x+.293,-.383+.066*(x+.293) if i%2 else .074,z)
            bar(point,end,.052,.068,BRASS)
            with place(point,yaw(pi if s<0 else 0)):
                stud((0,0,.072),.032,NICKEL)
        # Both rails have a reflective tape down their top edges.
        box((2.183,.079,.341*s),(3.819,.027,.014),IVORY,LIGHT,0)
        for i in (0,1,2):
            with place((.236+i*.124,-.144,.339*s),roll(-.372)):
                box(O,(.063,.233,.014),SAFETY,ENAMEL,0)
        for i in (0,1,2):
            with place((3.788+i*.116,-.045,.341*s),roll(-.372)):
                box(O,(.053,.175,.014),BONE,ENAMEL,0)
        # Knuckle support and the two end bosses.
        with place((1.69,-.285,.423*s),yaw(pi if s < 0 else 0)):
            disc(O,.156,GUN,ALLOY,.164,16)
            race((0,0,.006),.124,.024,.022,GOLD,ALLOY,16)
        with place((SPAN,0,.373*s),yaw(pi if s<0 else 0)):
            disc(O,.148,GUN,ALLOY,.195,18)
            race((0,0,.013),.122,.022,.022,BRASS,ALLOY,18)
        for x in (.423,2.29,3.647):
            with place((x,.121,z)):
                box(O,(.089,.047,.124),GUN,ALLOY,.006)

    # Cross-braces sit below the centre plane, never across the top run.
    for x in (.583,1.69,2.968,3.713):
        box((x,-.383+.066*x,0),(.106,.083,.542),GUN,ALLOY,.009)
    for x in (.47,3.651):
        disc((x,.115,.279),.041,BRASS,ALLOY,.558,12)
        for s in SIDES:
            cyl((x,.115,.056*s),(x,.115,.247*s),.074,INK,PLAIN,10)
    strand([((0,PITCH,0),Y),((SPAN,PITCH,0),Y)])


def sheave():
    disc((0,0,.396),.065,NICKEL,ALLOY,.792,14)
    race(O,.149,.033,.073,GUN,ALLOY,24)
    for s in SIDES:
        race((0,0,.046*s),.178,.071,.033,GOLD,ALLOY,26)
        with place((0,0,.41*s),yaw(pi if s < 0 else 0)):
            disc(O,.096,PAINT,TRIM,.034,14)
            stud((0,0,.024),.036,NICKEL)
            box((0,.067,.009),(.019,.048,.018),IVORY,LIGHT,0)
    for i in range(6):
        with place(O,roll(i*pi/3)):
            bar((0,.036,0),(.041,.146,0),.026,.041,BRASS)


def sleeve():
    for s in SIDES:
        with place((0,0,.48*s),ACROSS):
            turn(O,[(0,.046),(.116,.053),(.21,.108),(1.199,.108),
                    (1.301,.092),(1.386,.092)],PAINT,TRIM,12)
            for h in (.197,.312,1.129,1.288):
                cyl((0,h,0),(0,h+.062,0),.119,GUN,ALLOY,12)
            cyl((0,1.346,0),(0,1.404,0),.098,GOLD,ALLOY,14)
            cyl((0,1.399,0),(0,1.421,0),.078,TAR,PLAIN,12)
            grease([(.055,.234,.066*s),(.09,.234,.132*s),
                    (.09,.337,.132*s),(.09,1.142,.132*s),(.055,1.155,.066*s)],
                   .015,BRASS)


def rod():
    for s in SIDES:
        with place((0,0,.48*s),ACROSS):
            cyl((0,-1.315,0),(0,-.104,0),.061,NICKEL,ALLOY,16)
            turn(O,[(-.219,.068),(-.186,.081),(-.147,.081),(-.089,.052),(0,.046)],
                 BRASS,ALLOY,12)
        with place((0,0,.587*s),yaw(pi if s < 0 else 0)):
            disc(O,.099,BRASS,ALLOY,.202,16)
            stud((0,0,.028),.057,NICKEL)


def strand(path):
    # Identical eight-point sections at each tangent. On CROWN the shader
    # uses the path fraction to bend this quarter circle around the rim.
    wire = meshes[CORD]
    last = []
    for j, (p, out) in enumerate(path):
        row = []
        for k in range(9):
            a = tau*k/8
            n = add(scale(out,cos(a)),scale(Z,sin(a)))
            row.append(wire.vertex(madd(p,n,.02),n,ROPE,j/(len(path)-1),k/8))
        if last:
            wire.connect(last,row)
        last = row


def crown():
    strand([((PITCH*cos(a),PITCH*sin(a),0),(cos(a),sin(a),0))
            for a in (i*pi/24 for i in range(13))])


def fall():
    strand([(O,X),(Y,X)])
