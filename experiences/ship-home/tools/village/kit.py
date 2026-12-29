# SPDX-License-Identifier: GPL-3.0-or-later
"""Pier 03 workshop, in island metres. Attach a building at floor level, facing +Z."""
from math import sin, cos, pi, tau
from pathlib import Path
import sys

PIER = Path(__file__).resolve().parents[1] / "pier03"
sys.path[:0] = [str(PIER / "village"), str(PIER / "wharf"), str(PIER.parent)]
import make as orchard
import forge as f
import harvest
import botanics
import nursery
import quay
from forge import (ALLOY, CANVAS, CORD, ENAMEL, LEAF, LIGHT, PLAIN, POT, WOOD,
                   O, X, Y, Z, add, scale, norm, mix, shade, choose, rr,
                   box, beam, turn, tube, cyl, ell, hoop, place, pitch, yaw, roll)
from make import plank

GOLD, IVORY, INK, OAK = "e1a65a", "ffedc2", "203c40", "854428"
DARK, HEMP, WATER, BRICK = "4c3027", "dda86a", "69a9b5", "ba572e"
SIDES = (-1, 1)
# Every group has all nine Pier finishes. The packer concatenates the
# appropriate indices, keeping a single surface and one set of vertices.
CORE, MIDDLE, NEAR, DISTANT, SKYLINE, MID_ONLY = range(6)
GROUPS = []


def begin(name):
    # Independent streams keep other models byte-identical when one changes.
    f.rand.seed("egregore/artisan/v1/" + name)
    GROUPS[:] = [[f.Mesh() for _ in range(9)] for _ in range(6)]


def level(tier):
    return f.batch(GROUPS[tier])


def uniform(size):
    return tuple(scale(b, size) for b in (X, Y, Z))


def quad(a, b, c, d, normal, color, mat=ENAMEL, x=1., y=1.):
    mesh = f.meshes[mat]
    mesh.quad(*[mesh.vertex(p, normal, color, u, v) for p, u, v in
                [(a, 0, 0), (b, x, 0), (c, x, y), (d, 0, y)]])


def diamond(p, radius, col, mat=ALLOY):
    with place(p, roll(pi / 4)):
        box(O, (radius, radius, .025), col, mat, .005)


def porthole(p, r, trim):
    with place(p, pitch(pi / 2)):
        turn(O, [(0, r), (.06, r), (.08, r * .85), (.081, r * .79)], trim, ENAMEL, 20)
        hoop((0, .081, 0), r * .803, .018, GOLD, ALLOY, 20, 5)
        turn(O, [(.078, r * .77), (.084, r * .776)], WATER, CORD, 20)
        for a in [0, pi / 2]:
            with place((0, .094, 0), yaw(a)):
                plank(O, (1.52*r, .019, .024), IVORY, ENAMEL)


def shutter_window(p, w, h, trim, *, shutters=True, planter=False):
    with level(NEAR):
        orchard.window(p, (w, h), trim, shutters, planter)
    # Use a single glazed recess in the distance. Its shutters keep their
    # footprint and paint without drawing individual louvres or petals.
    with level(DISTANT), place(p):
        plank((0, 0, .035), (w+.10, h+.10, .079), trim, ENAMEL, 0)
        plank((0, 0, .085), (w, h, .016), WATER, CORD, 0)
        plank((0, 0, .10), (.034, h, .02), IVORY, WOOD, 0)
        plank((0, h*.11, .10), (w, .038, .02), IVORY, WOOD, 0)
        if shutters:
            for s in SIDES:
                plank((s*(w*.65+.047), 0, .046), (w*.255, h+.081, .055), trim, ENAMEL, 0)
        if planter:
            plank((0, -h*.5-.13, .15), (w+.174, .184, .248), BRICK, POT, 0)
            plank((0, -h*.5+.016, .15), (w+.14, .115, .21), "719b45", LEAF, 0)


def door_panel(w, z, trim):
    x = -.22*w
    with level(DISTANT):
        plank((x, .795, z+.04), (.745, 1.33, .084), trim, ENAMEL, 0)
        plank((x, 1.05, z+.09), (.459, .347, .025), WATER, CORD, 0)
        for sign in SIDES:
            plank((x+sign*.353,.778,z+.088),(.061,1.276,.044),DARK,WOOD,0)
        plank((x,.672,z+.12),(.24,.048,.063),GOLD,ALLOY,0)
        plank((x,.795,z+.109),(.032,.633,.019),GOLD,ALLOY,0)


def door(w, z, trim, low):
    x = -.22*w
    with level(NEAR):
        orchard.portal(x, z, trim, low)
        # Heavy hinges and escutcheons sit on the hinge stile, not the glass.
        for y in (.417, 1.248):
            box((x-.289, y, z+.116), (.146, .033, .023), GOLD, ALLOY, .007)
            cyl((x-.341, y-.05, z+.132), (x-.341, y+.05, z+.132), .017, GOLD, ALLOY, 7)
    door_panel(w, z, trim)
    with level(CORE):
        plank((x, .098, z+.083), (.892, .12, .198), OAK, WOOD, .012)
        plank((x, .154, z+.157), (.894, .022, .044), GOLD, ALLOY, 0)


def sill(w, d):
    with level(CORE):
        plank((0, .024, 0), (w+.174, .146, d+.176), DARK, WOOD, .016)
        plank((0, .107, 0), (w+.137, .052, d+.132), OAK, WOOD, .009)
    with level(MIDDLE):
        plank((0, .088, 0), (w+.181, .025, d+.184), GOLD, ALLOY)


def masonry():
    w, d = 3.4, 2.7
    with level(CORE):
        box((0, -.5, 0), (w+.044, 1., d+.026), "674738", PLAIN, 0)
    with level(MIDDLE):
        for j in range(4):
            for i in range(4):
                with place(B=yaw(i*pi*.5)):
                    a, b = (w, d) if i%2==0 else (d, w)
                    offset = (j+i)%2 * .5
                    n = 7 if i%2==0 else 6
                    for k in range(n+1):
                        x0 = max(-.5, (k-offset)/n-.5)
                        x1 = min( .5, (k+1-offset)/n-.5)
                        if x1<=x0:continue
                        x = (x0+x1)*a*.5
                        # Only the dressed face and bevels are exposed. A hidden
                        # back and five full bevelled faces would add dozens of
                        # triangles per brick on every instance.
                        color = choose(["a55b3e","914b34","a87051","b47c58","864333"])
                        dx, dy = (a*(x1-x0)-.009)*.5, .118
                        with place((x,-.125-j*.25,b*.5+.083)):
                            inset = dx-.013
                            quad((-inset,-.105,0),(inset,-.105,0),(inset,.105,0),(-inset,.105,0),Z,color,POT)
                            for side in SIDES:
                                quad((side*dx,-dy,-.075),(side*dx,dy,-.075),
                                     (side*inset,.105,0),(side*inset,-.105,0),
                                     norm((side,0,.3)),color,POT)
                                quad((-dx,side*dy,-.075),(dx,side*dy,-.075),
                                     (inset,side*.105,0),(-inset,side*.105,0),
                                     norm((0,side,.3)),color,POT)


def piles():
    # A closed kickboard behind the timbers matches the solid physics volume.
    with level(CORE):
        box((0, -.476, 0), (3.4, 1.04, 2.7), "4a3933", WOOD, 0)
        for x in (-1.66, 1.66):
            for z in (-1.31, 1.31):
                box((x, -.49, z), (.196, 1.03, .19), "76422c", WOOD, .013)
    with level(MIDDLE):
        for i in range(4):
            with place(B=yaw(i*pi*.5)):
                a, z = (1.6, 1.361) if not i%2 else (1.25, 1.71)
                for k in range(3):
                    plank((0, -.18-k*.296, z), (a*2., .283, .048),
                          choose(["764a32","7b4832","71422c"]), WOOD, .005)
                plank((0, -.49, z+.026), (.13, 1., .109), OAK)
                for s in SIDES:
                    beam((s*.08, -.79, z+.043), (s*a, -.112, z+.043), .09, .082, DARK)
                    plank((s*a, -.179, z+.027), (.18, .11, .13), GOLD, ALLOY)


def mitre():
    """Local (1,0,±1) are the two consecutive outer corners at a bend."""
    with level(CORE):
        a,b,c=(.01,.082,0.),(1.,.082,-1.),(1.,.082,1.)
        quad(a,b,c,a,Y,DARK,WOOD)
        for a0,b0 in [(a,b),(b,c),(c,a)]:
            n=norm((b0[2]-a0[2],0.,a0[0]-b0[0]))
            quad(a0,b0,add(b0,(0,-.156,0)),add(a0,(0,-.156,0)),n,DARK,WOOD)
        for j,col in enumerate(["9f6037","b47146","af683c"]):
            x,y=.012+.324*j,.333+.324*j
            quad((x,.093,-x),(y,.093,-y),(y,.093,y),(x,.093,x),Y,col,WOOD,.64,1.)
        plank((.984,.073,0),(.029,.065,1.965),OAK,WOOD,0)
    with level(MIDDLE):
        plank((.985,.106,0),(.017,.008,1.96),GOLD,ALLOY,0)
        for k in (-1,0,1):
            plank((.886,.093,k*.49),(.028,.007,.111),INK,ALLOY,0)


def bollard():
    with level(CORE):
        turn(O,[(-.23,.064),(.1,.068),(.134,.072),(.48,.054),(.496,.09),(.55,.088)], OAK, WOOD, 8)
        turn(O,[(.545,.072),(.585,.091),(.671,.084),(.693,.063)], "ffd180", LIGHT, 8)
        turn(O,[(.671,.097),(.7,.102),(.748,.033),(.784,.013)], INK, ENAMEL, 8)
    with level(MIDDLE):
        for y in (.15, .44, .531, .697):
            cyl((0,y,0),(0,y+.021,0),.073 if y<.5 else .096,GOLD,ALLOY,8)
        for k in range(4):
            with place(B=yaw(k*pi/2)):
                cyl((.08,.55,0),(.087,.697,0),.008,GOLD,ALLOY,5)


def float_line(p, width, count, trim, net=False):
    # Catenary-shaped cork line. Each float is threaded along the tangent.
    def pos(t):
        return ((t-.5)*width, -.134*sin(pi*t), .065*sin(pi*t))
    with place(p):
        tube([pos(i/20) for i in range(21)], .013, HEMP, PLAIN, 5)
        if net:
            for direction in SIDES:
                for k in range(1, 21):
                    u = k/21
                    v = u+direction*min(.14, u, 1.-u)
                    end = min(1., abs(v-u)/.14)
                    tube([add(pos(u+(v-u)*i/4),(0.,-.412*i/4*end,.006)) for i in range(5)],
                         .0045, "b99470", PLAIN, 3)
        for k in range(count):
            t = (k+.5)/count
            with place(pos(t), roll(pi*.5-.134*pi*cos(pi*t)/width)):
                turn(O,[(-.066,.021),(-.042,.043),(.043,.043),(.066,.019)],
                     trim if k%3==1 else "e57437", ENAMEL, 8)
                cyl((0,-.021,0),(0,.014,0),.045,IVORY,ENAMEL,8)


def fish():
    # A copper hook through the lower jaw. Tapered body and forked tail.
    with level(CORE):
        tube([(0,.664,0),(0,.558,0),(.023,.536,0),(.046,.551,0),(.043,.574,0)],.006,GOLD,ALLOY,5)
        turn(O,[(.135,.012),(.193,.023),(.321,.066),(.40,.076),(.486,.057),(.555,.009)],
             "7caeb1", ENAMEL, 10, sc=(1., .60))
        for s in SIDES:
            with place((0,.164,0),roll(s*.482)):
                ell((0,-.057,0),(.028,.078,.015), "d18a4f", ENAMEL, 7, 4)
            with place((s*.061,.352,0),roll(s*.51)):
                ell((0,-.029,0),(.018,.052,.011), "e1ae66", ENAMEL, 6, 3)
        ell((.006,.342,.022), (.051,.159,.024), "ecd3a5", POT, 8, 5)
        for x in [-.024,.024]:
            ell((x,.479,.033),(.013,.014,.009),INK,PLAIN,6,3)


def fruit():
    with level(CORE):
        turn(O,[(.002,.067),(.023,.072),(.096,.085),(.119,.082)], "b26934", WOOD, 12)
        for y in (.028,.058,.09,.116):
            hoop((0,y,0),.072+y*.11,.006,HEMP,PLAIN,12,4)
        for k in range(4):
            a=k*tau/3
            p=(cos(a)*.051,.122,sin(a)*.046) if k<3 else (0.,.175,0.)
            form = (harvest.APPLE,harvest.PEAR,harvest.APPLE,harvest.CITRUS)[k]
            hue = ("d94f24","f59b37","be3823","ec7628")[k]
            skin = harvest.body(form,p,(.043,.052,.045),hue,POT,9,
                                compact=True,phase=a,blush="ee4831")
            joint = add(skin.stalk,(-.004,.014,.001))
            harvest.twig(add(skin.stalk,(0.,-.005,0.)),joint,
                         add(skin.stalk,(.004,.027,-.007)),.0039,DARK,WOOD,compact=k<3)
            if k==3:
                harvest.blade(joint,(-.063,.256,.029),.02,"77a442",LEAF)
