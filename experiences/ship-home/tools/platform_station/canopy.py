# SPDX-License-Identifier: GPL-3.0-or-later
"""A high return from the original kiosk to the windscreen over the seats."""
from mill import *

FRONT,REAR = .793,-2.147
OUTER,INNER = -6.358,-2.762


def path(edition):
    if edition=='prism':
        # A pair of broken slopes and a faceted central skylight.
        return [(-6.358,2.98),(-5.959,3.346),(-5.471,3.779),(-5.033,4.088),
                (-4.614,4.26),(-4.227,4.021),(-3.786,3.815),(-3.209,3.439),(-2.762,3.45)]
    if edition=='cinder':
        # Folded heat louvres on the engine room.
        return [(-6.358,3.147),(-6.194,3.432),(-5.173,3.918),(-5.109,3.542),
                (-4.072,4.083),(-3.974,3.568),(-3.377,3.697),(-2.762,3.45)]
    # A shell with a raised lip curls gently around the tide dial.
    return [(OUTER+(INNER-OUTER)*t,3.062+.388*t+.849*sin(pi*t)+.137*sin(t*tau))
            for t in (j/16 for j in range(17))]


def sail(edition):
    profile=path(edition)
    tone=TINT[edition]
    for j,((x,h),(u,v)) in enumerate(zip(profile,profile[1:])):
        n=(h-v,u-x,0)
        # Leave a strip of glass between aligned spars. Both faces use
        # the same opaque atlas material as the original lamp glazing.
        if edition=='prism':
            colour,finish=(VIOLET if j%2 else "b5c6ef"),LIT
        elif edition=='cinder':
            colour,finish=(PEACH,LIT) if v<h else (COAL,ALLOY)
        else:
            colour,finish=(MIST,LIT) if j%4 in [0,1] else (SEA,ENAMEL)
        for a,b in ((REAR,-1.539),(-1.539,.069),(.069,FRONT)):
            edge=a==REAR or b==FRONT
            shade_a,mat=(GLAZE,COAT) if edge else (colour,finish)
            sheet((x,h,a),(x,h,b),(u,v,b),(u,v,a),n,shade_a,mat)
        if edition!='sounding' or j%3==0:
            lug((x,h,REAR),(x,h,FRONT),.078,.068,COPPER)
        if edition=='cinder' and v>h:
            for z in [-1.331,-1.106,-.881,-.656,-.431,-.206]:
                lug((x,h+.031,z),(u,v+.031,z),.054,.057,STEEL)
    for z in (FRONT,.069,-1.539,REAR):
        line=[(x,h,z) for x,h in profile]
        tube(line,.092 if z in [FRONT,REAR] else .048,GLAZE,COAT,8)
        if z==FRONT or z==REAR:
            side=1 if z==FRONT else -1
            tube([(x,h-.017,z+side*.076) for x,h in profile],.027,GOLD,ALLOY,6)
            tube([(x,h+.055,z+side*.071) for x,h in profile],.017,IVORY,LIT,5)
    # Sockets over the actual left screen rather than uprights on the deck.
    top=profile[0][1]
    cyl((OUTER,top,REAR-.061),(OUTER,top,FRONT+.042),.108,GOLD,ALLOY,10)
    for z in (.422,-1.956):
        box((OUTER,2.533,z),(.153,.097,.373),BRONZE,ALLOY,.023)
        cyl((OUTER,2.529,z),(OUTER,top,z),.069,STEEL,ALLOY,9)
        lug((OUTER,2.712,z),(-5.873,top+.32,z),.054,.084)
        cyl((OUTER,2.651,z),(OUTER,2.726,z),.098,tone,LIT,9)
    for s in SIDES:
        z=1.001 if s>0 else -1.956
        x=INNER
        # Attach at the top of the two load-bearing brass standards.
        box((x,3.493,z-.107),(.579,.132,.602),GLAZE,COAT,.052)
        box((x,3.563,z-.107),(.482,.047,.52),GOLD,ALLOY,.012)
        if s<0:
            lug((x,3.571,z),(-3.817,profile[-3][1],z),.096,.106)
        for i in SIDES:
            rivet((x+i*.144,3.487,z+.202),.034)
    # Horizontal eave under the rider's side of the roof. Lamplight is
    # entirely baked into the stock. No real-time light or shadow.
    y=3.173 if edition=='cinder' else 3.029
    lug((OUTER,y,FRONT),(INNER,3.211,FRONT),.091,.09,STEEL)
    for j in range(3):
        t=.245+j*.203
        x=OUTER+(INNER-OUTER)*t
        y0=y+(3.211-y)*t
        y1=height_at(profile,x)
        lug((x,y0,FRONT),(x,y1,FRONT),.059,.073,GOLD)
        with place((x,y0,FRONT+.081)):
            roundel(O,.089,tone)
            if edition=='prism':
                jewel((0,-.154,0),.069,.224,OPAL,5)
            elif edition=='cinder':
                panel((0,-.089,-.043),(.257,.143,.124),SCARLET,ENAMEL,.034)
                for side in SIDES:
                    box((side*.076,-.082,.023),(.035,.073,.015),PEACH,LIGHT,0)
            else:
                tube(arc((0,-.013,-.019),.164,-pi*.894,-pi*.106,10),.018,GOLD,ALLOY,6)
                ell((0,-.161,-.016),(.047,.074,.043),MIST,LIT,9,5)
    if edition=='prism':
        fanlight(profile)
    elif edition=='cinder':
        exhaust(profile)
    else:
        chimes(profile)


def height_at(profile,x):
    for (a,y),(b,h) in zip(profile,profile[1:]):
        if a<=x<=b:
            return y+(h-y)*(x-a)/(b-a)
    raise ValueError(x)


def fanlight(profile):
    for x in [-5.88,-5.427,-4.984,-4.527,-4.103]:
        h=height_at(profile,x)
        y=3.029+(3.211-3.029)*(x-OUTER)/(INNER-OUTER)
        for s in SIDES:
            u=x+s*.226
            lug((x,y,FRONT),(u,height_at(profile,u),FRONT),.041,.045,GOLD)
        if h-y>.531:
            with place((x,y+.412,FRONT+.023)):
                jewel(O,.116,.392,VIOLET,6)
                for s in SIDES:
                    cyl((0,s*.162,0),(0,h-y-.411 if s>0 else -.39,0),.019,GOLD,ALLOY,6)


def exhaust(profile):
    # A pair of copper coolant lines travel up over the mineral hoods.
    for j in range(2):
        z=-1.27+j*1.234
        tube([(x,y+.109,z) for x,y in profile],.047,COPPER,ALLOY,7)
        for x,h in profile[::2]:
            cyl((x,h,z),(x,h+.148,z),.065,STEEL,ALLOY,8)
    for j in range(6):
        x=-6.217+.438*j
        y=height_at(profile,x)
        lug((x+.157,3.193,FRONT),(x,y,FRONT),.061,.082,COPPER)


def chimes(profile):
    for j in range(11):
        x=-6.064+.222*j
        top=height_at(profile,x)
        foot=3.175+.119*(1+sin(j*.96))
        cyl((x,foot,FRONT),(x,top,FRONT),.028,COPPER,ALLOY,7)
        cyl((x,foot,FRONT),(x,foot+.084,FRONT),.041,AQUA,LIT,7)
    for z in (FRONT,.069,-1.539,REAR):
        arc0=[(x,y+.112,z) for x,y in profile]
        tube(arc0,.038,SEA,ENAMEL,6)
