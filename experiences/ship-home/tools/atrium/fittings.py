# SPDX-License-Identifier: GPL-3.0-or-later
"""Fittings in metres. Local +Z faces a visitor, Y points up."""
from joinery import *
from hall.metalwork import corners
from west.fittings import rivet
from west.profiles import loop

BRASS, EDGE, HONEY, MILK = 'd79453', 'f1be76', 'ffb458', 'ffe6a3'
BLACK, FOAM, PEWTER, STONE = '101b30', 'f6f1dd', '546685', 'c4c8c5'
TILE, RUSSET, AQUA, WINE = '314258', 'aa5635', '73ffeb', '822743'
DARKWOOD, OAK, REDWOOD = '63302a', 'b8653b', '913d2c'
OCEAN, LAGOON = '164451', '278383'
WHITE = 'ffffff'
# Finish 8 is enamel tinted per address. Finish 6 is the trim in the livery.
TRIM = CORD


def slab(p, size, colour, mat=ENAMEL, r=.045, b=.013):
    plate(p, size, colour, mat, r, b, 1)


def top(p, size, colour, mat=ENAMEL, r=.05, b=.01):
    table(p, size, colour, mat, r, b, 2)


def lens(p, r, colour, rim_colour=BRASS):
    disc(p, r, BLACK, ENAMEL, .03, 12)
    disc(add(p, (0, 0, .01)), .88*r, rim_colour, ALLOY, .013, 12)
    disc(add(p, (0, 0, .014)), .69*r, colour, LIGHT, .005, 12)


def cuff(p, radius, height, colour, mat=ALLOY, n=16):
    x, y, z = p
    turn((x, y, z), [(-height/2, radius), (height/2, radius)], colour, mat, n)


def strip(p, w, h, radius, width, colour, mat=ALLOY, n=4):
    """Flat pinstripe in a rounded rectangle, without a hollow duplicate."""
    m = meshes[mat]
    rings = []
    for k in (0, width):
        row = [m.vertex(add(p,(x,y,0)), Z, colour, x, y)
               for x,y,_,_ in loop(w-2*k,h-2*k,max(.001,radius-k),n)]
        rings.append(row+[row[0]])
    m.connect(*rings)


def crescent(p, radius, width, colour, mat=ALLOY, start=0., end=tau, n=30):
    m = meshes[mat]
    prev = None
    for i in range(n+1):
        a = start+(end-start)*i/n
        side = (sin(a),cos(a),0)
        row = [m.vertex(madd(p,side,r), Z, colour, a, r) for r in (radius,radius-width)]
        if prev:
            m.connect(prev,row)
        prev = row


def bell_lamp(p, cord, scale=1.):
    """Spun copper reflector, enamel shade and exposed milk-glass globe."""
    with place(p):
        r = scale
        cyl((0, .186*r, 0), (0, cord, 0), .012*r, BRONZE, ALLOY, 6)
        cuff((0,cord-.032,0),.085*r,.072,BRASS,ALLOY,10)
        turn(O, [(a*r,b*r) for a,b in ((.0,.267),(.048,.249),(.133,.142),(.153,.069),
                                       (.219,.065),(.243,.037))], WHITE, COAT, 16, False)
        cuff((0,.015*r,0),.268*r,.034*r,EDGE,ALLOY,18)
        cuff((0,.184*r,0),.073*r,.037*r,BRASS,ALLOY,12)
        turn(O,[(-.128*r,.02*r),(-.113*r,.104*r),(-.058*r,.187*r),(.012*r,.218*r)],
             MILK,LIGHT,14)


def trunk(p, w, h, d, colour, mat=ENAMEL):
    """Transit case. Latches cross the actual seam of the insulated lid."""
    with place(p):
        top((0,.48*h,0), (w,h*.94,d), colour, mat, .069, .02)
        top((0,.85*h,0), (w+.017,.034,d+.017), BLACK)
        top((0,.938*h,0), (w+.008,.124*h,d+.008), PEWTER)
        for s in SIDES:
            x = .31*s*w
            box((x,h*.49,0),(.072*w,h*1.024,d+.024),BRONZE,ALLOY,.008)
            box((x,h*.858,d*.5+.019),(.107*w,.104*h,.035),GOLD,ALLOY,.007)
        slab((0,.535*h,d*.5),(.39*w,.252*h,.032),INK)
        box((0,.532*h,d*.5+.026),(.305*w,.068*h,.038),EDGE,ALLOY,.006)
        box((.14*w,.2*h,d*.5+.004),(.165*w,.083*h,.012),FOAM,ENAMEL,0)


def flask(p, h, r, c, mat=ENAMEL):
    with place(p):
        turn(O,[(h*t,r*k) for t,k in ((0,.81),(.05,1),(.61,1),(.71,.89),(.82,.47),(.94,.47))],
             c,mat,12)
        cuff((0,.966*h,0),r*.59,.086*h,BRASS,ALLOY,10)
        cuff((0,.36*h,0),r*1.013,.22*h,MILK,ENAMEL,12)


def leaves(p, h, r, seed, tone, flower):
    """Ridged leaves, brushed-out tips and lantern-shaped buds."""
    rng = Random(seed)
    m = meshes[LEAF]
    with place(p):
        for j in range(30):
            a = 2.4*j + rng.uniform(-.12, .12)
            v = (j+.5)/30
            width = rng.uniform(.09,.21)*r
            y = (.29+.81*v)*h*rng.uniform(.79,1.05)
            dx = r*(1.08-.67*v)*rng.uniform(.85,1.14)
            base = shade(tone[j%len(tone)], rng.uniform(.78,1.21))
            with place(O, yaw(a)):
                last = None
                for k in range(6):
                    u = k*.2
                    center = (.077*r*sin(u*4), y*(u+.26*sin(pi*u)), dx*(u**1.4))
                    side = (.048,.71,1.,.91,.48,.01)[k]*width
                    row = []
                    for s in SIDES+(0,):
                        q = add(center,(s*side, -.31*side*abs(s),0))
                        n = norm((s*.56,1.,-.93+u*.87))
                        row.append(m.vertex(q,n,shade(base,(.54+.61*u)*(.91 if s else 1.24)),s,u))
                    row = [row[0],row[2],row[1]]
                    if last:
                        m.connect(last,row)
                    last = row
        for j in range(7):
            a = 2.4*j
            tip = (.47*r*cos(a),h*rng.uniform(.6,1.07),.52*r*sin(a))
            tube([O,madd(scale(tip,.67),Y,.1*h),tip],.006,'669e63',LEAF,4)
            with place(tip,roll(.38*sin(a))):
                turn(O,[(-.009,.018),(.017,.045),(.072,.031),(.084,.006)],flower,LEAF,7)
                cuff((0,.081,0),.015,.014,MILK,LIT,7)


def fern(colours, flower, seed=17):
    turn(O,[(0,.34),(.04,.36),(.11,.366),(.4,.46),(.47,.46),(.52,.421)],WHITE,COAT,24)
    for y,r in ((.065,.371),(.4,.476),(.488,.469)):
        cuff((0,y,0),r,.024,EDGE,ALLOY,24)
    cuff((0,.515,0),.388,.031,DARKWOOD,WOOD)
    leaves((0,.524,0),1.035,.711,seed,colours,flower)


def tumbler(p, colour):
    with place(p):
        turn(O,[(0,.039),(.019,.052),(.11,.058),(.113,.049),(.052,.043)],colour,ENAMEL,12,False)
        cuff((0,.094,0),.049,.006,'57201a',WOOD,12)
        cuff((0,.104,0),.059,.008,EDGE,ALLOY,12)
        with place((.054,.058,0),pitch(pi*.5)):
            hoop(O,.033,.008,colour,ENAMEL,10,5)


def exchange_icon(p, size):
    """Crate and two directions of travel. The same badge is in the paving."""
    with place(p):
        with place(O,(scale(X,size),scale(Y,size),scale(Z,size))):
            stroke([(0,.32),(.283,.162),(.283,-.146),(0,-.313),(-.283,-.146),(-.283,.162),(0,.32)],
                   .05,MILK)
            stroke([(-.28,.161),(0,.008),(.28,.161)],.043,MILK)
            stroke([(0,.008),(0,-.303)],.043,MILK)
            for s in SIDES:
                with place(O,roll(pi*.5*(1-s))):
                    stroke([(-.2,.463),(.295,.463),(.148,.61)],.052,AQUA,LIT)
                    stroke([(.3,.463),(.152,.315)],.052,AQUA,LIT)
