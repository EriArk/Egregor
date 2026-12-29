# SPDX-License-Identifier: GPL-3.0-or-later
"""A shaded lay-by for travellers. The stave seat top is y=.338."""
from math import cos, pi, sin, tau
import kit as k
from kit import (ALLOY, CANVAS, CORE, DARK, ENAMEL, GOLD, HEMP, INK, IVORY,
                 MIDDLE, NEAR, O, OAK, PLAIN, POT, SIDES, WOOD,
                 beam, cyl, ell, hoop, level, pitch, place, plank, roll,
                 tube, turn, yaw)
from trades import dial

RIGGING, TEA = "cfa776", "ac5531"


def canopy(cloth):
    """The rolled edge and all seam lines follow the same stretched sail."""
    def knot(u, v):
        return (1.235*u, 2.03+.34*u*u+.124*v+.078*v*v, .247+.876*v)

    with level(CORE):
        for j in range(12):
            x = j/6.-1.
            c = IVORY if j % 3 == 1 else cloth
            for row in range(4):
                a = row/2.-1.
                u, v = x+.166667, a+.5
                n = k.norm((-.55*(x+.083),1.,-.143-.177*(a+.25)))
                k.quad(knot(x,a),knot(x,v),knot(u,v),knot(u,a),n,c,CANVAS)
        for side in SIDES:
            x = 1.168*side
            turn((x,0,-.443),[(-.096,.074),(.23,.079),(.28,.046),
                               (2.529,.048),(2.57,.073),(2.666,.039)],INK,ENAMEL,8)
            tube([knot(side,j/4.) for j in range(-4,5)],.039,OAK,WOOD,7)
            beam((x,1.576,-.433),(1.218*side,2.531,.848),.046,.065,DARK)
            # Crooked branch under the outer edge of the awning.
            cyl((x,1.943,-.437),(1.222*side,2.338,-.586),.036,GOLD,ALLOY,7)
        plank((0,1.969,-.449),(2.36,.068,.069),INK,ENAMEL)
    with level(MIDDLE):
        for side in SIDES:
            tube([knot(j/12.,side) for j in range(-12,13)],.027,RIGGING,WOOD,6)
            for y in (.17,.44,1.61,1.87,2.403,2.533):
                x = side*1.168
                cyl((x,y,-.443),(x,y+.048,-.443),.084 if y<.19 else .065,GOLD,ALLOY,8)
            for j in range(12):
                a,b = knot(j/6.-1.,side),knot((j+1)/6.-1.,side)
                c = IVORY if j % 3 == 1 else cloth
                u = k.add(k.mix(a,b,.88),(0,-.108,.021))
                v = k.add(k.mix(a,b,.12),(0,-.108,.021))
                k.quad(a,b,u,v,(0,0,1),k.shade(c,.88),CANVAS)
        k.orchard.lantern((-1.143,1.428,-.193))
    with level(NEAR):
        for j in range(1,12):
            tube([knot(j/6.-1.,v*.25) for v in range(-4,5)],.009,HEMP,WOOD,5)
        for side in SIDES:
            for i in range(4):
                hoop((1.168*side,1.36+i*.035,-.443),.058,.016,HEMP,WOOD,8,4)


def bench(cloth):
    with level(CORE):
        for s in SIDES:
            x = -.19+s*.558
            plank((x,.13,-.08),(.083,.325,.461),INK,ENAMEL)
            beam((x,.052,.09),(x,.753,-.326),.082,.08,OAK)
        for j in range(4):
            plank((-.19,.316,(j-2)*.125),(1.55,.044,.118),"b16b40")
        for j in range(3):
            with place((-.19,.438+j*.105,-.302-.018*j),pitch(-.169)):
                plank(O,(1.55,.097,.045),OAK if j!=2 else cloth,ENAMEL if j==2 else WOOD)
        for side in SIDES:
            x=1.169*side
            cyl((x,-.076,1.162),(x,.554,1.162),.055,INK,ENAMEL,8)
            beam((x,.462,-.423),(x,.462,1.162),.061,.06,OAK)
    with level(MIDDLE):
        # One turned tea stand, a hot flask and the last serving.
        turn((.842,0,.061),[(0,.204),(.058,.194),(.088,.054),(.352,.057),(.393,.199)],
             INK,ENAMEL,10)
        cyl((.842,.389,.061),(.842,.423,.061),.271,OAK,WOOD,16)
        hoop((.842,.406,.061),.267,.013,GOLD,ALLOY,16,5)
        turn((.913,.423,-.02),[(0,.084),(.248,.087),(.292,.058),(.316,.058)],cloth,ENAMEL,10)
        cyl((.913,.732,-.02),(.913,.826,-.02),.064,IVORY,ENAMEL,10)
        for i in range(2):
            with place((.7+.19*i,.423,.075+.117*i)):
                turn(O,[(0,.044),(.091,.067),(.096,.056)],IVORY,POT,9)
                cyl((0,.092,0),(0,.097,0),.055,TEA,PLAIN,9)
        # Tide gauge on the post, without any implied service.
        dial((1.168,1.256,-.396),.156)
        for s in SIDES:
            x=1.169*s
            ell((x,.563,1.162),(.079,.084,.079),GOLD,ALLOY,9,5)
            tube([(x,.206,-.404),(x,.114,.383),(x,.196,1.168)],.016,HEMP,WOOD,5)
            with place((x*.893,.031,.764)):
                turn(O,[(0,.116),(.233,.167),(.238,.179),(.271,.18)],TEA,POT,9)
                for j in range(13):
                    with place((0,.24,0),yaw(tau*j/13)),place(B=roll(.374+.68*(j%3)*.5)):
                        k.orchard.frond(k.rr(.219,.46),k.choose(["609a57","3c8543","9ab044"]))
                for j in range(4):
                    ell((.088*cos(j*1.79),.438+.057*(j%3),.092*sin(j*1.79)),
                        (.054,.059,.049),k.choose(["fac83b","f16b56","ee942a"]),POT,7,4)


def shelter(cloth):
    canopy(cloth)
    bench(cloth)


def folio():
    # Hinged chart, bound in indigo and brass, facing the seated reader.
    with level(CORE):
        for s in SIDES:
            with place(B=roll(s*.247)):
                plank((s*.071,0,0),(.144,.013,.162),INK,ENAMEL,0)
                plank((s*.069,.011,0),(.135,.011,.149),IVORY,PLAIN,0)
    with level(MIDDLE):
        cyl((0,-.003,-.082),(0,-.003,.082),.012,GOLD,ALLOY,7)
        for s in SIDES:
            with place(B=roll(s*.247)):
                for j in range(5):
                    plank((s*.07,.017,(j-2)*.018),(.076,.002,.006),TEA,PLAIN,0)
                k.diamond((s*.071,-.009,0),.039,GOLD)
