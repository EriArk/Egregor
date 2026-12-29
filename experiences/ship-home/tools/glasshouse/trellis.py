# SPDX-License-Identifier: GPL-3.0-or-later
"""A high lift and kinetic arcade for the Atlas transfer bridge.

Metres, Y up. Only the base touches the old steelwork. Above the two
occupied trusses the column bends off the axis of the boarding desk.
"""
from mill import *

FLOOR_AT = (-66., 41., 32.5)
HALF = 14.62
DARK = "162941"
MINT = "8cdfc6"
BONE = "fae6bc"
GILT = "ffa954"
SLIP = "6682a1"
HEAT = "ff7141"
ROSE = "ed896d"
CLOUD = "fff2cf"
SCHEME = {
    "prism": ("503b88", "9e84db", "ccaaff", "9fc9fc"),
    "cinder": ("853b32", "da844c", "ffb548", "ffc783"),
    "sounding": ("125e71", "44bdae", "89f2e6", "76d5ea"),
}


def rim_light(p, y, r, h, colour, material, sides):
    stripe(add(p,(0,y,0)),r,h,colour,material,sides)


def bud(p, r, h, colour, mat=LIT, skew=(0.,0.,0.)):
    """Octahedral bulbs, also used for the smallest leaves and fruit."""
    m = meshes[mat]
    v = norm((skew[0],h,skew[2]))
    hi = m.vertex(add(madd(p,Y,h),skew),v,shade(colour,1.14),0.,0.)
    foot = m.vertex(sub(madd(p,Y,-h),skew),scale(v,-1),shade(colour,.65),0.,0.)
    rim = [m.vertex(madd(p,d,r),d,colour,0.,0.) for d in (X,Z,scale(X,-1),scale(Z,-1))]
    for i in range(4):
        m.tri(hi,rim[i-1],rim[i])
        m.tri(foot,rim[i],rim[i-1])


def sample(path, t):
    j = min(len(path)-2, int(t*(len(path)-1)))
    return mix(path[j], path[j+1], t*(len(path)-1)-j)


def edge(a, b, width, colour, finish=ALLOY):
    beam(a, b, width, width, colour, finish, 0)


def sheet(points, outside, colour, finish, shade_top=1.):
    """Panels with explicit outward winding, also on the two gables."""
    m = meshes[finish]
    a, b, c, d = points
    n = norm(cross(sub(b,a),sub(c,a)))
    if length(n) < .9:
        n = norm(cross(sub(c,a),sub(d,a)))
    if dot(n,outside)<0:
        n = scale(n,-1)
    assert length(n) > .99
    m.quad(*[m.vertex(p,n,shade(colour,shade_top if i in (1,2) else 1.),0,0)
             for i,p in enumerate(points)])


def stem(family, lod):
    # Prism has a second deck over the gangway. Seat its stepped ferrule
    # on the top chord, clear of the next upper deck. The other two use
    # the floor plate at -1.201, directly between the two original rails.
    dark, trim, lumen, _ = SCHEME[family]
    prism = family=="prism"
    x, y, z = (-72.83,3.45,5.4) if prism else (-74.45,-1.31,0.)
    m = [9,6,5][lod]
    start = (x,10.,z)
    with place((x,0,z)):
        turn(O,[(y,1.76 if prism else 2.9),(8.82 if prism else .14,1.89 if prism else 2.8),
                (9.09 if prism else 1.32,1.61),(10.21,1.57)],dark,ENAMEL,m)
        for h in ([9.24] if prism else [.0,1.65,7.82]):
            rim_light(O,h,1.87 if h else 2.85,.33,lumen,LIT,m)
    # A pair of bowed load paths, each tied to both the pier and the
    # gallery above. Open space frames the existing clock or greenhouse.
    end = (-76.25,32.91,26.2)
    path = cubic(start,(x,18.,z+2.),(-74.67,27.1,23.8),end,(10,7,4)[lod])
    for side in SIDES:
        rail = [madd(p,X,side*(1.26+sin(pi*i/(len(path)-1))*1.49))
                for i,p in enumerate(path)]
        tube(rail,.84,trim,ALLOY,6 if lod<2 else 4)
        if lod<2:
            tube([madd(p,X,.721*side) for p in rail],.196,GOLD,ALLOY,5)
            tube([madd(p,Z,-.81) for p in rail],.164,lumen,PILOT,4)
    tube(path,.98,DARK,ALLOY,m)
    # Fork to the centre of the observation gallery.
    for s in SIDES:
        high = (-55.,39.46,32.5+s*6.)
        branch = cubic((-74.61,32.81,26.),(-68.,32.69,30.),(-61.,35.5,high[2]),high,[9,6,3][lod])
        tube(branch,[.94-i*.47/(len(branch)-1) for i in range(len(branch))],dark,ENAMEL,6)
        if lod<2:
            tube([madd(p,Y,-.72) for p in branch],.121,GOLD,ALLOY,5)
            for i in (2,4):
                p = branch[i]
                edge(p,(p[0]+1.14,40.36,p[2]),.41,trim)
    if lod<2:
        spring = sample(path,.46)
        outer = (-71.,39.86,39.18)
        arc = cubic(spring,(-74.,29.8,14.),(-73.,26.9,35.4),outer,9)
        tube(arc,.64,BONE,ENAMEL,7)
        tube([madd(p,Y,-.59) for p in arc],.179,lumen,LIT,4)
        # Curved cross-ties terminate on the upper rail, even where
        # the keel turns out beyond the end of the stair landing.
        rail = [sample(path,.80),(-70.7,33.32,29.1),(-71.,40.27,39.15)]
        tube(rail,.31,trim,ALLOY,5)
        for j in range(2,9):
            edge(arc[j],sample(rail,(j-2)/7.),.147,COPPER)
        # Visible lift capsule and the two unsheathed return lines.
        mid = sample(path,.55)
        with place(mid,basis(sub(sample(path,.58),sample(path,.51)))):
            turn(O,[(-2.72,1.22),(-2.21,1.92),(1.82,1.92),(2.77,1.21)],DARK,ALLOY,m)
            rim_light(O,.23,1.96,2.47,ICE,LIT,m)
            rim_light(O,-1.67,1.96,.32,GOLD,ALLOY,m)
            for i in range(6):
                with place(O,yaw(i*pi/3)):
                    box((0.,.06,1.96),(.33,4.18,.2),GOLD,ALLOY,0)
        edge(sample(path,.89),(-72.85,40.19,37.5),.28,trim)
    turn(end,[(-1.04,.99),(-.42,3.32),(.28,3.67),(.83,2.61)],dark,ALLOY,m)
    rim_light(end,.14,3.79,.33,lumen,LIT,m)


def stair(lod, dark, trim, lumen):
    # The last eight metres wrap around an open lift well. Individual
    # treads at close range, a continuous curved stringer beyond.
    with place((-10.25,0.,-6.30)):
        n = (11,7,5)[lod]
        turn(O,[(-7.88,1.51),(-6.59,1.21),(-.54,1.21),(.62,.95)],DARK,ALLOY,n)
        for y in ([-6.31,-3.49,-.62] if not lod else [-3.49]):
            rim_light(O,y,1.29,.18,lumen,PILOT,n)
        steps = (38,14,9)[lod]

        def point(i,r,h):
            a = tau*1.26*(i/steps-1.)
            return (r*sin(a), -7.14 + 7.14*i/steps + h, r*cos(a))

        if lod==0:
            for i in range(steps):
                h = -7.14+7.14*(i+.5)/steps
                with place((0,h,0), yaw(tau*1.26*((i+.5)/steps-1))):
                    box((0,0,1.94),(.556,.16,1.82),trim if i%4 else GILT,ALLOY,0)
                    if i%3==0:
                        box((0,.51,2.79),(.064,1.05,.064),BONE,ALLOY,0)
        for r,h,w,c in [(2.66,-.24,.157,dark),(2.8,1.07,.092 if not lod else .18,lumen)]:
            if lod==2 and h<.0:
                continue
            tube([point(i,r,h) for i in range(steps+1)],w,c,LIT if h>0 else ALLOY,4)
        if lod==1:
            for i in range(steps):
                sheet([point(i,1.,0),point(i+1,1.,0),point(i+1,2.8,0),point(i,2.8,0)],Y,trim,ENAMEL)


def platform(lod, family):
    dark, trim, lumen, _ = SCHEME[family]
    # Raised side terraces leave a stairwell on the -X, -Z corner.
    box((0,-.51,.0),(29.82,1.02,7.7),DARK,ALLOY,0)
    for sign in SIDES:
        left = -6.81 if sign<0 else -14.91
        right = 14.91
        w = right-left
        cx = (left+right)*.5
        box((cx,-.49,sign*6.43),(w,.98,5.2),dark,ENAMEL,0)
        box((cx,-.29,sign*9.06),(w,.29,.34),lumen,LIT,0)
        if lod<2:
            box((cx,-.84,sign*9.06),(w,.21,.35),GOLD,ALLOY,0)
            for j in range(7):
                p = (left+.86+(w-1.72)*j/6.,-.92,sign*8.86)
                edge(p,(p[0],-1.66,sign*2.8),.24,trim)
                if not lod:
                    edge(p,add(p,(0.,1.15,0.)),.19,BONE)
    # Gilt ribbed keel and a sunburst just above the passenger's eye.
    # Underside detail matters on the actual low, upward-looking approach.
    box((.0,-1.18,.0),(29.92,.61,5.91),dark,ENAMEL,0)
    for s in SIDES:
        box((s*14.92,-.41,0),(.24,.41,17.93),CLOUD,LIT,0)
        if lod<2:
            box((0,-1.42,s*2.78),(29.84,.31,.37),GILT,ALLOY,0)
    n = [18,10,7][lod]
    with place((.91,-1.73,.0)):
        turn(O,[(-.77,2.7),(-.49,3.69),(.54,4.05)],DARK,ALLOY,n)
        rim_light(O,-.36,3.84,.209,ICE,LIT,n)
        if lod<2:
            turn(O,[(-.84,1.29),(-.8,2.76)],lumen,LIT,n)
            race((0.,-.852,0.),1.69,.21,.14,GOLD,ALLOY,n)
            for k in range(12):
                with place(O,yaw(k*pi/6.)):
                    box((0.,-.92,2.22),(.178,.17,1.11),dark,ENAMEL,0)
        jewel((0,-1.09,0),.62,1.28,CLOUD,6)
    stair(lod,dark,trim,lumen)


def vestibule(family, lod):
    # The minus-X veranda steps below the original sill. On approach
    # one sees through the columnettes into a lit, leafy first gallery.
    dark, trim, lumen, _ = SCHEME[family]
    with place((-14.47,0.,2.28)):
        arc = []
        n = (12,8,4)[lod]
        for i in range(n+1):
            a = (i/n-.5)*pi
            x = .34-1.31*cos(a)
            z = 4.36*sin(a)
            p = (x,-2.77,z)
            arc.append(p)
            if i%2==0:
                edge(p,(x*.37,-.19,z),.21,GOLD)
                if not lod:
                    bud((x,-3.07,z),.27,.44,lumen,PILOT)
            if i==0:
                continue
            low = arc[i-1]
            sheet((low,add(low,(0,.37,0)),add(p,(0,.37,0)),p),scale(X,-1),trim,ALLOY)
            sheet((low,p,(2.93,-2.77,z),(2.93,-2.77,low[2])),scale(Y,-1),dark,ENAMEL)
            if not lod:
                # Recessed windows with the edge turned toward the pad.
                panel = [(2.84,h,v) for v,h in [(low[2],-2.72),(low[2],-.71),(z,-.71),(z,-2.72)]]
                sheet(panel,scale(X,-1),lumen if i%3 else DARK,PILOT if i%3 else ENAMEL)
                edge((2.81,-2.79,z),(2.81,-.6,z),.194,dark)
            if i%2 and lod<2:
                ell((x+.44,-2.07,z),(.67,.59,1.02),"37ac65",LEAF,4,3)
                bud((x+.13,-1.57,z),.25,.32,lumen,PILOT)
        tube(arc,.185,lumen,LIT,5 if not lod else 4)
        if lod<2:
            tube([add(p,(0,1.03,0)) for p in arc],.077,CLOUD,ALLOY,4)
            for s in SIDES:
                edge((.23,-2.76,4.3*s),(2.9,-.94,4.3*s),.3,trim)
                edge((3.05,-2.76,4.3*s),(3.05,-.41,4.3*s),.28,BONE)
