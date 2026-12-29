# SPDX-License-Identifier: GPL-3.0-or-later
"""Net loft. Two curved sail roofs, floats, creels and a fish weathervane."""
from market import *


def square(a,b,lod,first):
    # A long sag between masts and a shorter, convex span over each
    # bent. The little blue and white strips follow the seams exactly.
    start,h0=a
    stop,h1=b
    n = (10 if stop-start>5. else 6) if lod!=2 else 4
    slices = [6,4,2][lod]

    def fabric(t,w):
        x = start+(stop-start)*t
        top = h0*(1.-t)+h1*t-.752*sin(pi*t)
        y = 2.482+(top-2.482)*(1.-abs(w)**1.52*.85)
        return (x,y,1.281*w)
    rows = [[fabric(i/n,2.*k/slices-1.) for k in range(slices+1)] for i in range(n+1)]
    for j,row in enumerate(rows):
        if j%2==0 and (first or j):
            tube(row,.053 if j in (0,n) else .032,RUSK,WOOD,5)
        if not j:
            continue
        last=rows[j-1]
        for i in range(slices):
            pale=j%4 in (2,3)
            c=CHALK if pale else SALT
            mat=CANVAS if pale else HULL
            quad=(last[i],row[i],row[i+1],last[i+1])
            panel4(quad,Y,c,mat,(.89,.99,1.,.91))
        if not lod:
            tube([madd(q,Y,.026) for q in row],.018,GOLD,CORD,5)
    for s in SIDES:
        edge=[row[0 if s<0 else -1] for row in rows]
        tube(edge,.042,TEAK,WOOD,5)
        for j,(p,q) in enumerate(zip(edge,edge[1:])):
            hint=scale(Z,s)
            panel4([p,q,(q[0],2.336,q[2]),(p[0],2.336,p[2])],
                   hint,SALT if j%2 else CHALK,TAPE if j%2 else CANVAS)
            if not lod:
                foot=[(v[0],2.337-.164*sin(k*pi/4),v[2]) for k,v in enumerate(mix(p,q,k*.25) for k in range(5))]
                tube(foot,.019,GOLD,CORD,4)
                m=meshes[CANVAS]
                for i in range(1,4):
                    m.tri(*[m.vertex(pt,hint,CHALK if j%2 else WATER,0.,0.)
                            for pt in [foot[0],foot[i],foot[i+1]]])
    if lod<2:
        tube([row[slices//2] for row in rows],.039,GOLD,ALLOY,6)


def fish(p,s,lod,kite=False):
    with place(p):
        with place(O,roll(.12 if kite else pi*.5)):
            c=WATER if kite else SILVER
            ell(O,(s*.44,s*.181,s*.148),c,ENAMEL,8 if not lod else 6,5 if not lod else 3,.71)
            m=meshes[CANVAS]
            for sign in SIDES:
                pts=[(-.242, .0,.0),(-.713,sign*.221,0),(-.606,0,.0)]
                m.tri(*[m.vertex(scale(v,s),Z,SAFFRON if kite else STEEL,0,0) for v in pts])
                pts=[(-.23,sign*.092,0),(-.081,sign*.29,0),(.104,sign*.127,.0)]
                m.tri(*[m.vertex(scale(v,s),Z,CHALK,0,0) for v in pts])
                if not lod:
                    q=(s*.267,s*.049,s*.113*sign)
                    ell(q,scale((.061,.061,.038),s),GOLD,ALLOY,6,3)
                    ell(madd(q,Z,s*.029*sign),scale((.035,.035,.019),s),TAR,ENAMEL,5,3)
            if not lod:
                for x in [-.086,.064]:
                    with place((x*s,.0,.0),roll(pi*.5)):
                        turn(O,[(-.029*s,.174*s),(.029*s,.178*s)],CHALK if kite else LAGOON,
                             CANVAS,9,False,(1.053,.873))


def creel(p,lod):
    with place(p):
        n=10 if not lod else 6
        turn(O,[(0,.292),(.063,.322),(.41,.244),(.47,.123)],TEAK,CORD,n)
        for y,r in [(.032,.327),(.328,.279),(.462,.148)]:
            stripe((0,y,0),r,.034,SAFFRON,CORD,n)
        if not lod:
            for i in range(n):
                with place(O,yaw(i*tau/n)):
                    coir([(0,.014,.295),(0,.111,.328),(0,.398,.258),(0,.482,.134)],.015,CHALK,4)
            race((0,.471,0),.143,.04,.055,GOLD,ALLOY,10)
            cyl((0,.46,0),(0,.476,0),.113,TAR,PLAIN,8)


def build(lod):
    frame(lod,TEAK)
    marks=[(-4.558,3.864),(1.142,4.892),(4.558,3.515)]
    for x,y in marks:
        turn((x,2.201,0.),[(0,.107),(y-2.174,.061),(y-1.972,.059)],TEAK,WOOD,8 if not lod else 5)
        stripe((x,y+.097,0),.082,.126,GOLD,ALLOY,6)
        for s in SIDES:
            coir([(x,2.34,s*1.137),(x,y+.104,0)],.022,SAFFRON)
            if lod<2:
                post((x,2.329,s*1.),(x,2.77,.0),.076,RUSK)
    for j,(a,b) in enumerate(zip(marks,marks[1:])):
        square(a,b,lod,j==0)
    post((1.142,5.0,0),(1.142,5.67,0),.065,BRONZE,ALLOY)
    fish((1.28,5.393,.0),1.24,lod,True)
    if lod==2:
        return
    for s in SIDES:
        bunting((s*4.5,2.194,1.178),(s*2.222,2.194,1.178),.083,5,.173,lod)
    for j in range(5 if not lod else 3):
        x=2.64+j*(.346 if not lod else .652)
        h=.465+sin(j*1.372)*.088
        p=(x,1.749-.038*cos(j*1.45),.445)
        coir([madd(p,Y,.37*h),(x,2.226,.545)],.012,CHALK,4)
        fish(p,h,lod)
    for u in [-4.069,-3.386,-2.694]:
        creel((u,TOP,.821),lod)
        jar((u,1.43,-.234),.214,.323,LAGOON,lod)
    for i in range(4):
        x=2.573+i*.523
        q=(x,TOP+.213,.732)
        ell(q,(.22,.234,.22),[GARNET,WATER,SAFFRON,WATER][i],ENAMEL,7,4,.56)
        stripe(q,.225,.06,CHALK,CORD,7)
        cyl(madd(q,Y,.196),madd(q,Y,.268),.056,TEAK,WOOD,6)
