# SPDX-License-Identifier: GPL-3.0-or-later
"""A waiting bench for each wing of the picture window."""
from math import pi, sin, tau
from forge import O, Z, box, cyl, ell, meshes, place, roll, rounded, tube, turn, yaw
from casting import band, disk, slab
from joinery import (BRASS, CEDAR, CLOTH, CREAM, FIR, GOLD, HONEY, HOUSE, INK, LEAF, LINEN,
                     METAL, OAK, PAINT, PINE, PLASTER, SCENE, SEA, SIDES, SOAP, TRIM, WOOD,
                     edge, ellipse, petal, plaque, seat)


def fanlight(s):
    # Cut each half out of a single cartoon, including the curved top.
    mesh = meshes[SCENE]
    path = ellipse(0,2.744,.035,1.71,.951,20)
    for i,(x,y,z) in enumerate(path):
        u = (.25 if s<0 else .75)+x/6.84
        row = [mesh.vertex((x,h,z),Z,SOAP,u,1-(h-.765)/2.93) for h in (.765,y)]
        if i:
            mesh.quad(prev[0],row[0],row[1],prev[1])
        prev = row
    band([(1.71,.691,.09)]+[(x,y,.09) for x,y,z in path]+[(-1.71,.691,.09)],
         .164,.153,CEDAR,WOOD)
    edge([(1.641,.735,.175)]+ellipse(0,2.744,.175,1.641,.889,20)+
         [(-1.641,.735,.175)],.032,GOLD)
    for t in SIDES:
        box((t*1.786,2.297,.097),(.093,3.186,.191),FIR,WOOD)
        for h in (.92,2.727,3.743):
            slab((t*1.784,h,.113),(.157,.073,.219),BRASS,METAL)
        # Came runs between the large sheets. Keep it off the sun and canopy.
        slab((t*1.132,2.119,.063),(.042,2.635,.044),SEA,PAINT)
        slab((t*1.132,2.115,.091),(.012,2.648,.017),BRASS,METAL)
        disk((t*1.132,1.291,.094),.059,.039,BRASS,METAL,8)
    box((0,.74,.108),(3.618,.146,.21),HONEY,WOOD,.021)
    slab((0,.712,.211),(3.544,.029,.034),GOLD,METAL)
    box((0,3.948,.103),(3.679,.198,.197),SEA,PAINT,.012)
    for k in range(-4,5):
        with place((k*.39,3.947,.204),roll(pi/4)):
            plaque(O,.103,.103,CREAM)
            plaque((0,0,.007),.067,.067,SOAP,TRIM)


def bag():
    rounded((0,.151,0),(.416,.302,.218),CEDAR,WOOD,.049,.024,3)
    box((0,.212,.114),(.418,.148,.039),HONEY,WOOD,.016)
    tube([(-.094,.289,0),(-.088,.354,0),(-.061,.387,0),(.06,.387,0),
          (.088,.354,0),(.094,.289,0)],.019,FIR,WOOD,6)
    for s in SIDES:
        box((s*.112,.126,.141),(.039,.192,.019),INK,CLOTH,.007)
        slab((s*.112,.144,.154),(.067,.061,.016),GOLD,METAL)
        slab((s*.112,.144,.163),(.035,.032,.003),FIR,WOOD)
        disk((s*.112,.068,.153),.011,.006,BRASS,METAL,6)
    with place((.038,.24,.143),roll(-.241)):
        plaque(O,.106,.067,LINEN)
        plaque((0,0,.002),.087,.046,SEA)
        petal((0,-.017,.004),-.284,.012,.032,GOLD,METAL,.005)


def lunch():
    # Not a trade good. Just a traveller's dog-eared reading and tea.
    for i in range(2):
        with place((.026*i,.061*i,0),yaw(-.173+.331*i)):
            cover = SEA if i else OAK
            for h in (.004,.055):
                slab((0,h,0),(.292,.008,.218),cover,WOOD)
            box((0,.03,0),(.277,.046,.207),LINEN,PLASTER,.004)
            box((.14,.03,0),(.018,.057,.218),cover,WOOD,.008)
            slab((-.052,.028,.117),(.024,.004,.053),SOAP,TRIM)
    with place((.31,.001,.019)):
        turn(O,[(0,.091),(.016,.122),(.019,.091)],CREAM,PAINT,12)
        turn(O,[(.017,.049),(.045,.073),(.129,.084),(.125,.071),(.103,.069)],
             SOAP,HOUSE,14,False)
        turn(O,[(.096,.073),(.105,.068)],"693635",PAINT,14)
        tube(ellipse(.073,.068,0,.038,.041,8,-pi/2,pi/2),.009,CREAM,PAINT,5)


def planter():
    turn(O,[(0,.13),(.073,.178),(.218,.195),(.246,.164),(.294,.163)],
         SOAP,TRIM,10)
    seat(O,[(.106,.189),(.137,.193)],GOLD,METAL,10)
    seat(O,[(.227,.194),(.25,.176)],CREAM,PAINT,10)
    turn(O,[(.273,.181),(.299,.181)],OAK,WOOD,10)
    for i in range(13):
        with place((0,.281,0),yaw(tau*i/13)):
            length = .258+.119*(i%4)
            bend = (.276+.12*(i%5))*(.925-.567*abs(sin(tau*i/13)))
            petal(O,bend,.071,length,SOAP if i%2 else "b5d3b4",LEAF,.049)
            if i%3==1:
                x,y = .156,length*.908
                cyl(O,(x,y,0),.008,PINE,PAINT,5)
                for s in SIDES:
                    ell((x+s*.021,y+.022*s,0),(.036,.041,.036),GOLD,TRIM,6,3)


def bench(s):
    for k in (-1,0,1):
        box((k*1.477,.162,.335),(.128,.324,.502),OAK,WOOD,.012)
        slab((k*1.477,.081,.335),(.149,.074,.516),BRASS,METAL)
        box((k*1.477,.243,.579),(.207,.142,.044),SOAP,HOUSE)
        disk((k*1.477,.243,.598),.036,.022,GOLD,METAL,8)
    box((0,.319,.351),(3.386,.106,.529),HONEY,WOOD,.016)
    for i in (-1,0,1):
        rounded((i*1.117,.412,.341),(1.104,.097,.489),SOAP if i else LINEN,
                HOUSE if i else CLOTH,.045,.027,2)
        for t in SIDES:
            slab((i*1.117+t*.456,.429,.357),(.053,.068,.456),SOAP,TRIM)
        disk((i*1.117,.415,.584),.021,.008,BRASS,METAL,7)
    with place((s*1.415,.461,.314)):
        planter()
    if s<0:
        with place((.878,.461,.335),yaw(.195)):
            bag()
    else:
        with place((-1.091,.461,.338),yaw(-.218)):
            lunch()


def south():
    with place((0,0,5.75),yaw(pi)):
        for s in SIDES:
            with place((s*4.182,0,0)):
                fanlight(s)
                with place((s*.174,0,0)):
                    bench(s)
