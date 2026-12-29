# SPDX-License-Identifier: GPL-3.0-or-later
"""Walls and shop returns. Leave the full three working envelopes untouched."""
from math import cos, pi, sin, tau
from forge import O, Y, Z, box, meshes, place, roll, turn, yaw
from casting import disk, rim, slab
from joinery import (BADGE, BRASS, CEDAR, CREAM, COPPER, FIR, GOLD, HONEY, HOUSE, INK, LINEN,
                     METAL, OAK, OPAL, PAINT, PLASTER, SEA, SIDES, SKY, SOAP, STONE, SUN, TILE,
                     TRIM, WOOD, petal, plaque, rose, seat, star, tablet)


def ground():
    # A single, continuous walking surface. No individual tile edges to catch a foot.
    m = meshes[TILE]
    m.quad(*(m.vertex((x,0,z),Y,SOAP,.5+x/12.8,.5+z/11.5)
             for x,z in [(-6.4,-5.75),(6.4,-5.75),(6.4,5.75),(-6.4,5.75)]))


def wall(point,y_angle,length):
    with place(point,yaw(y_angle)):
        # The course below the frieze lies behind all the working equipment.
        for bottom,top,paint,mat in ((0,.56,FIR,WOOD),(.56,1.08,CEDAR,WOOD),
                                    (1.08,3.62,LINEN,PLASTER),(3.62,4.66,SEA,PAINT),
                                    (4.66,6.85,"bcc6bd",PLASTER)):
            plaque((0,(bottom+top)/2,0),length,top-bottom,paint,mat)
        for height,width,c,mat in ((.137,.21,OAK,WOOD),(1.06,.068,HONEY,WOOD),
                                   (1.097,.018,GOLD,METAL),(3.64,.15,OAK,WOOD),
                                   (4.58,.15,FIR,WOOD),(4.66,.043,BRASS,METAL)):
            # Slightly recessed trims. 20 mm between the hall and the stalls.
            slab((0,height,.007),(length-.006,width,.014),c,mat)


def shell():
    for sign in SIDES:
        wall((0,0,sign*5.75),pi if sign==1 else 0,12.8)
        wall((sign*6.4,0,0),-sign*pi*.5,11.5)
        # Close off the unused spaces between the north and side counters.
        slab((sign*4.524,2.207,-4.236),(3.746,4.414,3.018),OAK,WOOD)
        with place((sign*4.94,0,-2.727)):
            plaque((0,2.66,.008),2.90,3.41,LINEN,PLASTER)
            for y,h,c,m in ((.133,.22,FIR,WOOD),(.964,.18,CEDAR,WOOD),
                            (1.07,.036,GOLD,METAL),(4.08,.34,SOAP,HOUSE)):
                box((0,y,.018),(2.9,h,.031),c,m,.006)
        # End of a counter, seen from the door. The opening above is useful
        # when looking into the shop from the waiting bench.
        with place((sign*4.936,0,2.765)):
            box((0,.383,.087),(2.912,.766,.17),SEA,PAINT,.014)
            box((0,.781,.105),(2.91,.062,.225),HONEY,WOOD)
            slab((0,.096,.114),(2.89,.158,.20),FIR,WOOD)
            for i in range(5):
                with place(((i-2)*.53,.45,.176)):
                    box(O,(.477,.498,.058),OAK,WOOD,.012)
                    plaque((0,0,.031),.426,.426,SOAP,HOUSE)
                    with place((0,0,.037),roll(pi*.25)):
                        plaque(O,.225,.225,CREAM,PAINT)
                        plaque((0,0,.005),.164,.164,SOAP,TRIM)
                        plaque((0,0,.009),.052,.052,GOLD,METAL)
    # Roof underlay closes the last few centimetres at the gable ends.
    tablet([(-6.4,6.85,-5.75),(6.4,6.85,-5.75),(6.4,6.85,5.75),(-6.4,6.85,5.75)],
           SEA,PAINT,(0,-1,0))


def shaft(x,z,r):
    p = (x,0,z)
    seat(p,[(0,r),(.13,r),(.16,r*.88),(.342,r*.83),(.38,r*.74)],"725155",STONE)
    seat(p,[(.346,r*.85),(.39,r*.88),(.43,r*.72)],BRASS)
    seat(p,[(.42,r*.73),(1.01,r*.75),(1.048,r*.61),(3.27,r*.599),
            (3.33,r*.774),(3.605,r*.71),(3.69,r)],SOAP,HOUSE)
    seat(p,[(3.565,r*.72),(3.692,r*.977),(3.82,r*.946),(3.846,r*.83),
            (4.11,r*.959),(4.255,r*1.12),(4.39,r*1.14)],HONEY,WOOD)
    for y,thickness,k,c in ((.94,.08,.81,OAK),(1.028,.035,.788,GOLD),
                            (3.285,.096,.766,COPPER),(3.355,.034,.831,GOLD),
                            (3.65,.12,1.,BRASS),(4.19,.055,1.094,GOLD)):
        turn((x,y,z),[(-thickness/2,r*k),(thickness/2,r*k)],c,METAL,10)
    for i in range(8):
        with place(p,yaw(tau*(i+.5)/8)):
            # Raised reeds give the lacquered shaft a highlight when passing.
            slab((0,2.172,r*.595),(.043,2.224,.037),HONEY,WOOD)
            petal((0,.389,r*.75),0,.056,.476,CREAM,PAINT,.012)
            petal((0,3.661,r*.97),pi,.076,.266,GOLD,METAL,.023)


def pillars():
    for s in SIDES:
        shaft(s*3.05,-2.58,.378)
        shaft(s*3.72,3.065,.314)
        # The recessed seat and side lights are fully within the return.
        with place((s*6.4,0,4.113),yaw(-s*pi/2)):
            box((0,.395,.086),(2.16,.79,.17),CEDAR,WOOD)
            box((0,.823,.123),(2.26,.095,.24),HONEY,WOOD,.02)
            slab((0,.741,.172),(2.169,.042,.035),GOLD,METAL)
            for dx in SIDES:
                box((dx*1.07,2.368,.087),(.119,3.283,.17),FIR,WOOD)
                slab((dx*1.07,2.368,.18),(.036,3.264,.025),GOLD,METAL)
            box((0,3.943,.084),(2.237,.265,.16),SEA,PAINT)


def rosette(radius,shapes):
    # Ribbed leaded glass. A dark line between each coloured leaf of the fan.
    disk(O,radius,.05,INK,PAINT,24)
    for i in range(shapes):
        with place((0,0,.056),roll(tau*i/shapes)):
            x = radius*sin(pi/shapes)
            y = radius*cos(pi/shapes)
            points = [(0,radius*.24,0),(x*.937,y*.971,0),(0,radius*.999,0),
                      (-x*.937,y*.971,0)]
            tablet(points,("e5fdff","ffe5a3","8cdfdb","ffa65f")[i%4],SKY)
            petal((0,radius*.34,.003),0,x*.52,radius*.514,
                  "47749c" if i%2 else "b96537",OPAL,.012)
    disk((0,0,.077),radius*.42,.036,SEA,PAINT,16)
    rim((0,0,.062),radius,.067,FIR,WOOD,24,5)
    rim((0,0,.111),radius*.967,.029,BRASS,METAL,24,4)
    rim((0,0,.109),radius*.409,.022,GOLD,METAL,16,4)


def guild():
    m = meshes[BADGE]
    circle = rose((0,0,.116),.325,24)
    ids = [m.vertex((x,y,z),Z,SOAP,.5+x/.65,.5-y/.65) for x,y,z in circle]
    for i in range(2,len(ids)):
        m.tri(ids[0],ids[i-1],ids[i])


def lights():
    for s in SIDES:
        # Lamps just behind the end of the shop, reflected in the ceiling.
        with place((s*4.94,2.51,-2.704)):
            rosette(1.181,20)
            star((0,0,.121),.375,SUN,OPAL,8)
        with place((s*6.396,0,4.113),yaw(-s*pi/2)):
            plaque((0,2.351,.021),1.988,2.886,LINEN,PLASTER)
            for h in (1.052,3.656):
                box((0,h,.066),(2.012,.128,.092),SOAP,HOUSE)
                slab((0,h,.121),(2.012,.035,.021),GOLD,METAL)
            with place((0,2.426,.044)):
                rosette(.858,16)
                guild()
            for side in SIDES:
                with place((.468*side,1.321,.083)):
                    for k in (-1,0,1):
                        petal(O,-side*(.83*k+.21),.071,.329 if k==-1 else .267,
                              GOLD if k else SOAP,METAL if k else TRIM)
