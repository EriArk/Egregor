# SPDX-License-Identifier: GPL-3.0-or-later
"""Original planting on the side galleries, open to both broadside views."""
from trellis import *

PINE = "124944"
LAUREL = "329248"
LIME = "8ed64a"
REEF = "16af99"
TRUNK = "884935"
VIOLET = "a666ed"
ORANGE = "ff952d"


def frond(p, v, w, sag, c, n=4):
    # Fold along the rib. Each side receives a different highlight.
    m = meshes[LEAF]
    left, mid, right = [], [], []
    side = norm(cross(v,Y))
    normal = norm(cross(side,v))
    for j in range(n+1):
        t = j/n
        off = w*(.022+sin(pi*t)**.77)
        q = madd(madd(p,v,t),Y,sag*t*(1.4-t*2.4))
        a = norm(madd(normal,side,-.39))
        b = norm(madd(normal,side,.39))
        green = shade(c,.61+.54*t)
        left.append(m.vertex(madd(q,side,-off),a,green,0.,0.))
        mid.append(m.vertex(madd(q,Y,off*.36),normal,shade(green,1.13),0.,0.))
        right.append(m.vertex(madd(q,side,off),b,shade(green,.74),0.,0.))
    m.connect(left,mid)
    m.connect(mid,right)


def vessel(lod, c, r):
    n = (8,5,5)[lod]
    turn(O,[(-.06,.62*r),(.82,r),(1.07,.93*r)],c,ENAMEL,n)
    if not lod:
        rim_light(O,.91,r*1.02,.113,GILT,ALLOY,n)
        rim_light(O,.34,r*.89,.081,LAMP,LIT,n)


def wisteria(lod, strength):
    vessel(lod,"495480",1.09)
    y = strength
    stem = [(0,.83,0),(.23,1.9,.21),(-.29,y*.68,.4),(-.06,y-.45,.03),(.44,y,.18)]
    tube(stem,[.42,.36,.28,.21,.13],TRUNK,WOOD,6 if not lod else 4)
    for i in range([5,4,3][lod]):
        a = i*2.37 + .42*sin(strength+i)
        q = (cos(a)*1.49,y+.82*sin(2*a+strength),sin(a)*1.34)
        if lod<2:
            tube([stem[2],mix(q,stem[3],.7),q],[.19,.156,.093],TRUNK,WOOD,4)
        ell(q,(1.72,1.08,1.47),[PINE,"63a04a",LAUREL][i%3],LEAF,6 if not lod else 4,3,.45)
        # Pendulous racemes. The ends trail below the upper handrail.
        for j in range(3 if not lod else 1):
            ang = a+.97*j-.92
            at = add(q,(1.28*cos(ang),-.61,1.24*sin(ang)))
            d = .59+.37*(1.+sin(strength+3*i+2.91*j))
            hue = [VIOLET,"f693e9","ca65fc","7f71f2"][(i+j)%4]
            bud(at, .354 if not lod else .54,d,hue,CANVAS,(.19*sin(a),0.,.12))
            if not lod and (i+j)%3:
                bud(add(at,(.14,-d*.59,.097)),.265,.56,"dcaff5",CANVAS)
                bud(add(at,(-.19,-d+.08,-.121)),.113,.18,"ffe9f8")


def citrus(lod, height):
    vessel(lod,"c3723e",1.14)
    tube([(0.,.81,0.),(-.34,height*.6,.0),(.24,height,.12)],[.34,.26,.13],TRUNK,WOOD,5)
    for i in range([6,4,3][lod]):
        a = i*2.34
        p = (1.13*cos(a),height+.91*sin(a*2.),1.17*sin(a))
        if not lod:
            edge((.0,height*.44,0),p,.21,TRUNK,WOOD)
        ell(p,(1.39,1.52,1.30),["579b38","1c6d3e","a4c841"][i%3],
            LEAF,6 if not lod else 4,3,.55)
        for j in range(4 if not lod else 1):
            b = a + (j-1)*.58
            q = add(p,(1.32*cos(b),-.51+.43*sin(b*2.3),1.19*sin(b)))
            bud(q,.276,.29,ORANGE,LIT)


def fan(lod, height):
    vessel(lod,"96432c",.96)
    q = (.32,height,0)
    tube([(0.,.83,.0),(-.29,height*.65,.17),q],[.28,.22,.26],TRUNK,WOOD,5)
    if lod<2:
        for i in range(4):
            a = i*pi*.5
            frond((.0,.94,.0),(cos(a)*1.32,1.72,sin(a)*1.44),.4,1.12,LIME,3)
    for i in range([15,8,5][lod]):
        a = i*2.41
        frond(q,(2.55*cos(a),1.04+i%3*.73,2.02*sin(a)),
              .47+.09*(i%2),1.42 if i%3 else 2.61,["ee3e2c","fe6c32","ffac39","a72338"][i%4],
              4 if not lod else 3)


def lilies(lod, height):
    vessel(lod,"116683",1.79)
    if lod<2:
        rim_light(O,1.04,1.81,.18,MINT,LIT,10)
    for i in range([8,5,3][lod]):
        a = i*2.42
        base = (1.37*cos(a),1.01,1.22*sin(a))
        tip = (.93*cos(a),height*(.62+.27*sin(1.73*i)),1.11*sin(a))
        frond(base,tip,.287,.56,[REEF,LIME,PINE][i%3],4 if not lod else 3)
        if not lod and i%2:
            end = madd(base,tip,.81)
            edge(base,end,.078,PINE,LEAF)
            bud(end,.148,.59,LAMP,LIT)
    for i in range(2 if not lod else 1):
        a = i*2.21
        origin = (.89*cos(a),1.07,.81*sin(a))
        p = madd(origin,Y,(height*.35, height*.65, height*.49)[i])
        tube([origin,add(mix(p,origin,.4),(.34,.0,.0)),p],.086,LAUREL,LEAF,4)
        for j in range(9 if not lod else 6):
            b = j*2.39
            reach = 1.34 if j%2 else .88
            frond(p,(reach*cos(b),.96+j%2*.45,reach*sin(b)),.52,.19,
                  ["657cfa","9cdfff","55c5ff","9f97fd"][j%4],3 if not lod else 2)
        bud(add(p,(0,.78,0)),.54,.52,LAMP,LIT)


def planting(family, variant, lod):
    if lod==2:
        # At silhouette distance colour is carried by the crown of the
        # grove. No fruit, stalks, gaps between petals or dangling buds.
        for s in SIDES:
            for x in (-3.,6.):
                ell((x,3.4,4.9*s),(4.5,3.5,2.08),
                    VIOLET if family=="prism" else ROSE if family=="cinder" else REEF,LEAF,5,3)
        return
    for s in SIDES:
        for j,x in enumerate([-9.94,-3.14,3.6,10.14]):
            if j==0 and s==-1:
                continue
            # The tapering conch narrows towards the observation end.
            z = (4.01 if family=="sounding" else 5.04) * s
            height = 3.95 + 1.23*((j+variant+int(s>0))%3)*.89 + .19*sin(x)
            with place((x,0.,z),yaw((x+s)*.93)):
                if family=="prism":
                    wisteria(lod,height)
                elif family=="sounding":
                    lilies(lod,height)
                elif (j+int(s>0)+variant)%2:
                    fan(lod,height)
                else:
                    citrus(lod,height)
        # Flower baskets spill below the side windows where passengers
        # can see them from the original pier underneath the hall.
        for j in range(4):
            x = (j-1.5)*6.32
            if j==0 and s==-1:
                continue
            z = s*8.82
            box((x,.31,z),(4.27,.65,.98),DARK,ALLOY,0)
            box((x,.25,z+s*.5),(3.96,.198,.085),GOLD,ALLOY,0)
            for i in range(5 if not lod else 2):
                u = x+(i/(4 if not lod else 1)-.5)*(3.58 if not lod else 2.01)
                h = .42+.28*cos(i*4.6+j*1.19)
                bud((u,.63,z+s*.36),.72 if not lod else 1.1,.42+h*1.09,
                    [PINE,"5bb236",LIME][(i+j)%3],LEAF,(.27*cos(u),0.,s*.12))
                if not lod:
                    h = (.33+.17*((i+2*j)%5)) if s>0 else (.42+.26*((i+2*j)%5))
                    bud((u,-h+.19,z+s*.74),.31,h+.57,[PINE,REEF,"66ad40"][i%3],LEAF,(.18,.0,-s*.12))
                    bud((u,-1.52*h,z+s*.887),.23,.37,SCHEME[family][2],CANVAS)
