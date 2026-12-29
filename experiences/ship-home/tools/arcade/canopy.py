# SPDX-License-Identifier: GPL-3.0-or-later
"""High light fittings made by the three street plans."""
from math import pi, tau
from forge import O, cyl, hoop, place, roll, tube, turn, yaw
from casting import bar, slab
from joinery import (BRASS, CANE, CEDAR, COPPER, CREAM, GOLD, HONEY, HOT, HOUSE, METAL, OAK,
                     PAINT, PENNANT, SEA, SIDES, SOAP, SUN, TRIM, WOOD, candle, petal, seat,
                     tablet)


def gallery():
    z = .193
    cyl((0,5.419,z),(0,6.72,z),.067,OAK,WOOD,10)
    turn((0,5.446,z),[(0,.192),(.098,.201),(.166,.096)],BRASS,METAL,10)
    hoop((0,4.686,z),1.242,.061,CEDAR,WOOD,24,6)
    hoop((0,4.627,z),1.237,.021,GOLD,METAL,24,5)
    hoop((0,4.784,z),.687,.048,SEA,PAINT,18,5)
    for i in range(12):
        with place((0,0,z),yaw(tau*i/12)):
            if i%3==0:
                cyl((0,4.679,1.234),(0,5.54,.085),.025,BRASS,METAL,6)
            bar((0,4.69,1.25),(0,4.781,.674),.071,.055,HONEY,WOOD)
            candle((0,4.893,1.241),.912,.108)
            petal((0,4.652,1.263),pi,.106,.319,SOAP,TRIM)
    turn((0,4.35,z),[(0,.064),(.13,.332),(.351,.45),(.417,.405)],SUN,HOT,16)
    seat((0,4.752,z),[(0,.444),(.121,.231),(.68,.041)],HONEY,METAL)
    for i in range(8):
        with place((0,4.363,z),yaw(tau*i/8)):
            tube([(0,0,.023),(0,.093,.308),(0,.318,.465),(0,.484,.269)],.019,COPPER,METAL,5)


def mews():
    for k in range(-1,2):
        z = .323+k*1.732
        # Every folded paper cover has a stitched seam and a top hanger.
        tube([(-3.941,4.836,z),(-1.386,5.222,z),(0,5.471,z),(1.386,5.222,z),
              (3.941,4.836,z)],.035,HONEY,CANE,6)
        cyl((0,5.435,z),(0,6.746,z),.033,BRASS,METAL,6)
        for i in (-1,0,1):
            x = 1.358*i
            h = 4.58+.167*((k+i+2)%3)
            radius = .275 if not i else .231
            cyl((x,h,z),(x,5.467-.238*abs(i),z),.017,BRASS,METAL,6)
            seat((x,h,z),[(-.267,.112),(-.166,radius),(.151,radius),(.26,.13)],
                 SUN if (k+i)%2 else "ff9f58",HOT,8)
            for s in SIDES:
                turn((x,h+s*.264,z),[(-.035,.143),(.035,.143)],SEA,PAINT,8)
            for j in range(4):
                with place((x,h,z),yaw(j*pi/2)):
                    tube([(0,-.265,.109),(0,-.165,radius),(.024,.151,radius),
                          (0,.262,.129)],.019,CEDAR,WOOD,5)
                    petal((0,-.158,radius+.011),0,.082,.306,SOAP,HOUSE)
        for s in SIDES:
            with place((s*2.325,5.074,z)):
                petal(O,pi,.144,.652,SOAP,PENNANT,.069)


def elbow():
    # The two diagonal lines are wrapped over the gallery plates. Sailmakers'
    # festival pennants alternate with double cones of opal glass.
    for k in SIDES:
        start = .189+k*1.026
        with place((0,0,start),yaw(k*.333)):
            cord = [((i-10)*.417,4.836+.481*(1-((i-10)*.1)**2),0) for i in range(21)]
            tube(cord,.041,CREAM,CANE,7)
            cyl((0,5.301,0),(0,6.742,0),.034,BRASS,METAL,6)
            for i in range(2,19,2):
                with place(cord[i]):
                    if i in (6,14):
                        turn((0,-.35,0),[(-.317,.027),(0,.259),(.301,.027)],SUN,HOT,7)
                        hoop((0,-.347,0),.261,.021,HONEY,WOOD,14,5)
                        cyl((0,-.125,0),O,.036,BRASS,METAL,6)
                    else:
                        h = .553+.228*(1-abs(i-10)*.125)
                        with place(O,roll(-.029*(i-10))):
                            slab((0,0,0),(.608,.052,.048),GOLD,METAL)
                            tail = [(0,-h,.095),(-.31,-.171,0),(-.301,-.026,0),
                                    (.301,-.026,0),(.31,-.171,0)]
                            tablet(tail,SOAP,PENNANT if i%4 else HOUSE)
                            petal((0,-.046,.072),pi,.105,.334,CREAM,PENNANT,.026)
