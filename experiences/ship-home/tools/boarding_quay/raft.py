# SPDX-License-Identifier: GPL-3.0-or-later
"""Copper-bound floats, Warren frames and a continuous, level landing."""
from tackle import *

SEA, LAND, MID = -5.90, 6.40, .25
EDGE_X = 6.096
FRONT, BACK = SEA+.104, LAND-.104


def boards(lod):
    # With recessed seams the upper corners are exactly y=0. The dark
    # caulking plane stops the sea showing between the planks.
    box((0,-.154,MID),(12.40,.258,12.30),TAR,ALLOY,0)
    for s in SIDES:
        box((s*6.098,-.062,MID),(.204,.124,12.3),SALT,HULL,0)
        box((0,-.062,MID+6.048*s),(11.992,.124,.204),SALT,HULL,0)
    rails = [-5.961,-3.43,-1.162,1.162,4.343,5.961]
    if lod==2:
        box((0,-.054,MID),(11.99,.108,11.89),RUSK,FLOOR,0)
        return
    n = 48 if not lod else 24
    width = 11.892/n
    # Coarser tiers retain the major joins and both brass edging rails.
    for j,(a,b) in enumerate(zip(rails,rails[1:])):
        x0,x1 = a+.035,b-.035
        for i in range(n):
            z = MID+(i+.5-n*.5)*width
            co = shade(["ac6544","bd8052","ca8d62","b77647","b17958"][(i*7+j*4+(i*j)%3)%5],rr(.94,1.04))
            w = width*.5 - (.004 if not lod else .006)
            edge = .009 if not lod else .004
            u,v = rr(0,1),rr(0,1)
            m = meshes[FLOOR]
            last = []
            crosscut = [(-w,-.034,.39),(-w,-.006,.69),(-w+edge,0.,1.),(w-edge,0.,1.),
                        (w,-.006,.62),(w,-.034,.37)] if not lod else [(-w,.0,.99),(w,.0,.98)]
            for h,t,f in crosscut:
                normal = norm((0.,.28 if t else 1.,.38*h/w if t else .0))
                current = [m.vertex((x,t,z+h),normal,shade(co,f),x*.33+u,(z+h)*.82+v) for x in (x0,x1)]
                if last:
                    m.connect(last,current)
                last=current
    for i,x in enumerate(rails):
        box((x,-.038,MID),(.066,.076,11.888),GOLD if i in (2,3) else STEEL,ALLOY,0)
    # Recessed fairleads, with a flush lip on both open berths.
    for x,z,w in [(3.,FRONT,3.66),(0.,BACK,6.63)]:
        box((x,-.071,z+(.105 if z>0 else -.105)),(w,.112,.035),GOLD,ALLOY,0)


def pontoon(x,lod):
    """Long riveted pressure skins, rolled shoulders and rope belting."""
    n = [12,8,6][lod]
    with place((x,-.915,MID),pitch(pi*.5)):
        turn(O,[(-6.08,.31),(-5.91,.54),(-5.62,.615),(5.62,.615),(5.91,.54),(6.08,.31)],
             SALT,HULL,n,True,(1.,1.04))
        if lod==2:
            return
        for u in [-5.51,-2.75,.0,2.75,5.51]:
            stripe((0,u,0),.654,.16,BRONZE,ALLOY,n)
        for d in SIDES:
            stripe((0,d*5.22,0),.648,.23,CHALK,CANVAS,n)
            cyl((0,6.07*d,0),(0,6.17*d,0),.294,COPPER,ALLOY,n)
            if not lod:
                race((0,6.18*d,0),.188,.067,.049,GOLD,ALLOY,10)
                cyl((0,6.15*d,0),(0,6.193*d,0),.121,TAR,ALLOY,8)


def framing(lod):
    for x in [-5.42,-1.84,1.84,5.42]:
        pontoon(x,lod)
        # Keel beams bear directly on the crowns of the floats.
        box((x,-.316,MID),(.52,.183,11.68),BRONZE,ALLOY,0)
    for u in [-5.56,.0,5.56]:
        if not lod:
            truss((-5.86,-.468,MID+u),(5.86,-.468,MID+u),.344,.059,9)
        else:
            box((.0,-.417,MID+u),(11.87,.307,.14),NAVY,ALLOY,0)
    for side in SIDES:
        x = side*6.07
        box((x,-.245,MID),(.196,.247,12.27),RUSK,WOOD,0)
        box((x,-.243,MID),(.228,.054,12.29),GOLD,ALLOY,0)
        z = MID+side*6.143
        box((0,-.235,z),(12.06,.227,.153),TEAK,WOOD,0)
        box((0,-.246,z),(12.06,.044,.18),GOLD,ALLOY,0)
        if not lod:
            truss((x,-.481,MID-5.94),(x,-.481,MID+5.94),.302,.035,12)
        if lod<2:
            for k in [-1,0,1]:
                # Hung on two strops, clear of the vertical travel of both craft.
                z0 = MID+side*6.183
                a = k*3.94 + (.11 if side<0 else .0)
                for d in SIDES:
                    dx = a+.43*d
                    coir([(dx,-.16,z),(dx,-.255,z0+side*.031),(dx,-.549,z0)],.021,CHALK,4)
                cyl((a-.615,-.567,z0),(a+.615,-.567,z0),.143,TAR,BUOY,8)
                for d in SIDES:
                    cyl((a+.38*d,-.567,z0),(a+.48*d,-.567,z0),.151,CHALK,BUOY,8)
            for i in range(6):
                box((x,-.281,MID+(i-2.5)*1.86),(.255,.242,.134),NAVY,ALLOY,0)


def rail_post(p, lod, guide):
    with place(p):
        if lod==2:
            box((0,.473,0),(.103,.946,.103),COPPER,ALLOY,0)
            return
        box((0,.457,.0),(.102,.914,.102),SALT,HULL,.012 if not lod else 0)
        box((0,.088,.0),(.157,.176,.157),BRONZE,ALLOY,0)
        if not lod:
            for y,c in [(.191,GOLD),(.65,BRONZE)]:
                box((0,y,0),(.119,.054,.119),c,ALLOY,0)
        if guide:
            turn(O,[(.759,.073),(.842,.089),(.963,.089),(.986,.062)],GOLD,ALLOY,7)
            stripe((0,.911,.0),.092,.087,LAMP,LIT,7)
        else:
            box((0,.879,.0),(.141,.146,.141),COPPER,ALLOY,0)


def fence(a,b,n,lod):
    marks = [mix(a,b,i/n) for i in range(n+1)]
    post(madd(a,Y,.867),madd(b,Y,.867),.082,CHALK,WOOD,.012 if not lod else 0.)
    if lod<2:
        post(madd(a,Y,.104),madd(b,Y,.104),.104,SALT,HULL)
        post(madd(a,Y,.15),madd(b,Y,.15),.032,GOLD,ALLOY)
        if lod:
            post(madd(a,Y,.52),madd(b,Y,.52),.041,SAFFRON,CORD)
        else:
            # Spliced hemp held between the two post centres.
            for p,q in zip(marks,marks[1:]):
                u,v=madd(p,Y,.542),madd(q,Y,.542)
                cord = cubic(u,madd(mix(u,v,.29),Y,-.127),madd(mix(u,v,.71),Y,-.127),v,6)
                coir(cord,.023,SAFFRON)
    return marks


def build(lod):
    boards(lod)
    framing(lod)
    # Leave no visible crossbar at either berth. Rail tops never cross
    # the helm's swept footprint, even at the two outboard corners.
    sockets={}
    spans=[((-EDGE_X,0,FRONT),(1.,0,FRONT),5),((5.,0,FRONT),(EDGE_X,0,FRONT),1)]
    for d in SIDES:
        spans.extend([((3.50*d,0,BACK),(EDGE_X*d,0,BACK),2),((EDGE_X*d,0,FRONT),(EDGE_X*d,0,BACK),8)])
    for a,b,n in spans:
        for i,p in enumerate(fence(a,b,n,lod)):
            key=tuple(round(f,5) for f in p)
            sockets[key] = sockets.get(key,False) or i==0 or i==n or (not lod and i%3==0)
    for p,light in sockets.items():
        rail_post(p,lod,light)
