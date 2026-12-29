# SPDX-License-Identifier: GPL-3.0-or-later
"""Local trade balcony. Twin feet meet the existing transfer truss.

In balcony coordinates X spans the horizon and +Z faces the passenger.
The fixed base is common to all three hubs. Neither end is a landing pad.
"""
from mill import *

IRIS = "73bfb8"
VELVET = "403857"
MARIGOLD = "e3954b"


def _bracket(lod):
    # At X=-56 a single sill straddles the truss and also bears directly
    # on its narrower cruise beam. Keep the space above it open.
    box((0,-14.21,0),(10.94,1.47,3.72),SLATE,ALLOY,.19 if not lod else 0)
    for s in SIDES:
        # A braced pressure trunk and load spreader, with two service
        # lines returning under the sill. The feet sit on the truss nodes.
        beam((s*3.8,-13.74,0),(s*3.8,.31,0),2.91,3.36,SLATE,ALLOY,.37 if not lod else 0)
        beam((s*3.8,-6.4,0),(s*15.,0,0),1.74,2.38,COPPER,ALLOY,0)
        if lod < 2:
            box((s*3.8,-2.01,0),(4.08,2.91,4.21),GLAZE,COAT,.42 if not lod else 0)
            path = [(s*3.81,-12.,1.67),(s*3.81,-4.8,1.67),(s*8.,.4,1.67)]
            line(path,.51,GOLD)
            if not lod:
                box((s*3.8,-9.,0),(3.78,1.05,4.02),COPPER,ALLOY,.13)
                line([(s*5.19,-8.4,1.),(s*5.19,-6.,1.),(s*12.81,-1.32,1.)],.34,ICE,LIT,5)
                box((s*3.81,-2.34,2.08),(2.71,.41,.25),HONEY,LIT,0)
            # The two slim stays return to the collars on the tower.
            beam((s*14.5,0,0),(s*3.,7.,-43.7),.7,.78,COPPER,ALLOY,0)
    box((0,0,0),(35.3,1.8,3.9),MIDNIGHT,ALLOY,.44 if not lod else 0)
    if lod < 2:
        box((0,.47,1.92),(35.4,.37,.41),GOLD,ALLOY,0)
        for i in range(13):
            box(((i-6)*2.47,-.24,2.),(1.26,.36,.31),LAMP if i%3 else ICE,LIT,0)


def _windows(lod, x, y, r, count):
    # Curved, recessed balcony. The dark window band continues between
    # the lamps. Each bay has a reveal, projecting sill and mullions.
    n = (count*3,count,count)[lod]
    with place((x,y,0)):
        turn(O,[(-.7,r*.61),(.73,r),(1.68,r),(2.,r*.84),(6.35,r*.87),(6.5,r),(7.55,r)],
             GLAZE,COAT,n)
        if lod == 2:
            stripe((0,4.2,0),r*.89,1.71,HONEY,LIT,n)
            return
        stripe((0,4.23,0),r*.88,4.24,MIDNIGHT,ALLOY,n)
        for h in (1.54,6.73):
            if not lod:
                race((0,h,0),r,.51,.34,GOLD,ALLOY,n)
            else:
                stripe((0,h,0),r+.3,.43,GOLD,ALLOY,n)
        for j in range(count):
            with place(O,yaw(j*tau/count)):
                w = r*4.37/count
                box((0,4.18,r*.86),(w,2.31,.38),LAMP if j%4 else ICE,LIT,.09 if not lod else 0)
                if not lod:
                    box((0,2.87,r*.89),(w+.34,.29,.54),COPPER,ALLOY,0)
                    box((0,4.18,r*.9),(.21,2.51,.16),SLATE,ALLOY,0)
                    box((0,4.73,r*.908),(w,.21,.18),BRONZE,ALLOY,0)
                    with place(O,yaw(pi/count)):
                        beam((0,1.68,r*.95),(0,6.33,r*.96),.39,.54,LINEN,ENAMEL,.06)
        if not lod:
            race((0,2.51,0),r+.14,.19,.18,COPPER,ALLOY,n)
            for i in range(count):
                with place(O,yaw((i+.5)*tau/count)):
                    box((0,2.05,r+.1),(.17,1.07,.18),GOLD,ALLOY,0)


def _dome(lod, x, y, r, tall):
    # Slender ribs follow the actual bulbs, including the rolled-in eave.
    n = (24,16,10)[lod]
    h = r*(1.34 if tall else .88)
    with place((x,y,0)):
        profile = [(-.4,r*.93),(.08*h,r),(.35*h,.97*r),(.72*h,.71*r),(h,.21*r)]
        turn(O,profile,IRIS if tall else "659acc", GLASS_INK,n)
        if lod < 2:
            for i in range(10):
                with place(O,yaw(tau*i/10)):
                    line([(0,y0,r0) for y0,r0 in profile],.24,COPPER,ALLOY,5)
            race((0,.36*h,0),.965*r,.38,.32,GOLD,ALLOY,n)
        turn((0,h,0),[(-.54,r*.44),(.09,r*.31),(.72,r*.17)],GOLD,ALLOY,n//2)
        lantern((0,h+.87,0),.7,LAMP,lod)


def _wintergarden(lod):
    _windows(lod,-10,.56,8.1,12)
    _dome(lod,-10,8.,7.47,True)
    # Wrought bracket and a hanging fruit lamp at each end of the eave.
    if lod!=2:
        for s in SIDES:
            line([(-10+6.94*s,11,0),(-10+8.6*s,11,0),(-10+9.07*s,9.8,0),
                  (-10+9.07*s,7.2,0)],.24,GOLD)
            jewel((-10+9.07*s,6.74,0),.68,2.46,HONEY)


def _chronometer(lod):
    _windows(lod,-11.5,.23,6.92,10)
    # The timing face is part of a sealed instrument tower, not a gate.
    with place((-11.5,12.,0)):
        n = (36,20,10)[lod]
        with place(O,pitch(pi*.5)):
            turn(O,[(-2.7,4.34),(-1.3,6.82),(1.4,7.21),(2.6,6.73)],GLAZE,COAT,n)
            race((0,2.72,0),6.42,1.27,1.16,GOLD,ALLOY,n)
            stripe((0,1.5,0),7.18,.69,ICE,LIT,n)
            cyl((0,2.51,0),(0,2.79,0),5.99,MIDNIGHT,ALLOY,n)
            if lod < 2:
                race((0,2.88,0),4.23,.18,.24,COPPER,ALLOY,n)
        for i in range(12 if lod<2 else 4):
            with place((0,0,2.91),roll(i*tau/(12 if lod<2 else 4))):
                box((0,5.,0),(.47,1.31 if i%3==0 else .7,.29),IVORY,LIT,0)
        with rotor(SPIN_X,O):
            with place((0,0,3.58),roll(-.37)):
                box((0,1.56,0),(.47,6.36,.31),HONEY,LIT,0)
                box((1.7,0,0),(3.95,.61,.34),ICE,SLOW_HAND,0)
        cyl((0,0,2.64),(0,0,4.11),.81,GOLD,ALLOY,n//2)
        lantern((0,7.71,0),.66,ICE,lod)


def _parcel(lod, p, colour):
    with place(p):
        box(O,(6.66,3.24,5.97),colour,ENAMEL,.45 if not lod else 0)
        if lod==2:
            return
        for s in SIDES:
            box((s*2.6,0,0),(.43,3.54,6.28),BRONZE,ALLOY,0)
        box((0,0,3.01),(3.49,1.91,.21),SLATE,ALLOY,0)
        for j in range(3):
            box(((j-1)*.91,0,3.16),(.52,.81,.09),LAMP if j==0 else LINEN, LIT if not j else ENAMEL,0)
        if not lod:
            for i in range(5):
                box(((i-2)*1.03,1.63,0),(.39,.19,5.44),COPPER,ALLOY,.04)


def _winch(lod):
    box((-10,.81,0),(16.,1.72,9.74),GLAZE,COAT,.43 if not lod else 0)
    for s in SIDES:
        box((-10+s*7.75,7.24,0),(1.63,14.,3.45),GLAZE,COAT,.22 if not lod else 0)
        beam((-10+s*7.75,8.3,0),(-10+s*3.92,14.3,0),1.31,1.52,GOLD,ALLOY,0)
        if not lod:
            box((-10+s*7.75,6.73,1.72),(.47,8.43,.28),ICE,LIT,0)
    box((-10,14.24,0),(18.55,1.74,4.06),MARIGOLD,ENAMEL,.31 if not lod else 0)
    box((-7,14.27,0),(5.2,3.41,4.6),SLATE,ALLOY,.36 if not lod else 0)
    for s in SIDES:
        beam((-7+s*2.,14.,0),(-7+s*2.6,10.72,0),.22,.31,GOLD,ALLOY,0)
    box((-7,10.8,0),(6.36,.71,4.13),GOLD,ALLOY,0)
    _parcel(lod,(-7,8.87,0),LINEN)
    _parcel(lod,(-13.5,3.33,0),MARIGOLD)
    if lod < 2:
        _parcel(lod,(-6.6,3.33,0),VELVET)
        lantern((-17.3,15.7,0),.83,LAMP,lod)
        for i in range(5):
            with place((-16.7+i*1.34,14.24,2.14),roll(-.51)):
                box(O,(.61,1.86,.28),SLATE,ALLOY,0)


def _concourse(lod):
    # The larger gallery curves up over a projecting veranda with an
    # enclosed roof. The small outpost has a separate weather instrument.
    with place((0,2.61,0)):
        _windows(lod,10.,.64,7.89,10)
        _dome(lod,10.,8.,7.31,False)
    turn((10,0,0),[(0,4.71),(2,5.79),(3.09,7.23)],COPPER,ALLOY,12)
    if lod < 2:
        with place((10,6.11,0)):
            ring(8.56,[(-1.,-.66),(1.3,-.31),(1.47,.13),(-1.,.21)],SLATE,ALLOY,18,-1.23,1.23)
            race((0,.34,0),9.94,.22,.31,IVORY,LIT,18,2.46,-1.23)
            for j in range(7):
                with place(O,yaw((j-3)*.41)):
                    beam((0,0,9.93),(0,1.71,9.12),.25,.22,BRONZE,ALLOY,0)
            line([(9.12*sin(a*.123),1.71,9.12*cos(a*.123)) for a in range(-10,11)],.16,GOLD,ALLOY,4)
    # A covered passenger passage. Keep the whole central aperture open.
    path = cubic((-6.,2.,0),(-1.,5.96,0),(0.,6.96,0),(5.,5.,0),8 if lod==0 else 4)
    line(path,1.12,GLAZE,COAT)
    if lod!=2:
        line([add(p,(0,0,1.11)) for p in path],.19,ICE,LIT,4)


def _signal(lod):
    # A smaller weather post is suspended over the right-hand landing.
    _windows(lod,11.,.58,5.41,9)
    with place((11.,8.,0)):
        turn(O,[(-.4,5.86),(1.07,4.82),(1.94,1.77),(6,.88)],COPPER,ALLOY,12)
        lantern((0,6.31,0),1.27,ICE,lod)
        if not lod:
            race((0,.81,0),5.21,.33,.36,GOLD,ALLOY,16)
            for s in SIDES:
                line([(s*4.17,6.,0),(s*4.17,3.2,0),(s*2.63,1.22,0)],.24,COPPER)
                box((s*2.3,4.01,0),(.72,1.43,.84),HONEY,LIT,0)
        for s in SIDES:
            beam((0,2,0),(s*4.2,6.48,0),.61,.73,GOLD,ALLOY,0)
            jewel((s*4.2,6.8,0),.89,3.42,ICE if s>0 else LAMP)
    if not lod:
        line([(0,.73,0),(1.44,2.47,0),(6.31,2.47,0)],.41,COPPER)


def _assemble(lod, main, other):
    with place((-56,10.72,0),yaw(-pi*.5)):
        _bracket(lod)
        main(lod)
        other(lod)


def orchard(lod):
    _assemble(lod,_wintergarden,_concourse)


def gardens(lod):
    _assemble(lod,_wintergarden,_signal)


def freight(lod):
    _assemble(lod,_winch,_concourse)


def parcels(lod):
    _assemble(lod,_winch,_signal)


def timetable(lod):
    _assemble(lod,_chronometer,_concourse)


def watch(lod):
    _assemble(lod,_chronometer,_signal)


PARTS = (orchard, gardens, freight, parcels, timetable, watch)
