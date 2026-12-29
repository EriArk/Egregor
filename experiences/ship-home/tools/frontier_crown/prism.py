# SPDX-License-Identifier: GPL-3.0-or-later
"""Prism. Opposed receivers cantilever from the cap beneath the meridian.

The existing tilted brass hoop must pass *behind* the optical arms. The
clock has a real escapement and open sky between its crystal and the ring.
"""
from mill import *


def _saddle(lod):
    n = (28,16,10)[lod]
    turn(O,[(83,16),(86,19),(88,18),(90,11),(91,5)],GLAZE,COAT,n)
    stripe((0,86.7,0),19.2,1.26,GOLD,ALLOY,n)
    if lod < 2:
        stripe((0,89.4,0),13.6,.74,PRISM,LIT,n)
        band(6,91.,2.6,1.7,COPPER,ALLOY,n)


def _boom(lod, y, z):
    # Yoke clears the crystal. The two arcs share a bolted shoulder.
    path = cubic((0,83,10),(0,85,28),(0,y+4,z-16),(0,y,z),(12,7,4)[lod])
    blade([(*p,3.1-1.3*i/len(path),3.85-1.7*i/len(path),1.-.17*i/len(path))
           for i,p in enumerate(path)],LINEN)
    if lod == 2:
        return
    for s in SIDES:
        line([(s*(3.11-1.3*i/len(path)),p[1],p[2]) for i,p in enumerate(path)],.68,COPPER)
        if not lod:
            line([(s*(3.16-1.3*i/len(path)),p[1]+1.3,p[2]) for i,p in enumerate(path)],.33,ICE,LIT,5)
    line(cubic((0,76,12),(0,67,32),(0,y-13,z-26),(0,y,z),8),1.17,GOLD)
    with place(path[2]):
        jewel(O,3.85,8.,AMETHYST)


def _dial(lod, y, z, r):
    # Clamp the outside of the clock. Keep both hands and the open dial
    # clear instead of carrying the box spar through the glass.
    upper = (0,y+r*.6,z-r*.8)
    lower = (0,y-r*.28,z-r*.96)
    path = cubic((0,83,11),(0,85,24),madd(upper,Z,-6),upper,(9,6,3)[lod])
    blade([(*p,3.,3.31) for p in path],LINEN)
    under = cubic((0,77,11),(0,67,22),madd(lower,Z,-10),lower,(9,6,4)[lod])
    line(under,2.14,COPPER,ALLOY,6)
    if lod<2:
        for s in SIDES:
            line([madd(p,X,3.04*s) for p in path],.91,GOLD)
            line([madd(p,X,2.09*s) for p in under],.42,ICE,LIT,5)
        for q in (lower,upper):
            cyl(madd(q,X,-3.43),madd(q,X,3.43),2.68,COPPER,ALLOY,10)
            cyl(madd(q,X,-3.64),madd(q,X,3.64),1.24,LAMP,LIT,8)
    n = (40,26,16)[lod]
    with place((0,y,z)):
        # Axis points along X. A shallow brass bevel encloses a graduated
        # face on both sides of the same open bearing.
        with place(O,roll(pi/2)):
            race(O,r,4.4,4.7,GLAZE,COAT,n)
            race(O,r+2.29,1.14,3.06,GOLD,ALLOY,n)
            turn(O,[(-6,2.8),(-3,5.4),(3,5.4),(6,2.8)],BRONZE,ALLOY,n//2)
            if lod < 2:
                for s in SIDES:
                    race((0,s*2.34,0),r,1.2,1.,PRISM,LIT,n)
                race(O,r*.62,.84,1.31,COPPER,ALLOY,n)
        for i in range(4 if lod==2 else 12):
            with place(O,pitch(i*tau/12 if lod!=2 else i*pi/2)):
                if i%3==0 or lod==2:
                    box((0,r,0),(5.61,6.26,4.57),GOLD,ALLOY,.57 if not lod else 0)
                    box((0,r+1.4,0),(6.17,2.53,2.19),IVORY,LIT,0)
                    beam((0,2.,0),(0,r-2.,0),1.82,1.21,SLATE,ALLOY,0)
                else:
                    box((0,r-.67,0),(5.49,2.41,1.14),ICE,LIT,0)
                    if not lod:
                        box((0,r*.64,0),(1.91,2.09,1.37),GOLD,ALLOY,.21)
        with rotor(SPIN_X,O):
            for s in SIDES:
                with place((3.9*s,0,0),pitch(.6*s)):
                    blade([(0,-.37*r,0,.39,.33),(0,-.26*r,0,.72,1.46),
                           (0,0,0,.83,1.67),(0,.79*r,0,.43,1.01),(0,.95*r,0,.22,.11)],GOLD,ALLOY)
                    if lod < 2:
                        beam((s*.67,2.,0),(s*.42,.81*r,0),.4,.86,ICE,PILOT,0)
                        jewel((0,-r*.32,0),1.4,4.,LAMP)
        cyl((-6.65,0,0),(6.65,0,0),2.17,ICE,LIT,n//2)


def _fan(lod, y, z, span, leaves):
    # The receiver opens in discrete glazed gores between radial struts.
    # Wide tips rake aft, making parallax visible from either transit lane.
    _boom(lod,y,z)
    with place((0,y,z)):
        outer = []
        angles = [(-.52+1.41*i/leaves) for i in range(leaves+1)]
        for i, a in enumerate(angles):
            f = i/leaves
            d = span*(.81+.19*sin(f*pi))
            q = (7.*sin(pi*f)-3.,sin(a)*d,cos(a)*d)
            outer.append(q)
            beam(O,q,1.29,1.74,GOLD,ALLOY,0)
            if lod!=2:
                jewel(q,1.77,4.88,ICE if i%2 else LAMP,5)
        for i, (a,b) in enumerate(zip(outer,outer[1:])):
            p = mix(a,b,.5)
            h = length(sub(b,a))*.44
            blade([(*scale(p,.15),.32,h*.09,.47),(*scale(p,.53),1.74,h*.56,.91),
                   (*scale(p,.89),1.21,h,1.),(*scale(p,1.06),.51,h*.68,1.22),
                   (*scale(p,1.11),.31,h*.09,1.43)],AMETHYST if i%2 else "7296c6", GLASS_INK)
            if lod < 2:
                # Glazed feathers have a silver midrib on *both* faces.
                # The four stations match the blade thickness above.
                for s in SIDES:
                    vein = [madd(scale(p,t),X,s*thickness) for t,thickness in
                            ((.15,.31),(.53,1.76),(.89,1.22),(1.06,.52))]
                    line(vein,.37,SILVER,ALLOY,4)
                    if not lod:
                        u = .83
                        a1 = madd(scale(mix(a,b,.10),u),X,s*1.42)
                        b1 = madd(scale(mix(a,b,.90),u),X,s*1.42)
                        line([a1,madd(scale(p,u+.055),X,s*1.32),b1],.48,PRISM,LIT,5)
        if lod < 2:
            line([scale(p,.28) for p in outer],.98,COPPER)
        cyl((-5.5,0,0),(5.5,0,0),5.6,GLAZE,COAT,(16,10,6)[lod])
        cyl((-6,0,0),(6,0,0),3.8,GOLD,ALLOY,(16,10,6)[lod])
        cyl((-6.6,0,0),(6.6,0,0),2.81,PRISM,LIT,(16,10,6)[lod])


def _comb(lod, y, z):
    _boom(lod,y,z)
    with place((0,y,z)):
        shape = cubic((0,0,-11),(0,3,3),(0,10,27),(0,-23,44),(15,10,6)[lod])
        blade([(*v,3.21,3.46-.12*i) for i,v in enumerate(shape)],GLAZE,COAT)
        for i in range(6):
            t = .17+.144*i
            p = cubic((0,0,-11),(0,3,3),(0,10,27),(0,-23,44),100)[round(t*100)]
            with place(p,pitch(.34+.097*i)):
                h = 25.-2.7*i
                blade([(0,-h,0,.31,.24),(0,-.8*h,0,1.41,1.21),(0,0,0,2.1,2.1),
                       (0,h*.68,0,1.32,1.52),(0,h,0,.32,.41)],LINEN)
                if lod < 2:
                    for s in SIDES:
                        jewel((0,h*s,0),1.65,6.,PRISM)
                        box((0,s*2.42,0),(5.13,1.74,4.78),COPPER,ALLOY,0)
                    if not lod:
                        line([(-1.16,-.78*h,0),(-2.38,0,0),(-1.31,.71*h,0)],.46,ICE,LIT,5)


def transit(lod):
    _saddle(lod)
    _dial(lod,63,62,27)
    with place(O,yaw(pi)):
        _fan(lod,62,39,48,5)


def heliograph(lod):
    _saddle(lod)
    _fan(lod,55,43,54,7)
    with place(O,yaw(pi)):
        _fan(lod,70,37,40,5)


def harmonic(lod):
    _saddle(lod)
    _comb(lod,68,42)
    with place(O,yaw(pi)):
        _dial(lod,54,71,22)


def duplex(lod):
    _saddle(lod)
    _dial(lod,65,49,19)
    with place(O,yaw(pi)):
        _dial(lod,52,69,30)


PARTS = (transit, heliograph, harmonic, duplex)
