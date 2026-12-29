# SPDX-License-Identifier: GPL-3.0-or-later
"""Deck-local, Y up. The airlock faces -Z. Furnishings face local +Z."""
from foundry import *
from hall.metalwork import disc, rim, stroke
from west.profiles import plate, profile, table
from outer.sections import bolt, loft

SIDES = (-1, 1)
INK, NAVY, STEEL, SILVER = "10182a", "222d46", "4d5b74", "aebccb"
PEARL, IVORY, COPPER, BRONZE, GOLD = "ebe4d6", "fff1c9", "c77d50", "895132", "f0b967"
LAMP, ICE, OPAL, WOOD_DARK = "ffcb84", "9bf1ff", "e4dcff", "80503c"
# POT selects the station's vitreous enamel. The intensity is a local tint.
COAT, GLAZE = POT, "fafaff"
PRISM, CINDER, SOUNDING = "a894ff", "ff763c", "5cf1e7"


def panel(p, d, color=GLAZE, mat=COAT, fillet=.048, bevel=.012):
    plate(p, d, color, mat, fillet, bevel, 2)


def ring(radius, section, color, mat=ALLOY, count=48, start=0., end=tau):
    """Sweep a closed radial section around Y. Positive angle travels +Z to +X."""
    mesh = meshes[mat]
    last = []
    for j, (dr, y) in enumerate(section):
        a = section[j-1]
        b = section[(j+1) % len(section)]
        out = norm((b[1]-a[1], a[0]-b[0], 0))
        row = []
        for i in range(count+1):
            angle = start + i*(end-start)/count
            x, z = sin(angle), cos(angle)
            row.append(mesh.vertex(((radius+dr)*x, y, (radius+dr)*z),
                                   (out[0]*x, out[1], out[0]*z), color, angle*radius*.27, y+.3*dr))
        if not last:
            first = row
        else:
            mesh.connect(last, row)
        last = row
    mesh.connect(last, first)


def band(r, y, w, depth, c, mat=ALLOY, n=36):
    """Machined race, bevelled at both lips. The bore is really open."""
    a, b = .5*w, .5*depth
    k = min(a,b)*.38
    ring(r, [(-a+k,y-b), (a-k,y-b), (a,y-b+k), (a,y+b-k),
             (a-k,y+b), (-a+k,y+b), (-a,y+b-k), (-a,y-b+k)], c, mat, n)


def jewel(p, r, h, c, sides=6, mat=LIT):
    """Double terminated cut crystal with individually polished facets."""
    mesh = meshes[mat]
    for i in range(sides):
        for j, (lo, hi, v, u) in enumerate(((-.5,-.12,.025,1),(-.12,.15,1,.91),(.15,.5,.91,.025))):
            a, b = i*tau/sides, (i+1)*tau/sides
            pts = [(cos(a)*r*v,lo*h,sin(a)*r*v), (cos(a)*r*u,hi*h,sin(a)*r*u),
                   (cos(b)*r*u,hi*h,sin(b)*r*u), (cos(b)*r*v,lo*h,sin(b)*r*v)]
            normal = norm(cross(sub(pts[1],pts[0]),sub(pts[2],pts[0])))
            color = shade(c, (.63,.95,1.18)[(i+2*j)%3])
            mesh.quad(*[mesh.vertex(add(p,q),normal,shade(color,.75 if k in (0,3) else 1.08),q[0],q[1])
                        for k,q in enumerate(pts)])


def spoke(p, r, c=GOLD, dark=COPPER, count=8):
    """A chased compass rose, seen on the signboard and in the floor mosaic."""
    for i in range(count):
        a = tau*i/count
        size = r*(.58 if i%2 else 1.)
        with place(p,roll(a)):
            for side, tone in ((-1,c),(1,dark)):
                m = meshes[ALLOY]
                points = [(0,.065*r,.012*r),(side*r*.124,.123*r,0),(0,size,0)]
                n = norm((side*.36, .03, 1.))
                m.tri(*[m.vertex(q,n,tone,q[0],q[1]) for q in points])
    disc(add(p,(0,0,r*.023)),r*.134,IVORY,LIGHT,.02*r,12)


def truss(a, b, height, radius, bays, steel=STEEL):
    """Twin girders and a continuous Warren web, joined to actual anchor points."""
    dy = (0,height*.5,0)
    for s in SIDES:
        beam(madd(a,dy,s),madd(b,dy,s),radius*2,radius*2,steel,ALLOY,.02)
    for j in range(bays):
        side = (-1)**j
        p = madd(mix(a,b,j/bays),dy,side)
        q = madd(mix(a,b,(j+1)/bays),dy,-side)
        beam(p,q,radius,radius*1.37,COPPER,ALLOY,0)
    for p in (a,b):
        box(p,(radius*2.5,height+radius*2.6,radius*2.5),steel,ALLOY)


def pipe(pts, radius, c=COPPER, ends=True):
    tube(pts,radius,c,ALLOY,9)
    if ends:
        for i,j in ((0,1),(-1,-2)):
            d = norm(sub(pts[j],pts[i]))
            cyl(pts[i],madd(pts[i],d,1.35*radius),radius*1.39,BRONZE,ALLOY,10)
            cyl(madd(pts[i],d,1.12*radius),madd(pts[i],d,1.67*radius),radius*1.29,GOLD,ALLOY,10)


def instrument(p, radius, color=ICE, angle=.35):
    """Engraved bezel, eccentric dial ticks and needle. The scale faces +Z."""
    with place(p):
        r = radius
        disc(O,r,BRONZE,ALLOY,r*.2,32)
        disc((0,0,r*.044),r*.955,GOLD,ALLOY,r*.096,32)
        disc((0,0,r*.061),r*.887,NAVY,ENAMEL,r*.029,32)
        with place((0,0,r*.064),pitch(pi*.5)):
            band(.705*r,0,.013*r,.012*r,STEEL,ENAMEL)
        for i in range(24):
            with place(O,roll(i*tau/24.)):
                box((0,r*.783,r*.071),(r*.023,r*(.132 if i%3==0 else .063),.009),IVORY,LIT,0)
        with place(O,roll(angle)):
            box((0,r*.25,r*.084),(r*.058,r*.938,.011),color,LIGHT,0)
        disc((0,0,r*.113),r*.125,COPPER,ALLOY,r*.073,12)
