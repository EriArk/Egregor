# SPDX-License-Identifier: GPL-3.0-or-later
"""Cinder. The four casings stand on the original 81 m diagonals.

Upper service decks dock to the 14 m chimney caps at +61. Machinery
faces the quay. Every rope ends at a trolley, a sling or a drum.
"""
from mill import *

PITCH = 81 / sqrt(2)
SAFFRON = "e29629"
SEAL = "354055"


def _foot(lod):
    n = (16,12,8)[lod]
    turn(O,[(-1.38,7.12),(.2,8.21),(2.75,7.32),(4.3,4.1)],SLATE,ALLOY,n)
    if lod != 2:
        stripe((0,1.61,0),8.14,1.27,SAFFRON,ENAMEL,n)
        if not lod:
            for i in range(12):
                with place(O,yaw(i*tau/12)):
                    box((0,1.38,8.08),(1.34,2.75,.88),COPPER,ALLOY,.15)


def _rail(lod, high):
    # Four bearings, two rolled-steel lower rails. Counterbraces converge
    # at the overhead beam so the middle span remains clear for a lift.
    y = 88 if high else 70
    for s in SIDES:
        with place((0,61,s*PITCH)):
            _foot(lod)
        for dx in (SIDES if lod!=2 else (0,)):
            x = dx*3.21
            beam((x,63,s*PITCH),(x,y,s*44),3.3 if dx else 7.,3.5,GLAZE,COAT,.44 if not lod else 0)
            beam((x,64,s*PITCH),(x,y-5,s*28),2.14,2.37,GOLD,ALLOY,0)
            if not lod:
                beam((x,64,s*PITCH),(x,y-7,s*55),1.27,1.36,STEEL,ALLOY,.1)
        lantern((0,y+3,s*48.8),1.54,CINDER,lod)
    box((0,y,0),(10.,4.43,105.),GLAZE,COAT,.84 if not lod else 0)
    box((0,y-6,0),(10.,2.67,111.),SLATE,ALLOY,.64 if not lod else 0)
    if lod!=2:
        for s in SIDES:
            x = s*4.72
            box((x,y-6.,0),(1.52,1.47,111.6),GOLD,ALLOY,0)
            for j in range(12):
                z = -51.6+8.6*j
                k = 1 if j%2 else -1
                beam((x,y-3.-3*k,z),(x,y-3.+3*k,z+8.6),1.46,1.81,COPPER,ALLOY,0)
                if not lod:
                    box((s*5.14,y+.7,z+3.71),(.46,.71,5.58),HONEY if j%4 else ICE,LIT,0)
            for j in range(5):
                z = (j-2)*21.05
                box((s*5.29,y-6,z),(.67,2.49,2.24),LINEN,ENAMEL,0)


def _tackle(lod, z, top, drop):
    # Runner above the rail, travelling block below, and a reeved load.
    n = (12,8,6)[lod]
    box((0,top,z),(12.33,7.3,10.22),SAFFRON,ENAMEL,.96 if not lod else 0)
    cyl((-7,top,z),(7,top,z),2.63,SLATE,ALLOY,n)
    if lod < 2:
        cyl((-7.4,top,z),(7.4,top,z),1.39,LAMP,LIT,n)
    for side in SIDES:
        beam((side*4.91,top-2,z),(side*4.91,drop,z),.81,.91,STEEL,ALLOY,0)
        if not lod:
            beam((side*4.91,top-2,z-2.23),(side*4.91,drop,z),.41,.48,COPPER,ALLOY,0)
    box((0,drop,z),(13.31,2.94,5.18),SAFFRON,ENAMEL,.4 if not lod else 0)


def _latch(lod, z):
    # Open lifting jaws, set back from the leading edge of the tackle.
    for s in SIDES:
        path = [(s*4.42,51.,z),(s*4.61,48.3,z),(s*3.12,46.1,z),(s*2.02,46.6,z)]
        line(path,.89,GOLD,ALLOY,6)
        if not lod:
            cyl((s*4.46,49.86,z-1.71),(s*4.46,49.86,z+1.71),1.03,SLATE,ALLOY,8)
    if lod < 2:
        box((0,51,z),(7.6,1.2,5.54),SEAL,ALLOY,0)
        for i in range(4):
            box(((i-1.5)*1.76,51,z),(1.16,.68,5.86),HONEY,PILOT,0)


def _tug(lod):
    # A yard mock-up in the cradle, smaller than the flight deck. The bow,
    # bridge, empty engine rings and safety clamps are modelled on both sides.
    n = (14,10,7)[lod]
    for z in (-11,10):
        _tackle(lod,z,82,58)
        for s in SIDES:
            path = [(s*4.7,58,z),(s*11.2,53,z),(s*11.2,44,z),(s*5.1,41,z)]
            line(path,1.26,SAFFRON,ENAMEL,5)
        box((0,41,z),(11.41,2.61,2.64),SEAL,ALLOY,.29 if not lod else 0)
    with place((0,46,0),pitch(pi*.5)):
        turn(O,[(-18,2.4),(-15,5.6),(-8,6.8),(10,6.34),(17,4.),(21,.8)],LINEN,ENAMEL,n,True,(1.13,.82))
        turn(O,[(6,6.79),(8,6.68)],GLAZE,COAT,n,False,(1.13,.82))
    with place((0,51,3)):
        turn(O,[(-1,7.82),(2,6.71),(5,4.54),(5.35,1.9)],MIDNIGHT,ALLOY,n,True,(.72,1.45))
        stripe((0,2.34,0),4.52,2.13,ICE,GLASS_INK,n)
        box((0,4.4,0),(7.2,2.32,12.25),SAFFRON,ENAMEL,.93 if not lod else 0)
    # From the boarding bridge the keel and inspection cover are visible.
    with place((0,40.93,.08)):
        box(O,(6.42,1.47,14.78),SLATE,ALLOY,.57 if not lod else 0)
        if lod<2:
            box((0,-.72,0),(4.83,.71,12.56),COPPER,ALLOY,0)
            for k in range(5):
                box((0,-1.14,(k-2)*2.31),(4.1,.43,1.53),MIDNIGHT,ALLOY,0)
                if not lod:
                    box((0,-1.38,(k-2)*2.31),(3.37,.21,.57),HONEY if k==2 else STEEL,
                        PILOT if k==2 else ALLOY,0)
    for s in SIDES:
        with place((s*7.,46.,-7.2),pitch(pi*.5)):
            turn(O,[(-12.,2.9),(-7.,3.61),(7.,3.34),(11.,1.62)],GLAZE,COAT,n)
            race((0,-10,0),3.2,1.,2.3,COPPER,ALLOY,n)
            if lod < 2:
                race((0,-12.6,0),2.66,.96,1.6,GOLD,ALLOY,n)
                stripe((0,6.63,0),3.48,1.31,IVORY,ENAMEL,n)
                for j in range(6):
                    with place(O,yaw(j*tau/6)):
                        box((0,-5.,3.62),(.83,5.98,.41),SLATE,ALLOY,0)
        if lod < 2:
            for j in range(3):
                box((s*4.4,53,j*2.4-1.2),(.64,1.37,1.46),ICE,LIT,0)
            beam((s*7.54,46.3,5),(s*6.4,46.3,11),.77,1.35,MIDNIGHT,ALLOY,0)
            line([(s*7.6,46.,4),(s*6.97,45.,10),(s*4.41,45.,17),(0,45.,20.)],.47,COPPER)
            if not lod:
                box((s*3.53,48.21,16.),(.83,.91,2.56),ICE,LIT,.14)
                line([(s*3.12,41.,7.),(s*4.31,42.8,12.),(s*1.61,44.2,17.)],.37,GOLD)


def _wheel(lod, y, z, r):
    # A vented annular casing encloses a curved impeller on a fixed bearing.
    with place((0,y,z)):
        n = (32,20,12)[lod]
        with place(O,roll(pi*.5)):
            race(O,r,5.,10.,GLAZE,COAT,n)
            race(O,r-2.,10.,4.,SEAL,ALLOY,n)
            for s in SIDES:
                race((0,s*5.,0),r,1.45,1.13,CINDER,LIT,n)
            if lod < 2:
                race(O,r+2.74,1.59,4.54,COPPER,ALLOY,n)
        with rotor(SPIN_X,O):
            for j in range(9):
                with place(O,pitch(j*tau/9)):
                    blade([(-.61,2,0,1.23,1.21),(-2.23,.51*r,.051*r,1.84,2.94),
                           (-1.1,.81*r,.26*r,1.27,3.1),(.11,.89*r,.31*r,.56,2.14)],SAFFRON)
        cyl((-6.,0,0),(6.,0,0),5.02,SLATE,ALLOY,n//2)
        cyl((-6.9,0,0),(6.9,0,0),3.29,GOLD,ALLOY,n//2)
        if lod!=2:
            cyl((-7.1,0,0),(7.1,0,0),1.84,HONEY,LIT,n//2)
            for j in range(5):
                with place(O,pitch(tau*j/5)):
                    beam((4.,1.,0),(4.,r,0),1.54,2.36,COPPER,ALLOY,0)


def _crane(lod, s, h):
    z = s*PITCH
    with place((0,61,z)):
        _foot(lod)
    end = (0,h+9,s*2)
    hinge = (0,h,z)
    beam((0,61,z),hinge,7.8,8.4,SLATE,ALLOY,.89 if not lod else 0)
    beam(hinge,end,5.,4.6,GLAZE,COAT,.47 if not lod else 0)
    peak = (0,h+13,s*48)
    beam((0,h-11,z),peak,4.13,4.39,COPPER,ALLOY,.36 if not lod else 0)
    beam(peak,end,1.73,1.61,GOLD,ALLOY,0)
    beam((0,64,z),(0,h+4,s*27.),3.41,3.22,SAFFRON,ENAMEL,0)
    if lod!=2:
        for j in range(6):
            a = mix(hinge,end,(j+.12)/6.)
            b = mix(peak,end,(j+.36)/6.)
            beam(a,b,1.71,1.42,COPPER,ALLOY,0)
        box((0,h-3,z),(10.81,6.49,11.12),SAFFRON,ENAMEL,.94 if not lod else 0)
        box((0,h-3,z),(11.,2.45,7.5),MIDNIGHT,ALLOY,0)
        box((0,h-3,z),(11.3,1.28,4.7),ICE,LIT,0)
    _tackle(lod,s*7,h+7,51)
    _latch(lod,s*7)
    lantern(madd(peak,Y,1.),1.69,HONEY,lod)


def slip(lod):
    with place((-PITCH,0,0)):
        _rail(lod,True)
        _tug(lod)
    with place((PITCH,0,0)):
        _rail(lod,False)


def blower(lod):
    with place((-PITCH,0,0)):
        _rail(lod,True)
        _wheel(lod,58.,-8.,22.)
    with place((PITCH,0,0)):
        _crane(lod,1,76)


def derricks(lod):
    with place((-PITCH,0,0)):
        _crane(lod,-1,78)
    with place((PITCH,0,0)):
        _crane(lod,1,66)


def return_line(lod):
    for side in SIDES:
        with place((side*PITCH,0,0)):
            for s in SIDES:
                with place((0,61,s*PITCH)):
                    _foot(lod)
            # Nested supply and return pipes clear the original beacon.
            for j in range(2):
                height = 38 - 16*j - (8 if side>0 else 0)
                width = PITCH-6*j
                path = [(0,63,-width)]
                for i in range(17):
                    a = (i/16.-.5)*pi
                    path.append((0,65+height*cos(a),width*sin(a)))
                path.append((0,63,width))
                line(path,3.45 if j else 4.72,GLAZE if j else SAFFRON,COAT if j else ENAMEL,(10,8,5)[lod])
                if lod < 2:
                    line([add(p,(-3.45 if j else -4.72,0,0)) for p in path],.72,HONEY,LIT)
            for j in range(1,8):
                a = (j/8.-.5)*pi
                p = (0,65+(30 if side>0 else 38)*cos(a),PITCH*sin(a))
                q = (0,65+(14 if side>0 else 22)*cos(a),(PITCH-6)*sin(a))
                beam(p,q,6.62,5.32,SLATE,ALLOY,.27 if not lod else 0)
                if lod < 2:
                    with place(p,pitch(a+pi*.5)):
                        cyl((0,-1.7,0),(0,1.7,0),5.41,COPPER,ALLOY,10)


PARTS = (slip, blower, derricks, return_line)
