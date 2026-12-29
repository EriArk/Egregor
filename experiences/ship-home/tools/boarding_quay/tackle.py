# SPDX-License-Identifier: GPL-3.0-or-later
"""Straight and curved Lantern joinery, adapted to a low island landing."""
from mill import *

# Echo Orchard finish slots, plus two colours from the island dyers.
HULL, TAPE, FLAG, BUOY = 9, 12, 14, 15
CHALK, RUSK, TAR = "f6e6bf", "be7543", "182d3a"
SAFFRON, TEAK, CEDAR = "ffc957", "995837", "89432d"
FIR, LIME, LAGOON = "196e5a", "a4cf61", "2ca998"
GARNET, WATER, WINE = "ce4338", "49cdd3", "822b4c"
SALT, SHADE = "fbfbec", "243752"

# Within the market local +X points to open water. Its entire facade
# including the free edge of the canvas faces local +Z (east on deck).
STALL = (-4.8, 0., .25)
TOP = .817


def post(a, b, d, c, mat=WOOD, bevel=0.):
    beam(a, b, d, d, c, mat, bevel)


def panel4(points, outside, c, finish, tint=(.8, .99, 1., .78), uv=None):
    m = meshes[finish]
    a, b, d = points[:3]
    n = norm(cross(sub(b,a),sub(d,a)))
    if dot(n,outside)<0:
        n = scale(n,-1)
    assert length(n)>.98
    if uv is None:
        uv = [(0,0),(0,1),(1,1),(1,0)]
    m.quad(*[m.vertex(p,n,shade(c,t),*u) for p,t,u in zip(points,tint,uv)])


def coir(points, radius=.017, tone=RUSK, n=5):
    tube(points,radius,tone,CORD,n)


def latch(p, w, c=GOLD):
    with place(p):
        for s in SIDES:
            box((s*w*.5,0.,.024),(.036,.049,.059),BRONZE,ALLOY,0)
        cyl((-w*.5,0.,.05),(w*.5,0.,.05),.018,c,ALLOY,6)


def jar(p, w, h, colour, lod):
    """Thrown clay, a narrow foot and two wet glaze rings."""
    with place(p):
        n = 10 if lod==0 else 6
        turn(O,[(0,w*.61),(.19*h,w*.87),(.77*h,w),(h,w*.89)],colour,POT,n)
        if not lod:
            stripe((0,.88*h,0),w*.989,.085*h,CHALK,POT,n)
            stripe((0,.235*h,0),w*.91,.05*h,BRONZE,ALLOY,n)
            cyl((0,h-.006,0),(0,h+.004,0),w*.76,TEAK,PLAIN,n)


def leaf(a, b, width, tone, arch=.073):
    """A folded leaf. The two halves meet on the bright vein."""
    side = norm(cross(sub(b,a),Y))
    centre = madd(mix(a,b,.45),Y,arch)
    mesh = meshes[LEAF]
    for direction in SIDES:
        v = madd(centre,side,width*direction)
        v = madd(v,Y,-width*.47)
        n = norm(cross(sub(v,a),sub(b,a)))
        if n[1]<0:
            n=scale(n,-1)
        # Split each half from its outer edge to the raised centre.
        # A base-to-tip split would draw the same central triangle twice.
        mesh.quad(*[mesh.vertex(p,n,shade(tone,f),t,direction)
                    for p,f,t in [(v,.86,.48),(b,1.21,1.),(centre,1.05,.5),(a,.48,0.)]])


def blossom(centre, r, angle, colour):
    # A shallow five-lobed cup faces the walk. The curled edges catch
    # the work light while the pollen stays visible at pilot height.
    face = norm((.36*cos(angle),.56+.19*sin(angle),1.))
    right = norm(cross(Y,face))
    top = cross(face,right)
    mesh = meshes[PLAIN]

    def point(t,w,h,c):
        ray = add(scale(right,cos(t)),scale(top,sin(t)))
        p = madd(madd(centre,face,h*r),ray,w*r)
        return mesh.vertex(p,norm(madd(face,ray,-.34)),c,.0,.0)
    core = point(angle,0.,.21,"fff2a6")
    brim, tips, throat = [], [], []
    for i in range(5):
        a = angle+tau*i/5
        throat.append(point(a,.347,.063,SAFFRON))
        brim.append(point(a,.635,.339,shade(colour,.79)))
        tips.append(point(a+pi/5,1.127,.254,shade(colour,1.31)))
    for i in range(5):
        j = (i+1)%5
        mesh.tri(core,throat[i],throat[j])
        mesh.tri(throat[i],brim[i],tips[i])
        mesh.tri(throat[i],tips[i],throat[j])
        mesh.tri(throat[j],tips[i],brim[j])


def bouquet(p, scale_, lod, flowers=True, drop=.0):
    with place(p):
        for j in range(9 if not lod else 6):
            a = j*2.4 + p[0]
            w = .18+.083*(j%3)
            h = .13+.16*sin(j*3.4)-drop*(j%2)
            tip = scale((w*cos(a),h,w*sin(a)),scale_)
            leaf(O,tip,.079*scale_,[LAGOON,LIME,FIR][j%3],.126*scale_)
            if flowers and j%3==1 and not lod:
                q = madd(tip,Y,.091*scale_)
                cyl(O,q,.011*scale_,FIR,PLAIN,4)
                r = .057*scale_
                blossom(q,r,a,[GARNET,"ffa32e","ff9cb7"][j//3])


def bunting(a, b, sag, count, h, lod, alternate=False):
    def point(t):
        return madd(mix(a,b,t),Y,-sag*4*t*(1.-t))
    pts = [point(i/count) for i in range(count+1)]
    coir(pts,.013,CHALK,4)
    if lod==2:
        return
    for i in range(count):
        left,right = point((i+.13)/count),point((i+.87)/count)
        end = madd(mix(left,right,.5),Y,-h*(.83+.19*(i%2)))
        center = madd(mix(end,left,.42),Z,.037)
        finish = FLAG
        c = ([GARNET,SAFFRON,CHALK,LAGOON] if alternate else [CHALK,WATER,SAFFRON,GARNET])[i%4]
        m = meshes[finish]
        # UV.x is the amount free below the rope, independent of scale.
        edge = [left,right,end]
        for j in range(3):
            r,s = edge[j-1],edge[j]
            n = norm(cross(sub(s,r),sub(center,r)))
            if dot(n,Z)<0:
                n=scale(n,-1)
            m.tri(*[m.vertex(q,n,c,t,.0) for q,t in [(r,float(r==end)),(s,float(s==end)),(center,.56)]])


def lifebuoy(p, radius, lod):
    with place(p,pitch(pi*.5)):
        n = [16,8,6][lod]
        race(O,radius,radius*.41,radius*.34,GARNET,CANVAS,n)
        if lod==2:
            return
        for j in range(4):
            race(O,radius,radius*.44,radius*.37,CHALK,CANVAS,2,.35,j*pi*.5+.19)
        if not lod:
            cord = [(radius*1.32*sin(i*tau/n),.04,radius*1.32*cos(i*tau/n)) for i in range(n+1)]
            coir(cord,.014,RUSK,4)
            for i in range(1,n,4):
                cyl(cord[i],scale(cord[i],.74),.019,GOLD,ALLOY,5)


def stave(p, r, h, lod, c=RUSK):
    with place(p):
        n = 10 if not lod else 6
        turn(O,[(0,r*.84),(.5*h,r),(h,r*.84)],c,WOOD,n)
        for v in ([.13,.47,.88] if not lod else [.2,.8]):
            stripe((0,h*v,0),r*(1.026-.32*abs(v-.5)),.069*h,STEEL,ALLOY,n)
        if not lod:
            cyl((r*.27,h,0),(r*.27,h+.02,0),r*.135,BRONZE,ALLOY,6)
