# SPDX-License-Identifier: GPL-3.0-or-later
"""Cabinetry, upholstery and plant meshes. Godot Y-up, metres."""
from contextlib import contextmanager
from math import exp
from foundry import (
    ALLOY, CANVAS, CORD, ENAMEL, FLOOR, GLASS, LEAF, LIGHT, LIT, PLAIN, POT, WOOD,
    O, Y, Z, add, basis, beam, box, choose, cos, cross, cyl, ell, hoop,
    length, madd, meshes, mix, norm, part, pi, pitch, place, rand, roll, rounded,
    rr, scale, shade, sin, smooth, sub, tau, tube, turn, yaw,
)

# These are the fabric channels of this ship's material.
TARTAN, KNIT = CORD, FLOOR
WALNUT, OAK, BLOND = "945535", "b1784f", "dba374"
GOLD, BRASS, COPPER, NICKEL = "e0b571", "b18250", "bf7650", "a3b6b1"
NAVY, PETROL, RUBBER = "162f36", "185458", "171d25"
SAGE, LINEN, BONE, IVORY = "8a9f81", "efe0c5", "f5e9d0", "e2d3b7"
MOSS, TILE, EARTH, INDIGO = "48654c", "a94e38", "824335", "364278"
GLOW, SOFT = "ffcd80", "ffe1ad"


@contextmanager
def fixed_seed(value):
    """Use the same geometry in isolation and in the complete cabin light bake."""
    previous=rand.getstate()
    rand.seed(value)
    try:
        yield
    finally:
        rand.setstate(previous)


def facing(p, size, c, mat=ENAMEL, r=.04, b=.006, n=4):
    """Rounded faceplate in XY."""
    with place(p, pitch(pi/2)):
        rounded(O, (size[0], size[2], size[1]), c, mat, r, b, n)


def outline(w, h, r, n=6):
    """Rounded rectangle, counterclockwise, lower-left at -half span."""
    r = min(w*.499, h*.499, r)
    points = []
    for j, (sx, sy) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
        for i in range(n+1):
            a = pi/2*(j+i/n)
            points.append((sx*(w*.5-r)+r*cos(a), sy*(h*.5-r)+r*sin(a)))
    return points


def frame(p, size, r, line, c=BRASS, mat=ALLOY, n=5, axis=Z):
    pts = [add(p, (u,v,0) if axis == Z else (u,0,v))
           for u,v in outline(*size, r, n)]
    tube(pts + [pts[0]], line, c, mat, 6, closed=True)


def casting(p, size, hole, radius, lip, c, mat=ENAMEL, n=7, offset=(0,0), contacts=False):
    """Continuous rolled surround, no flat card or overlapping trim corners."""
    w,h,d = size
    rings = [
        (w, h, radius, -.5*d, 0., .6),
        (w, h, radius, .5*d-lip, .12, .94),
        (w-.58*lip, h-.58*lip, radius-.29*lip, .5*d-.29*lip, .70, 1.02),
        (w-2*lip, h-2*lip, radius-lip, .5*d, 1., 1.),
        (hole[0]+2*lip, hole[1]+2*lip, hole[2]+lip, .5*d, 1., 1.),
        (hole[0]+.58*lip, hole[1]+.58*lip, hole[2]+.29*lip, .5*d-.29*lip, .70, .99),
        (hole[0], hole[1], hole[2], .5*d-lip, .12, .91),
        (hole[0], hole[1], hole[2], -.5*d, 0., .55),
    ]
    mesh = meshes[mat]
    last=[]
    previous=[]
    for j,(dw,dh,rad,z,nz,tone) in enumerate(rings):
        row=[]
        points=[]
        for i,(x,y) in enumerate(outline(dw,dh,rad,n)):
            if j>=4:
                x+=offset[0]
                y+=offset[1]
            a = pi/2*(i//(n+1)+i%(n+1)/n)
            k = max(0.,1.-nz*nz)**.5*(1 if j <= 3 else -1)
            normal = (cos(a)*k,sin(a)*k,nz)
            row.append(mesh.vertex(add(p,(x,y,z)),normal,shade(c,tone),x,y))
            points.append((x,y,z))
        row.append(row[0])
        points.append(points[0])
        if contacts and j==4:
            # Wide decks around off-centre openings (e.g. the galley sink)
            # need vertices near all props, including those far from the rim.
            for i in range(len(points)-1):
                def position(u,v):
                    outer=mix(previous[i],previous[i+1],u)
                    inner=mix(points[i],points[i+1],u)
                    return add(p,mix(outer,inner,v))
                steps=max(1,round(25*length(sub(previous[i],previous[i+1]))))
                quilt(steps,23,position,c,mat,True,lambda u,v:position(u,v)[:2])
        elif last:
            mesh.connect(last,row)
        last=row
        previous=points


def slot(x,y,z,w,h,c=GOLD):
    """Spring latch with finger recess. Origin at the drawer skin."""
    facing((x,y,z+.002), (w,h,.012), NAVY, ENAMEL, h*.46,.003,3)
    facing((x,y+h*.075,z+.008), (.8*w,.57*h,.016), c, ALLOY, h*.25,.004,3)
    cyl((x,y,z+.013),(x,y,z+.026),h*.16,BRASS,ALLOY,10)


def knob(x,y,z,size=1.,c=NICKEL):
    with place((x,y,z),pitch(pi/2)):
        turn(O,[(u*size,v*size) for u,v in
                [(0,.043),(.012,.042),(.018,.034),(.019,.021),
                 (.029,.019),(.034,.031),(.046,.032),(.053,.019)]],c,ALLOY,15)
        hoop((0,.014*size,0),.037*size,.0035*size,GOLD,ALLOY,16,5)


def handle(p, span, c=BRASS, r=.009):
    x,y,z=p
    for side in (-1,1):
        a=x+side*span*.5
        cyl((a,y,z),(a,y,z+.012),r*1.9,c,ALLOY,10)
    tube([add(p,(span*s,t*r,depth*r)) for s,t,depth in
          [(-.5,0,0),(-.5,0,2.6),(-.43,.27,3.05),(.43,.27,3.05),(.5,0,2.6),(.5,0,0)]],
          r,c,ALLOY,8)


def quilt(nx, ny, point, tint, mat=CANVAS, front=True, uv=None, lining=False):
    """Analytic patch. Providing both derivatives avoids faceted bed linen."""
    mesh=meshes[mat]
    prev=[]
    for j in range(ny+1):
        row=[]
        v=j/ny
        for i in range(nx+1):
            u=i/nx
            dx=sub(point(min(u+.0001,1.),v),point(max(u-.0001,0.),v))
            dy=sub(point(u,min(v+.0001,1.)),point(u,max(v-.0001,0.)))
            normal=norm(cross(norm(dx),norm(dy)) if front else cross(norm(dy),norm(dx)))
            c=tint(u,v) if callable(tint) else tint
            row.append(mesh.vertex(point(u,v),normal,c,*(uv(u,v) if uv else (u,v))))
        if prev:mesh.connect(prev,row)
        prev=row
    if lining:
        # Trace the exposed reverse of thin cloth and fronds independently.
        quilt(nx,ny,point,tint,mat,not front,uv)


def closed_edge(point, n, wire, c, mat=CANVAS):
    pts=[point(i/n,0) for i in range(n)]
    pts.extend(point(1,i/n) for i in range(n))
    pts.extend(point(1-i/n,1) for i in range(n))
    pts.extend(point(0,1-i/n) for i in range(n))
    tube(pts+[pts[0]],wire,c,mat,6,closed=True)


def counter(p, size, c, mat=WOOD, radius=.08, bevel=.013, density=24):
    """The top needs samples across its face to catch contact shadows."""
    w,h,d=size
    rounded(add(p,(0,-.001,0)),(w,h-.002,d),c,mat,radius,bevel,8)
    inset=bevel*.79
    a,b,r=w*.5-inset,d*.5-inset,radius-inset
    def pos(u,v):
        z=b*(v*2-1)
        corner=max(0.,abs(z)-b+r)
        x=(a-r+max(0.,r*r-corner*corner)**.5)*(u*2-1)
        return add(p,(x,h*.5,z))
    def mapping(u,v):
        x,_,z=pos(u,v)
        return x*.58,z*.80
    quilt(max(9,round(w*density)),max(9,round(d*density)),pos,c,mat,False,mapping)


def drawer(p,size,c,mat=ENAMEL,radius=.058,bevel=.008,density=19):
    with place(p,pitch(pi/2)):
        counter(O,(size[0],size[2],size[1]),c,mat,radius,bevel,density)


def pillow(p, size, c, seam, angle=0., tilt=0., plaid=False, seed=.1, striped=False):
    """A pinched edge, irregular piping, small folds travelling inwards."""
    with place(p, roll(angle)), place(O,pitch(tilt)):
        w,h,d=size
        def sheet(u,v,front=1):
            x,y=u*2-1,v*2-1
            filled=max(0.,(1.-x*x)*(1.-y*y))
            ripple=.05*sin(v*28.+seed)*exp(-5.*(1.-abs(x)))
            ripple+=.075*sin(u*27.+seed*1.4)*exp(-7.*(1.-abs(y)))
            crease=.097*exp(-140*(x+.67+.17*y)**2)*abs(y)**3
            a=w*.5*x*(.915+.062*y*y+.014*sin(8*v+seed))
            b=h*.5*y*(.85+.13*x*x+.029*sin(6*u+seed))
            z=front*d*(filled**.48)*(.52+ripple-crease)+.039*d*sin(x*6+y*5)
            return (a,b,z)
        def colour(u,v):
            return shade(c,.78+.22*smooth(0.,.14,min(u,1-u,v,1-v)))
        for side in [1,-1]:
            quilt(19,14,lambda u,v: sheet(u,v,side),colour,TARTAN if plaid else CANVAS,
                  side>0,(lambda u,v:(u+16,v)) if striped else None)
        closed_edge(sheet,13,.006,seam)


def book(w,h,d,c, title=0):
    """A clothbound journal resting on its foot, spine facing +Z."""
    box((0,h*.50,0),(w*.87,h-.016,d-.012),IVORY,PLAIN,.002)
    for s in [-1,1]:
        box((s*(w*.5-.003),h*.5,0),(.006,h,d),c,CANVAS,.002)
    facing((0,h*.5,d*.5),(w,h,.019),c,CANVAS,.007,.006,2)
    for t in [.069,.15,.875]:
        box((0,h*t,d*.5+.009),(w*.87,.005,.002),GOLD,ALLOY,0)
    if title:
        facing((0,h*.68,d*.5+.010),(w*.76,h*.16,.003),shade(c,.58),PLAIN,.004,.001,2)
        for t in range(title):
            box((0,h*(.724-t*.036),d*.5+.012),(w*(.53-t*.07),.002,.002),IVORY,PLAIN,0)


def books(p, scale_factor=1., count=5):
    colours=[PETROL, EARTH, "bc8c41", "35456b", "623644", MOSS, "c38a52"]
    with place(p):
        x=0
        for i in range(count):
            w=[.052,.048,.036,.059,.04,.056,.037][i%7]*scale_factor
            h=[.255,.296,.241,.232,.277,.291,.258][i%7]*scale_factor
            with place((x+w*.5,0,.012*sin(i*4))):
                book(w,h,.18*scale_factor,colours[i%7],i%4)
            x+=w+.003
        return x


def leaf(foot, tip, w, c, roll_angle=.0, heart=True):
    # Heart-shaped vine leaves and more slender blades share a midrib and
    # a shallow pleat. Both sides receive their own light sample.
    d=sub(tip,foot)
    tangent=norm(d)
    across=norm(cross(tangent,Z if abs(tangent[2])<.88 else Y))
    across=add(scale(across,cos(roll_angle)),scale(cross(tangent,across),sin(roll_angle)))
    out=norm(cross(across,d))
    m=meshes[LEAF]
    last=[]
    underside=[]
    shape=((0,.08),(.094,.74),(.22,.995),(.37,.97),(.63,.66),(.83,.32),(1,.026))
    for step,(u,width) in enumerate(shape):
        row=[]
        back=[]
        for s in (-1,-.56,0,.56,1):
            a=sin(pi*u)
            lateral=s*w*width*(1 if heart else a)
            p=madd(foot,d,u)
            if heart and step==1 and s:p=madd(p,d,-.16*(1.18-abs(s)*.48))
            p=madd(p,across,lateral)
            p=madd(p,out,(.48-.33*abs(s))*(a+.13*abs(s))*w)
            n=norm(add(out,add(scale(across,s*.52),scale(tangent,(u-.5)*.56))))
            k=.62+.41*u-.12*s+.16*(1-abs(s))
            row.append(m.vertex(p,n,shade(c,k),.5+s*.5,u))
            back.append(m.vertex(p,scale(n,-1),shade(c,k),.5+s*.5,u))
        if last:
            m.connect(last,row)
            m.connect(underside,back)
        last=row
        underside=back


def flower(p,r):
    for i in range(5):
        with place(p,roll(i*tau/5)),place((0,r*.50,0),pitch(.37)):
            ell(O,(r*.34,r*.55,r*.18),BONE,PLAIN,6,4,.19)
    ell(add(p,(0,0,r*.17)),(r*.31,r*.31,r*.24),"ffbf4d",LIT,7,4)


def ivy(p, size=1., direction=1, length=.59, flowering=True):
    """A rimmed crock with cascading vines. +Z faces out into the room."""
    with place(p,((size,0,0),(0,size,0),(0,0,size))):
        turn(O,[(0,.103),(.018,.109),(.18,.145),(.185,.15),(.205,.15),(.205,.134),(.176,.131)],
             "c97849",POT,20)
        for y,r in [(.047,.116),(.16,.141)]:
            hoop((0,y,0),r,.0035,IVORY,ENAMEL,20,5)
        cyl((0,.19,0),(0,.193,0),.137,"49362b",PLAIN,16)
        palette=("9ebd3c","5d9936","82aa3e","b6bf47","468632")
        for j in range(10):
            a=tau*j/10
            start=(.04*sin(a),.19,.04*cos(a))
            end=(rr(.14,.25)*sin(a),rr(.22,.40),rr(.14,.24)*cos(a))
            leaf(start,end,rr(.063,.091),choose(palette),a,False)
        # Stagger the front and back sprays so there are gaps for light
        # through the leaves. Tuck the short sprays in above the glazing.
        for j,(bearing,fall) in enumerate([(-.08,.64),(.24,1.),(.73,.86),(1.27,.42),
                                           (-.54,.82),(.43,.54),(-.23,.36)]):
            angle=bearing*direction
            extent=length*fall/size
            path=[]
            for step in range(12):
                t=step/11
                radius=.068+(.193+.011*j)*smooth(0.,.23,t)+.025*sin(.9*j+6*t)
                v=(radius*sin(angle)+.03*sin(6*t+j),.22+.049*sin(pi*7*t)*exp(-7*t)
                   -extent*t**1.71,radius*cos(angle)+.018*sin(5*j+6*t))
                path.append(v)
                if not step:continue
                s=(-1)**step
                tip=add(v,(rr(.071,.141)*s,rr(-.162,.008),rr(.03,.137)))
                leaf(v,tip,rr(.052,.078),choose(palette),rr(-.76,.56))
                if flowering and (step,j) in [(7,4),(8,2),(4,5),(11,0),(10,5)]:
                    bud=add(v,(.036*s,-.033,.142))
                    tube([v,bud],.003,"586538",LEAF,5)
                    flower(bud,.054)
            tube(path,.0042,"586538",LEAF,5)
